/**
 * Aşama 2.5 teknik paketi (2026-12-03) — YALNIZCA izole emulator (helpers.ts fail-closed korumaları geçerli).
 *  K4  zorunlu kullanım koşulu kabulü: İZOLE projede `__testOverrides/legal` ile etkinleştirilir (normal yapılandırmada
 *      `ACTIVE_LEGAL.terms = null`); dosya sonunda geçersiz kılma silinir.
 *  K18 tekrar-istek kayıtları hesap ömrü boyunca (30 günden eski requestId ikinci kez işlenmez).
 *  K10 hesap silmede denetim kaydı redaksiyonu (+ yasal kilitte erteleme, büyük kayıt sayısı, eş zamanlılık).
 *  K11 silinen kullanıcının düello geçmişi (silinme zamanı, iki taraf silinince hemen kaldırma, süreli temizlik).
 *  Ödül sonuçlanma tarihi, şikâyet oluşturma tarihi, imha kayıtları.
 */
import { after, before, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { FieldValue, Timestamp } from 'firebase-admin/firestore';
import { adminAuth, adminDb, createTestUser, expectCallError, makeAdmin, makeMarketEligible, PROJECT_ID, rid, TestUser, userDoc } from './helpers';
import { completeDeferredRedaction, redactAuditForDeletedUser } from '../../src/lib/auditRedaction';
import { purgeAllowed, purgeExpiredDeletedDuels } from '../../src/lib/retentionPurge';
import { scrubUserDuels } from '../../src/lib/accountDeletion';

const OVERRIDE = adminDb.doc('__testOverrides/legal');
const T1 = { version: 'test-terms-1', effectiveDate: '2027-01-01', seq: 1, requiredSeq: 1 };
const CATEGORY = 'general';
const DAY = 86_400_000;

async function setTerms(terms: Record<string, unknown> | null) {
  if (terms) await OVERRIDE.set({ terms });
  else await OVERRIDE.delete();
}

async function seedQuestions(n = 12) {
  const batch = adminDb.batch();
  for (let i = 0; i < n; i++)
    batch.set(adminDb.collection('quizQuestions').doc(), { text: `Aşama 2.5 soru ${i}?`, options: ['a', 'b', 'c', 'd'], correctIndex: 0, category: CATEGORY, published: true });
  await batch.commit();
}
async function makeFriends(a: TestUser, b: TestUser) {
  await a.call('sendFriendRequest', { username: b.username });
  await b.call('respondFriendRequest', { requestId: `${a.uid}_${b.uid}`, accept: true });
}
async function play(u: TestUser, duelId: string, answerIndex: 0 | 1) {
  await u.call('startDuelLeg', { duelId });
  for (let i = 0; i < 10; i++) await u.call('submitDuelAnswer', { duelId, questionIndex: i, answerIndex });
}
async function completedDuel(a: TestUser, b: TestUser): Promise<string> {
  const id = (await a.call<any>('startDuel', { toUid: b.uid, category: CATEGORY })).duelId as string;
  await play(a, id, 0);
  await play(b, id, 1);
  return id;
}
const keep = async (uid: string) => {
  const u = await userDoc(uid);
  return { totalXp: u.totalXp, spendableXp: u.spendableXp, weeklyXp: u.weeklyXp ?? null, duelStats: u.duelStats ?? null, badges: u.badges ?? null };
};
let admin: TestUser;
async function adminDelete(u: TestUser, reason = 'Kural ihlali', reasonCode?: string) {
  await admin.call('adminDeleteUser', { uid: u.uid, reason, confirmUsername: u.username, ...(reasonCode ? { reasonCode } : {}) });
}

before(async () => {
  await setTerms(null);
  await seedQuestions();
  admin = await createTestUser();
  await makeAdmin(admin);
});
after(async () => {
  await setTerms(null);
});

describe('K4 — zorunlu kullanım koşulu kabulü (sunucu)', () => {
  test('koşullar yürürlükte değilken (normal yapılandırma) davranış değişmez', async () => {
    const u = await createTestUser();
    await u.call('dailyCheckIn');
    await u.call('logEcoActivity', { requestId: rid(), type: 'walk', distanceKm: 2 });
  });

  test('kabul edilmeden normal işlemler reddedilir; temel haklar açık; kabulden sonra açılır; idempotent', async () => {
    const u = await createTestUser();
    await setTerms(T1);
    try {
      for (const [name, data] of [
        ['dailyCheckIn', {}],
        ['logEcoActivity', { requestId: rid(), type: 'walk', distanceKm: 2 }],
        ['startQuiz', { category: CATEGORY }],
        ['updateProfile', { displayName: 'Yeni Ad' }],
        ['listBlockedUsers', {}],
        ['syncMyDuels', {}],
      ] as const)
        await expectCallError(u.call(name, data), 'failed-precondition');
      // Açık rıza VERİLEMEZ ama GERİ ÇEKİLEBİLİR
      await expectCallError(u.call('updateConsent', { explicitConsent: true }), 'failed-precondition');
      await u.call('updateConsent', { explicitConsent: false });
      // Yanlış/eski sürüm reddedilir
      await expectCallError(u.call('acknowledgeLegalUpdate', { document: 'terms', version: 'eski-surum' }), 'failed-precondition');
      const r1 = await u.call<any>('acknowledgeLegalUpdate', { document: 'terms', version: T1.version, language: 'tr' });
      assert.equal(r1.alreadyCurrent, false);
      const c = (await userDoc(u.uid)).consents;
      assert.equal(c.termsSeq, 1);
      assert.equal(c.termsVersion, T1.version);
      const r2 = await u.call<any>('acknowledgeLegalUpdate', { document: 'terms', version: T1.version });
      assert.equal(r2.alreadyCurrent, true, 'tekrar kabul idempotent');
      const ev = await adminDb.collection(`users/${u.uid}/legalEvents`).where('type', '==', 'terms_accepted').get();
      assert.equal(ev.size, 1, 'tekrar kabul yeni olay üretmez');
      await u.call('dailyCheckIn');
      await u.call('logEcoActivity', { requestId: rid(), type: 'walk', distanceKm: 2 });

      // Esaslı OLMAYAN yeni sürüm (seq 2, eşik 1): yeniden kabul İSTENMEZ.
      await setTerms({ ...T1, version: 'test-terms-2', seq: 2, requiredSeq: 1 });
      await u.call('updateProfile', { displayName: 'Yazım Düzeltildi' });
      // Esaslı yeni sürüm (seq 3, eşik 3): yeniden kabul gerekir.
      await setTerms({ ...T1, version: 'test-terms-3', seq: 3, requiredSeq: 3 });
      await expectCallError(u.call('dailyCheckIn'), 'failed-precondition');
      await u.call('acknowledgeLegalUpdate', { document: 'terms', version: 'test-terms-3' });
      await u.call('dailyCheckIn');
    } finally {
      await setTerms(null);
    }
  });

  test('yönetici işlemleri koşul denetimine tabi değil; bekleyen ödül talebi iptal edilmez; hesap silme açık', async () => {
    const u = await createTestUser();
    await adminDb.doc('rewards/s25_bag').set({ name: 'Çanta', description: 'Ç', name_en: 'Bag', description_en: 'B', priceXp: 100, active: true, stock: 5 });
    await makeMarketEligible(u, 500);
    const claim = await u.call<any>('redeemReward', { requestId: rid(), rewardId: 's25_bag' });
    await setTerms(T1);
    try {
      await expectCallError(u.call('redeemReward', { requestId: rid(), rewardId: 's25_bag' }), 'failed-precondition');
      assert.equal((await adminDb.doc(`rewardClaims/${claim.claimId}`).get()).data()!.status, 'pending', 'bekleyen talep iptal edilmez');
      await admin.call('adminStats'); // yönetici de koşulu kabul etmemiş olabilir — yönetici işlemi engellenmez
      await admin.call('adminUpdateClaim', { claimId: claim.claimId, status: 'completed' });
      await u.call('deleteAccount');
      await assert.rejects(adminAuth.getUser(u.uid));
    } finally {
      await setTerms(null);
    }
  });

  test('koşullar yürürlükteyken yeni kayıt kabul ister ve sıra numarasını yazar', async () => {
    await setTerms(T1);
    try {
      const u = await createTestUser({ register: false });
      await expectCallError(
        u.call('completeRegistration', { username: u.username, displayName: 'Yeni', kvkkNoticeAcknowledged: true, explicitConsent: false }),
        'failed-precondition',
      );
      await u.call('completeRegistration', {
        username: u.username, displayName: 'Yeni', kvkkNoticeAcknowledged: true, explicitConsent: false, termsAccepted: true, termsVersion: T1.version,
      });
      assert.equal((await userDoc(u.uid)).consents.termsSeq, 1);
      await u.call('dailyCheckIn');
    } finally {
      await setTerms(null);
    }
  });
});

describe('K18 — tekrar-istek kayıtları hesap ömrü boyunca', () => {
  test('yeni kayıtta expireAt yok; 30 günden eski requestId ikinci kez işlenmez (XP ve ödül talebi tek)', async () => {
    const u = await createTestUser();
    const id = rid();
    const r1 = await u.call<any>('logEcoActivity', { requestId: id, type: 'walk', distanceKm: 2 });
    const reqRef = adminDb.doc(`users/${u.uid}/requests/${id}`);
    const stored = (await reqRef.get()).data()!;
    assert.ok(!('expireAt' in stored), 'yanıltıcı 30 günlük alan yazılmaz');
    assert.deepEqual(Object.keys(stored).sort(), ['createdAt', 'kind', 'result']);
    await reqRef.update({ createdAt: Timestamp.fromMillis(Date.now() - 40 * DAY) });
    const before = (await userDoc(u.uid)).totalXp;
    const r2 = await u.call<any>('logEcoActivity', { requestId: id, type: 'walk', distanceKm: 2 });
    assert.deepEqual(r2, r1);
    assert.equal((await userDoc(u.uid)).totalXp, before, 'XP iki kez verilmez');

    await adminDb.doc('rewards/s25_bag2').set({ name: 'Çanta', description: 'Ç', name_en: 'Bag', description_en: 'B', priceXp: 100, active: true, stock: 5 });
    await makeMarketEligible(u, 500);
    const cid = rid();
    const c1 = await u.call<any>('redeemReward', { requestId: cid, rewardId: 's25_bag2' });
    await adminDb.doc(`users/${u.uid}/requests/${cid}`).update({ createdAt: Timestamp.fromMillis(Date.now() - 40 * DAY) });
    const c2 = await u.call<any>('redeemReward', { requestId: cid, rewardId: 's25_bag2' });
    assert.equal(c2.claimId, c1.claimId);
    assert.equal((await adminDb.collection('rewardClaims').where('uid', '==', u.uid).get()).size, 1, 'aynı ödül talebi ikinci kez işlenmez');
    // Başka kullanıcı aynı requestId ile çağırırsa sonuç karışmaz (kayıt kullanıcıya özel).
    const other = await createTestUser();
    const r3 = await other.call<any>('logEcoActivity', { requestId: id, type: 'walk', distanceKm: 2 });
    assert.ok(r3.xpAwarded > 0);
    // Hesap silmede istek kayıtları kalkar.
    await u.call('deleteAccount');
    assert.equal((await adminDb.collection(`users/${u.uid}/requests`).get()).size, 0);
  });
});

describe('Ödül sonuçlanma tarihi ve şikâyet oluşturma tarihi', () => {
  test('resolvedAt yalnızca sonuçlanmada bir kez; hesap silme iptalinde yazılır; şikâyet createdAt taşımada korunur', async () => {
    await adminDb.doc('rewards/s25_bag3').set({ name: 'Çanta', description: 'Ç', name_en: 'Bag', description_en: 'B', priceXp: 100, active: true, stock: 5 });
    const u = await createTestUser();
    await makeMarketEligible(u, 1000);
    const done = await u.call<any>('redeemReward', { requestId: rid(), rewardId: 's25_bag3' });
    await admin.call('adminUpdateClaim', { claimId: done.claimId, status: 'completed', adminNote: 'Teslim edildi' });
    const resolved = (await adminDb.doc(`rewardClaims/${done.claimId}`).get()).data()!.resolvedAt as Timestamp;
    assert.ok(resolved instanceof Timestamp);
    await expectCallError(admin.call('adminUpdateClaim', { claimId: done.claimId, status: 'rejected' }), 'failed-precondition');
    const pending = await u.call<any>('redeemReward', { requestId: rid(), rewardId: 's25_bag3' });

    const victim = await createTestUser();
    await u.call('reportUser', { uid: victim.uid, reason: 'other', note: 'not' });
    const rep = (await adminDb.doc(`userReports/${u.uid}_${victim.uid}`).get()).data()!;
    await adminDelete(u, 'Test silme', 'userRequest');

    const after = (await adminDb.doc(`rewardClaims/${done.claimId}`).get()).data()!;
    assert.ok((after.resolvedAt as Timestamp).isEqual(resolved), 'sonradan güncelleme sonuçlanma tarihini değiştirmez');
    const cancelled = (await adminDb.doc(`rewardClaims/${pending.claimId}`).get()).data()!;
    assert.equal(cancelled.status, 'cancelled');
    assert.ok(cancelled.resolvedAt instanceof Timestamp, 'iptalde sonuçlanma zamanı yazılır');
    const moved = await adminDb.collection('userReports').where('targetUid', '==', victim.uid).get();
    assert.equal(moved.size, 1);
    assert.ok((moved.docs[0].data().createdAt as Timestamp).isEqual(rep.createdAt), 'şikâyet oluşturma tarihi değişmez');
    assert.equal(moved.docs[0].data().reporterUid, null);
  });
});

describe('K10 — denetim kayıtlarında kimlik azaltma', () => {
  test('silinen kullanıcının bilgileri kaldırılır; yönetici/eylem/tarih/kategori korunur; eski değer kopyalanmaz', async () => {
    await adminDb.doc('rewards/s25_bag4').set({ name: 'Çanta', description: 'Ç', name_en: 'Bag', description_en: 'B', priceXp: 100, active: true, stock: 5 });
    const u = await createTestUser();
    await makeMarketEligible(u, 1000);
    const SECRET = 'ali.veli@example.com 05551234567';
    await admin.call('adminGetUserEmail', { uid: u.uid, reason: `İletişim ${SECRET}`, reasonCode: 'supportRequest' });
    await admin.call('adminGetUserEmail', { uid: u.uid, reasonCode: 'rewardDelivery' }); // kategori varsa açıklama isteğe bağlı
    await expectCallError(admin.call('adminGetUserEmail', { uid: u.uid, reasonCode: 'other' }), 'invalid-argument');
    await expectCallError(admin.call('adminGetUserEmail', { uid: u.uid, reason: 'Geçerli', reasonCode: 'uydurma' }), 'invalid-argument');
    const claim = await u.call<any>('redeemReward', { requestId: rid(), rewardId: 's25_bag4' });
    await admin.call('adminUpdateClaim', { claimId: claim.claimId, status: 'completed', adminNote: `Adres ${SECRET}` });
    await admin.call('adminXpBreakdown', { uid: u.uid, claimId: claim.claimId }).catch(() => undefined);
    const beforeAudits = await adminDb.collection('adminAudit').where('target', 'in', [u.uid, claim.claimId]).get();
    const ids = beforeAudits.docs.map((d) => d.id);
    assert.ok(ids.length >= 3);

    await adminDelete(u, `Silme ${SECRET}`, 'harassment');

    const all = await Promise.all([...ids].map((id) => adminDb.doc(`adminAudit/${id}`).get()));
    const delUser = await adminDb.collection('adminAudit').where('action', '==', 'delete_user').where('adminUid', '==', admin.uid).get();
    const docs = [...all, ...delUser.docs.filter((d) => !ids.includes(d.id))];
    for (const s of docs) {
      const d = s.data()!;
      const json = JSON.stringify(d);
      assert.ok(!json.includes(u.uid), 'uid kalmaz');
      assert.ok(!json.includes('ali.veli') && !json.includes('05551234567'), 'serbest metindeki kişisel veri kalmaz');
      assert.equal(d.redacted, true);
      assert.equal(d.adminUid, admin.uid);
      assert.ok(typeof d.action === 'string' && d.at instanceof Timestamp);
      assert.ok(!('reason' in d) && !('note' in d));
      const red = (await adminDb.doc(`adminAuditRedactions/${s.id}`).get()).data()!;
      assert.ok(red, 'redaksiyon kaydı var');
      const rj = JSON.stringify(red);
      assert.ok(!rj.includes(u.uid) && !rj.includes('ali.veli') && !rj.includes(claim.claimId.slice(0, 0) + 'Adres'), 'eski değer kopyalanmaz');
      assert.ok(Array.isArray(red.redactedFields));
    }
    const del = delUser.docs.map((x) => x.data()).find((x) => x.reasonCode === 'harassment');
    assert.ok(del, 'yapılandırılmış kategori korunur');
    const claimAudit = docs.map((s) => s.data()!).find((x) => x.action === 'claim_completed')!;
    assert.equal(claimAudit.target, claim.claimId, 'talep işlem kaydının hedefi korunur');
    assert.equal(claimAudit.reasonCode, null, 'kategori kaydedilmemiş eski tür kayıtta uydurulmaz');
    const log = await adminDb.collection('destructionLog').where('category', '==', 'adminAuditRedaction').get();
    assert.ok(log.size >= 1);
    for (const l of log.docs) assert.ok(!JSON.stringify(l.data()).includes(u.uid));
    // Tekrar çalıştırma: yeni redaksiyon YOK (idempotent).
    const again = await redactAuditForDeletedUser({ uid: u.uid, claimIds: [claim.claimId], reportIds: [], actor: { type: 'system', process: 'test' } });
    assert.equal(again.redacted, 0);
  });

  test('yasal kilit: redaksiyon ertelenir; kilit kalkınca tamamlanır; kilit belgesi silinir', async () => {
    const u = await createTestUser();
    await admin.call('adminGetUserEmail', { uid: u.uid, reason: 'Kilit testi notu' });
    await adminDb.doc(`legalHolds/${u.uid}`).set({ reason: 'itiraz', at: FieldValue.serverTimestamp() });
    await adminDelete(u, 'Kilitli silme');
    const held = await adminDb.collection('adminAudit').where('target', '==', u.uid).get();
    assert.ok(held.size >= 2, 'kilitteyken kayıtlar korunur');
    for (const h of held.docs) assert.notEqual(h.data().redacted, true);
    assert.equal((await adminDb.doc(`legalHolds/${u.uid}`).get()).data()!.deferredRedaction.pending, true);
    await assert.rejects(completeDeferredRedaction(u.uid, { type: 'admin', adminUid: admin.uid }));
    await adminDb.doc(`legalHolds/${u.uid}`).update({ active: false });
    const r = await completeDeferredRedaction(u.uid, { type: 'admin', adminUid: admin.uid });
    assert.ok(r.redacted >= 2);
    assert.equal((await adminDb.collection('adminAudit').where('target', '==', u.uid).get()).size, 0);
    assert.equal((await adminDb.doc(`legalHolds/${u.uid}`).get()).exists, false);
  });

  test('yüksek kayıt sayısı + eş zamanlı iki çalıştırma: her kayıt tam bir kez redakte edilir', async () => {
    const uid = `s25_many_${Date.now()}`;
    const N = 450;
    for (let i = 0; i < N; i += 400) {
      const b = adminDb.batch();
      for (let j = i; j < Math.min(N, i + 400); j++)
        b.set(adminDb.collection('adminAudit').doc(), { adminUid: admin.uid, action: 'view_email', target: uid, reason: `not ${j}`, at: FieldValue.serverTimestamp() });
      await b.commit();
    }
    const actor = { type: 'system', process: 'test' } as const;
    const [a, b] = await Promise.all([
      redactAuditForDeletedUser({ uid, claimIds: [], reportIds: [], actor }),
      redactAuditForDeletedUser({ uid, claimIds: [], reportIds: [], actor }),
    ]);
    assert.equal(a.redacted + b.redacted, N);
    assert.equal((await adminDb.collection('adminAudit').where('target', '==', uid).get()).size, 0);
  });
});

describe('K11 — silinen kullanıcıların düello geçmişi', () => {
  test('silinme zamanı korunur, rakibin değerleri değişmez; iki taraf silinince hemen kaldırılır', async () => {
    const a = await createTestUser();
    const b = await createTestUser();
    await makeFriends(a, b);
    const d1 = await completedDuel(a, b);
    const keepB = await keep(b.uid);
    await adminDelete(a);
    const s1 = (await adminDb.doc(`duelSessions/${d1}`).get()).data()!;
    const c1 = (await adminDb.doc(`users/${b.uid}/duels/${d1}`).get()).data()!;
    assert.equal(s1.participantDeleted, true);
    assert.ok(typeof s1.participantDeletedAtMs === 'number');
    assert.ok(typeof c1.opponentDeletedAtMs === 'number');
    assert.equal(c1.opponentDeleted, true);
    assert.deepEqual(await keep(b.uid), keepB, 'rakibin XP/istatistikleri değişmez');
    // Tekrar çalıştırma ilk zamanı değiştirmez.
    await scrubUserDuels(a.uid, async () => undefined);
    assert.equal((await adminDb.doc(`duelSessions/${d1}`).get()).data()!.participantDeletedAtMs, s1.participantDeletedAtMs);
    // İkinci taraf silinir → ortak kayıt hemen kaldırılır.
    await adminDelete(b);
    assert.equal((await adminDb.doc(`duelSessions/${d1}`).get()).exists, false);
  });

  test('ikinci silinen için yasal kilit varsa ortak kayıt korunur (arındırılır)', async () => {
    const a = await createTestUser();
    const b = await createTestUser();
    await makeFriends(a, b);
    const d = await completedDuel(a, b);
    await adminDelete(a);
    await adminDb.doc(`legalHolds/${b.uid}`).set({ reason: 'uyuşmazlık' });
    await adminDelete(b);
    const s = (await adminDb.doc(`duelSessions/${d}`).get()).data()!;
    assert.ok(s, 'kilitte silinmez');
    assert.ok(!JSON.stringify(s).includes(a.uid) && !JSON.stringify(s).includes(b.uid));
    await adminDb.doc(`legalHolds/${b.uid}`).delete();
  });

  test('süreli temizlik: yalnızca izole projede; 1 yıl dolanı siler, tarihsizi ve kilitliyi korur; istatistik değişmez', async () => {
    assert.equal(purgeAllowed('demo-eko-okur'), false);
    assert.equal(purgeAllowed('demo-eko-okur-prodlike-test'), false);
    assert.equal(purgeAllowed('your-firebase-project-id'), false);
    await assert.rejects(purgeExpiredDeletedDuels(Date.now(), 'demo-eko-okur'));
    const owner = await createTestUser();
    const held = await createTestUser();
    const keepOwner = await keep(owner.uid);
    const now = Date.now();
    const mk = (id: string, extra: Record<string, unknown>) =>
      adminDb.doc(`duelSessions/${id}`).set({ uidA: `deleted_x${id}`, uidB: owner.uid, status: 'completed', participantDeleted: true, ...extra });
    const sfx = Date.now().toString(36);
    await mk(`old_${sfx}`, { participantDeletedAtMs: now - 400 * DAY });
    await mk(`new_${sfx}`, { participantDeletedAtMs: now - 10 * DAY });
    await mk(`legacy_${sfx}`, {});
    await adminDb.doc(`users/${owner.uid}/duels/old_${sfx}`).set({ opponentDeleted: true, opponentDeletedAtMs: now - 400 * DAY });
    await adminDb.doc(`users/${owner.uid}/duels/legacy_${sfx}`).set({ opponentDeleted: true });
    await adminDb.doc(`users/${held.uid}/duels/heldold_${sfx}`).set({ opponentDeleted: true, opponentDeletedAtMs: now - 400 * DAY });
    await adminDb.doc(`legalHolds/${held.uid}`).set({ reason: 'test' });
    const r = await purgeExpiredDeletedDuels(now, PROJECT_ID);
    assert.ok(r.sessions >= 1 && r.cards >= 1);
    assert.equal((await adminDb.doc(`duelSessions/old_${sfx}`).get()).exists, false);
    assert.equal((await adminDb.doc(`duelSessions/new_${sfx}`).get()).exists, true);
    assert.equal((await adminDb.doc(`duelSessions/legacy_${sfx}`).get()).exists, true, 'tarihsiz eski kayıt silinmez');
    assert.equal((await adminDb.doc(`users/${owner.uid}/duels/old_${sfx}`).get()).exists, false);
    assert.equal((await adminDb.doc(`users/${owner.uid}/duels/legacy_${sfx}`).get()).exists, true);
    assert.equal((await adminDb.doc(`users/${held.uid}/duels/heldold_${sfx}`).get()).exists, true, 'yasal kilit korunur');
    assert.deepEqual(await keep(owner.uid), keepOwner);
    await adminDb.doc(`legalHolds/${held.uid}`).delete();
  });
});
