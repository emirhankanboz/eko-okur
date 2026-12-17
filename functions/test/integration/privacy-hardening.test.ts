/**
 * Gizlilik sıkılaştırmaları (2026-11-27) — YALNIZCA izole emulator (helpers.ts fail-closed korumaları geçerli).
 * 1) silme sırasında quiz/oyun başlatma, 3) düello bölümü sadeleştirme + eski kayıt geçişi, 4) herkese açık profil
 * alanları + geçiş scripti, 5) teslim kanıtı işareti/erişim/sahipsiz kayıt, 6) denetim kaydı bütünlüğü.
 */
import { after, before, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
// helpers ÖNCE: izole proje kimliğiyle Admin uygulamasını başlatır.
import {
  adminAuth,
  adminDb,
  createTestUser,
  expectCallError,
  makeAdmin,
  makeMarketEligible,
  PROJECT_ID,
  rid,
  TestUser,
  userDoc,
} from './helpers';
import { getStorage } from 'firebase-admin/storage';
import { connectFirestoreEmulator, doc, getDoc, getDocs, collection, getFirestore, setDoc, terminate, updateDoc } from 'firebase/firestore';
import { assertFails, initializeTestEnvironment, RulesTestEnvironment } from '@firebase/rules-unit-testing';
import { getBytes, ref, uploadBytes } from 'firebase/storage';
import { runPrivacyCleanup } from '../../scripts/privacy-cleanup';
import { PUBLIC_PROFILE_FIELDS } from '../../src/lib/publicProfile';
import { REDUCED_LEG_KEYS } from '../../src/lib/duelPrivacy';
import { QUIZ } from '../../src/config';

const CATEGORY = 'general';
const BUCKET = `${PROJECT_ID}.appspot.com`;
const STORAGE_HOST = process.env.FIREBASE_STORAGE_EMULATOR_HOST ?? process.env.STORAGE_EMULATOR_HOST ?? '127.0.0.1:19199';
if (STORAGE_HOST.endsWith(':9199')) throw new Error('GÜVENLİ OLMAYAN TEST: Storage canlı oturum portuna işaret ediyor.');
process.env.FIREBASE_STORAGE_EMULATOR_HOST = STORAGE_HOST;

async function seedQuestions(n = 10) {
  const batch = adminDb.batch();
  for (let i = 0; i < n; i++)
    batch.set(adminDb.collection('quizQuestions').doc(), {
      text: `Gizlilik testi soru ${i}?`, options: ['a', 'b', 'c', 'd'], correctIndex: 0, category: CATEGORY, published: true,
    });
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
const sessionsOf = async (colName: string, uid: string) => (await adminDb.collection(colName).where('uid', '==', uid).get()).size;
const clientDb = (u: TestUser) => {
  const [host, port] = process.env.FIRESTORE_EMULATOR_HOST!.split(':');
  const db = getFirestore(u.app);
  connectFirestoreEmulator(db, host, Number(port));
  return db;
};

const seeded: string[] = [];
before(async () => {
  await seedQuestions(10);
});
after(async () => {
  for (const p of seeded) await adminDb.doc(p).delete().catch(() => undefined);
});

describe('1) Silme sırasında quiz / Atık Avcısı başlatma', () => {
  test('silme işaretli veya profili olmayan kullanıcı oturum başlatamaz; hiçbir kayıt oluşmaz', async () => {
    const x = await createTestUser();
    await adminDb.doc(`users/${x.uid}`).update({ accountDeletion: { startedAt: new Date() } });
    await expectCallError(x.call('startQuiz', { category: CATEGORY }), 'failed-precondition');
    await expectCallError(x.call('startGame'), 'failed-precondition');
    assert.equal(await sessionsOf('quizSessions', x.uid), 0);
    assert.equal(await sessionsOf('gameSessions', x.uid), 0);
    assert.equal((await adminDb.doc(`users/${x.uid}/quizSeen/${CATEGORY}`).get()).exists, false);
    try {
      await x.call('startQuiz', { category: CATEGORY });
    } catch (e) {
      assert.equal((e as { details?: { reason?: string } }).details?.reason, 'profileNotFound'); // yerelleştirilmiş sebep
    }
    const y = await createTestUser({ register: false });
    try {
      await y.call('startGame');
      assert.fail('beklenen hata');
    } catch (e) {
      assert.equal((e as { code?: string }).code, 'functions/failed-precondition');
      assert.equal((e as { details?: { reason?: string } }).details?.reason, 'profileIncomplete');
    }
    assert.equal(await sessionsOf('gameSessions', y.uid), 0);
  });

  test('normal akış aynı: 10 soru, tekrar azaltma kaydı, oyun dizisi/süreleri; XP öncekiyle aynı', async () => {
    const u = await createTestUser();
    const q = await u.call<any>('startQuiz', { category: CATEGORY });
    assert.equal(q.questions.length, 10);
    assert.ok(q.questions.every((x: Record<string, unknown>) => x.correctIndex === undefined));
    const s = (await adminDb.doc(`quizSessions/${q.sessionId}`).get()).data()!;
    assert.equal(s.uid, u.uid);
    assert.equal(s.status, 'active');
    assert.deepEqual(s.questionIds, q.questions.map((x: { id: string }) => x.id));
    const seen = (await adminDb.doc(`users/${u.uid}/quizSeen/${CATEGORY}`).get()).data()!;
    assert.ok(q.questions.every((x: { id: string }) => seen.ids.includes(x.id)));
    const r = await u.call<any>('submitQuiz', { sessionId: q.sessionId, answers: s.correct });
    assert.equal(r.correctCount, 10);
    assert.equal(r.baseXp, 10 * QUIZ.xpPerCorrect); // puanlama ve XP mekaniği aynı (ayrıntı: flows.test.ts)
    assert.ok(r.xpAwarded > 0);
    const g = await u.call<any>('startGame');
    assert.ok(Array.isArray(g.sequence) && g.sequence.length > 0);
    for (const k of ['durationMs', 'spawnIntervalMs', 'pointsPerCorrect']) assert.equal(typeof g[k], 'number');
    assert.equal((await adminDb.doc(`gameSessions/${g.sessionId}`).get()).data()!.uid, u.uid);
  });

  test('eşzamanlı silme + quiz/oyun başlatma: sahipsiz oturum veya alt kayıt kalmaz', async () => {
    const a = await createTestUser();
    const results = await Promise.allSettled([
      a.call('deleteAccount'),
      ...Array.from({ length: 4 }, () => a.call('startQuiz', { category: CATEGORY })),
      ...Array.from({ length: 4 }, () => a.call('startGame')),
    ]);
    assert.equal(results[0].status, 'fulfilled', String((results[0] as PromiseRejectedResult).reason));
    assert.equal(await sessionsOf('quizSessions', a.uid), 0);
    assert.equal(await sessionsOf('gameSessions', a.uid), 0);
    assert.deepEqual((await adminDb.doc(`users/${a.uid}`).listCollections()).map((c) => c.id), []);
    assert.equal((await adminDb.doc(`users/${a.uid}`).get()).exists, false);
    await expectCallError(a.call('startQuiz', { category: CATEGORY }).catch((e) => {
      if ((e as { code?: string }).code === 'functions/unauthenticated') throw Object.assign(new Error(), { code: 'functions/failed-precondition' });
      throw e;
    }), 'failed-precondition');
  });
});

describe('3) Düello: silinen tarafın bölümü sadeleşir; rakip ve sonuç korunur', () => {
  test('cevaplar ve başlama zamanı kaldırılır; rakibin cevapları/kartı/istatistiği/XP değişmez; tekrar deneme güvenli', async () => {
    const s = await createTestUser();
    const r = await createTestUser();
    await makeFriends(s, r);
    const d = (await s.call<any>('startDuel', { toUid: r.uid, category: CATEGORY })).duelId as string;
    await play(s, d, 0);
    await play(r, d, 1);
    const before = (await adminDb.doc(`duelSessions/${d}`).get()).data()!;
    const rBefore = await userDoc(r.uid);
    const cardBefore = (await adminDb.doc(`users/${r.uid}/duels/${d}`).get()).data()!;
    await s.call('deleteAccount');
    const after = (await adminDb.doc(`duelSessions/${d}`).get()).data()!;
    const [tok] = Object.keys(after.legs).filter((k) => k.startsWith('deleted_'));
    assert.ok(tok);
    assert.deepEqual(Object.keys(after.legs[tok]).sort(), [...REDUCED_LEG_KEYS].sort());
    assert.equal(after.legs[tok].score, before.legs[s.uid].score);
    assert.equal(after.legs[tok].timeMs, before.legs[s.uid].timeMs);
    assert.deepEqual(after.legs[r.uid], before.legs[r.uid], 'rakibin bölümü (cevaplar dahil) aynen');
    assert.deepEqual(after.questions, before.questions);
    assert.equal(after.result.scores[r.uid], before.result.scores[r.uid]);
    const card = (await adminDb.doc(`users/${r.uid}/duels/${d}`).get()).data()!;
    for (const k of ['outcome', 'myScore', 'oppScore', 'myTimeMs', 'oppTimeMs', 'overallStatus']) assert.deepEqual(card[k], cardBefore[k], k);
    const rAfter = await userDoc(r.uid);
    assert.deepEqual(rAfter.duelStats, rBefore.duelStats);
    assert.equal(rAfter.totalXp, rBefore.totalXp);
    assert.equal(rAfter.spendableXp, rBefore.spendableXp);
  });

  test('eski biçimde arındırılmış kayıt: geçiş dry-run yazmaz, --apply yalnızca deleted_ bölümünü sadeleştirir, ikinci çalıştırma 0', async () => {
    const ref = adminDb.collection('duelSessions').doc();
    seeded.push(ref.path);
    const full = { status: 'done', startedAtMs: 123, answeredCount: 10, answers: Array(10).fill(1), score: 3, timeMs: 9_000, finishReason: 'completed' };
    const oldDoc = {
      pairKey: 'deleted_aaaaaaaaaaaaaaaaaaaaaaaa_uidR', uidA: 'deleted_aaaaaaaaaaaaaaaaaaaaaaaa', uidB: 'uidR', category: CATEGORY,
      status: 'completed', participantDeleted: true, closedReason: null,
      legs: { deleted_aaaaaaaaaaaaaaaaaaaaaaaa: full, uidR: { ...full, score: 7 } },
      result: { winnerUid: 'uidR', scores: { deleted_aaaaaaaaaaaaaaaaaaaaaaaa: 3, uidR: 7 }, times: {} },
    };
    await ref.set(oldDoc);
    const dry = await runPrivacyCleanup(adminDb, { apply: false, tasks: ['duelLegs'] });
    assert.ok(dry.changes.duelLegs.some((c) => c.path === ref.path));
    assert.equal(dry.written, 0);
    assert.deepEqual((await ref.get()).data(), oldDoc, 'dry-run hiçbir şey yazmamalı');
    const applied = await runPrivacyCleanup(adminDb, { apply: true, tasks: ['duelLegs'] });
    assert.ok(applied.written >= 1);
    const now = (await ref.get()).data()!;
    assert.deepEqual(now.legs.deleted_aaaaaaaaaaaaaaaaaaaaaaaa, { status: 'done', score: 3, timeMs: 9_000, finishReason: 'completed', answeredCount: 10 });
    assert.deepEqual(now.legs.uidR, oldDoc.legs.uidR);
    assert.deepEqual({ ...now, legs: null }, { ...oldDoc, legs: null }, 'diğer alanlar aynen');
    const again = await runPrivacyCleanup(adminDb, { apply: true, tasks: ['duelLegs'] });
    assert.equal(again.changes.duelLegs.length, 0);
    assert.equal(again.written, 0);
  });
});

describe('4) Herkese açık profil zaman alanları', () => {
  test('kayıt ve XP işleminden sonra herkese açık profilde yalnızca izinli alanlar; özel kayıtta tarih var', async () => {
    const u = await createTestUser();
    await u.call('dailyCheckIn');
    const pub = (await adminDb.doc(`publicProfiles/${u.uid}`).get()).data()!;
    for (const k of Object.keys(pub)) assert.ok((PUBLIC_PROFILE_FIELDS as readonly string[]).includes(k), `izinsiz alan: ${k}`);
    for (const k of ['createdAt', 'updatedAt', 'streakDay']) assert.ok(!(k in pub), k);
    assert.ok((await userDoc(u.uid)).createdAt, 'özel kayıtta createdAt korunur');
    // Liderlik tablosu ve kullanıcı adı araması çalışır
    const top = await adminDb.collection('publicProfiles').orderBy('totalXp', 'desc').limit(500).get();
    assert.ok(top.docs.some((d) => d.id === u.uid));
    const found = await adminDb.collection('publicProfiles').where('usernameLower', '>=', u.username).where('usernameLower', '<', `${u.username}`).get();
    assert.ok(found.docs.some((d) => d.id === u.uid));
  });

  test('geçiş: dry-run yazmaz; --apply yalnızca 3 alanı siler, diğer alanlar aynı; tekrar çalıştırma 0 (idempotent)', async () => {
    const ids = ['legacyProfileA', 'legacyProfileB'];
    const base = { username: 'eski', usernameLower: 'eski', displayName: 'Eski', avatarId: null, totalXp: 50, weeklyXp: 5, weekKey: '2026-W48', badges: ['b1'], streak: 3 };
    for (const id of ids) {
      seeded.push(`publicProfiles/${id}`);
      await adminDb.doc(`publicProfiles/${id}`).set({ ...base, createdAt: new Date(1), updatedAt: new Date(2), streakDay: '2026-11-27' });
    }
    const snapBefore = (await adminDb.doc('publicProfiles/legacyProfileA').get()).data();
    const dry = await runPrivacyCleanup(adminDb, { apply: false, tasks: ['profileFields'] });
    assert.ok(ids.every((id) => dry.changes.profileFields.some((c) => c.path === `publicProfiles/${id}` && c.fields.length === 3)));
    assert.equal(dry.written, 0);
    assert.deepEqual((await adminDb.doc('publicProfiles/legacyProfileA').get()).data(), snapBefore);
    await runPrivacyCleanup(adminDb, { apply: true, tasks: ['profileFields'] });
    for (const id of ids) assert.deepEqual((await adminDb.doc(`publicProfiles/${id}`).get()).data(), base);
    const again = await runPrivacyCleanup(adminDb, { apply: true, tasks: ['profileFields'] });
    assert.equal(again.changes.profileFields.length, 0);
    assert.equal(again.written, 0);
  });
});

describe('5) Teslim kanıtları ve 6) yönetici denetim kayıtları', () => {
  let env: RulesTestEnvironment;
  before(async () => {
    const [host, port] = STORAGE_HOST.split(':');
    env = await initializeTestEnvironment({
      projectId: PROJECT_ID,
      storage: { rules: readFileSync(resolve(__dirname, '../../../../storage.rules'), 'utf8'), host, port: Number(port) },
    });
  });
  after(async () => env?.cleanup());

  test('istemci SDK ile kanıt dosyası okunamaz/yazılamaz (yönetici dahil; yönetici sunucu fonksiyonuyla görür)', async () => {
    const path = 'claimProofs/testClaimAbc/1700000000000.png';
    await env.withSecurityRulesDisabled(async (ctx) => {
      await uploadBytes(ref(ctx.storage(`gs://${BUCKET}`), path), new Uint8Array([137, 80, 78, 71]), { contentType: 'image/png' });
    });
    const st = (c: ReturnType<RulesTestEnvironment['unauthenticatedContext']>) => ref(c.storage(`gs://${BUCKET}`), path);
    await assertFails(getBytes(st(env.unauthenticatedContext())));
    await assertFails(getBytes(st(env.authenticatedContext('normalUser'))));
    await assertFails(uploadBytes(st(env.authenticatedContext('normalUser')), new Uint8Array([1]), { contentType: 'image/png' }));
    // 2026-11-27: aktif kural istemci erişimini yönetici için de kapatır (görüntüleme: adminGetClaimProof, proof-tokens testi).
    await assertFails(getBytes(st(env.authenticatedContext('admin1', { admin: true }))));
    await assertFails(uploadBytes(st(env.authenticatedContext('admin1', { admin: true })), new Uint8Array([137, 80, 78, 71]), { contentType: 'image/png' }));
  });

  test('hesap silmede talebe silinme tarihi + saklama işareti; kanıt dosyası SİLİNMEZ', async () => {
    const u = await createTestUser();
    await makeMarketEligible(u, 10_000);
    const admin = await createTestUser();
    await makeAdmin(admin);
    seeded.push('rewards/itest_privacy_bag');
    await adminDb.doc('rewards/itest_privacy_bag').set({
      name: 'Test Çanta', description: 'Test.', name_en: 'Test Bag', description_en: 'Test.', priceXp: 100, active: true, stock: 5,
    });
    const { claimId } = await u.call<any>('redeemReward', { rewardId: 'itest_privacy_bag', requestId: rid() });
    const proofPath = `claimProofs/${claimId}/1700000000001.png`;
    await getStorage().bucket(BUCKET).file(proofPath).save(Buffer.from([137, 80, 78, 71]), { contentType: 'image/png' });
    await admin.call('adminUpdateClaim', { claimId, status: 'completed', proofPath });
    await u.call('deleteAccount');
    const c = (await adminDb.doc(`rewardClaims/${claimId}`).get()).data()!;
    assert.equal(c.uid, null);
    assert.ok(c.userDeletedAt, 'silinme tarihi');
    assert.equal(c.proofRetentionReview, 'pendingLegalDecision');
    assert.equal(c.proofPath, proofPath);
    const [exists] = await getStorage().bucket(BUCKET).file(proofPath).exists();
    assert.equal(exists, true, 'kanıt dosyası silinmemeli');
  });

  test('sahipsiz kanıt kaydı: yalnızca yönetici, yalnızca geçerli yol; bağlantı/anahtar yazılmaz', async () => {
    const admin = await createTestUser();
    await makeAdmin(admin);
    const user = await createTestUser();
    await expectCallError(user.call('adminRecordOrphanProof', { claimId: 'abcdef12345', proofPath: 'claimProofs/abcdef12345/1.png' }), 'permission-denied');
    for (const bad of ['claimProofs/other12345/1.png', 'claimProofs/abcdef12345/x.png', 'https://x/claimProofs/abcdef12345/1.png', 'claimProofs/abcdef12345/1.png?token=1'])
      await expectCallError(admin.call('adminRecordOrphanProof', { claimId: 'abcdef12345', proofPath: bad }), 'invalid-argument');
    await admin.call('adminRecordOrphanProof', { claimId: 'abcdef12345', proofPath: 'claimProofs/abcdef12345/1700000000002.jpg' });
    const a = await adminDb.collection('adminAudit').where('action', '==', 'orphan_proof').where('target', '==', 'abcdef12345').get();
    assert.equal(a.size, 1);
    const blob = JSON.stringify(a.docs[0].data());
    assert.ok(!/http|token|alt=media/i.test(blob), blob);
  });

  // K10 (2026-12-03, kullanıcı kararı): eski beklenti "denetim kaydı silmede DEĞİŞMEZ" yerine — kayıt REDAKTE edilir (uid ve
  // serbest metin kalkar; yönetici/eylem/tarih korunur; redaksiyon kaydıyla belgelenir). Not ve istemci erişim kuralları aynen.
  test('denetim kaydı silmede redakte edilir (belgeli); ayrı not uid içermez; tekrar silme bozmaz; istemciler okuyamaz/yazamaz', async () => {
    const admin = await createTestUser();
    await makeAdmin(admin);
    const u = await createTestUser();
    await expectCallError(admin.call('adminGetUserEmail', { uid: u.uid, reason: 'x'.repeat(201) }), 'invalid-argument');
    await admin.call('adminGetUserEmail', { uid: u.uid, reason: 'x'.repeat(200) });
    await admin.call('adminGetUserEmail', { uid: u.uid, reason: 'Ödül teslimatı' });
    const audits = await adminDb.collection('adminAudit').where('target', '==', u.uid).get();
    assert.equal(audits.size, 2);
    const before = Object.fromEntries(audits.docs.map((d) => [d.id, d.data()]));
    await u.call('deleteAccount');
    const notes: Record<string, FirebaseFirestore.DocumentData> = {};
    for (const id of Object.keys(before)) {
      const now = (await adminDb.doc(`adminAudit/${id}`).get()).data()!;
      assert.equal(now.adminUid, before[id].adminUid, 'yönetici korunur');
      assert.equal(now.action, before[id].action, 'eylem korunur');
      assert.ok(now.at.isEqual(before[id].at), 'tarih korunur');
      assert.equal(now.redacted, true);
      assert.ok(!JSON.stringify(now).includes(u.uid), 'uid kalmaz');
      assert.ok(!('reason' in now), 'serbest gerekçe kalmaz');
      const red = (await adminDb.doc(`adminAuditRedactions/${id}`).get()).data()!;
      assert.ok(red && !JSON.stringify(red).includes(u.uid) && !JSON.stringify(red).includes('Ödül teslimatı'), 'eski değer kopyalanmaz');
      const n = (await adminDb.doc(`adminAuditAnnotations/${id}`).get()).data()!;
      assert.equal(n.subjectDeleted, true);
      assert.equal(n.auditId, id);
      assert.ok(!JSON.stringify(n).includes(u.uid), 'not uid içermemeli');
      notes[id] = n;
    }
    // Tekrar (eski belirteçle) silme çağrısı notları değiştirmez
    await u.call('deleteAccount').catch(() => undefined);
    for (const id of Object.keys(notes)) assert.deepEqual((await adminDb.doc(`adminAuditAnnotations/${id}`).get()).data(), notes[id]);

    const id0 = Object.keys(before)[0];
    // K10: istemci denemelerinden sonra karşılaştırılacak hâl = REDAKTE edilmiş kayıt (silmeden önceki hâl değil).
    const redacted0 = (await adminDb.doc(`adminAudit/${id0}`).get()).data();
    const other = await createTestUser();
    const dbO = clientDb(other);
    const dbA = clientDb(admin);
    try {
      await assert.rejects(getDoc(doc(dbO, `adminAudit/${id0}`)));
      await assert.rejects(getDocs(collection(dbO, 'adminAudit')));
      await assert.rejects(getDoc(doc(dbO, `adminAuditAnnotations/${id0}`)));
      await assert.rejects(getDoc(doc(dbA, `adminAuditAnnotations/${id0}`)));
      await assert.rejects(updateDoc(doc(dbA, `adminAudit/${id0}`), { reason: 'değişti' }));
      await assert.rejects(setDoc(doc(dbO, `adminAuditAnnotations/${id0}`), { subjectDeleted: false }));
      await assert.rejects(setDoc(doc(dbA, 'adminAudit/fake'), { action: 'x' }));
      // Yönetici kendi panelinde denetim kaydını okuyabilir (mevcut kural)
      await getDoc(doc(dbA, `adminAudit/${id0}`));
    } finally {
      await terminate(dbO);
      await terminate(dbA);
    }
    assert.deepEqual((await adminDb.doc(`adminAudit/${id0}`).get()).data(), redacted0, 'istemci denemeleri kaydı değiştirmedi');
    await assert.rejects(adminAuth.getUser(u.uid));
  });
});
