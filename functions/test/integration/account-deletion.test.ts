/**
 * Hesap silme: düello kayıtlarının kimlikten arındırılması, yarış koşulları, tekrar denenebilirlik ve
 * onay dili kayıtları (2026-11-27). YALNIZCA izole emulator (helpers.ts fail-closed korumaları geçerli);
 * kalıcı emulator verisine ve gerçek hesaplara hiçbir koşulda dokunmaz.
 */
import { before, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { connectFirestoreEmulator, doc, getDoc, getFirestore, terminate, updateDoc } from 'firebase/firestore';
// helpers ÖNCE yüklenir: izole proje kimliğiyle Admin uygulamasını başlatır (fail-closed denetimleri dahil);
// accountDeletion → firebase.ts aynı uygulamayı kullanır.
import { adminAuth, adminDb, createTestUser, expectCallError, TestUser, userDoc } from './helpers';
import { pairKey } from '../../src/lib/rules';
import { scrubUserDuels } from '../../src/lib/accountDeletion';

const CATEGORY = 'general';

async function makeFriends(a: TestUser, b: TestUser) {
  await a.call('sendFriendRequest', { username: b.username });
  await b.call('respondFriendRequest', { requestId: `${a.uid}_${b.uid}`, accept: true });
}

async function seedQuestions(n = 10) {
  const batch = adminDb.batch();
  for (let i = 0; i < n; i++) {
    batch.set(adminDb.collection('quizQuestions').doc(), {
      text: `Silme testi soru ${i}?`,
      options: ['a', 'b', 'c', 'd'],
      correctIndex: 0,
      category: CATEGORY,
      published: true,
    });
  }
  await batch.commit();
}

/** Bölümü başlatır ve [count] soruyu sırayla cevaplar (0 = doğru, 1 = yanlış). */
async function play(u: TestUser, duelId: string, answerIndex: 0 | 1, count = 10) {
  await u.call('startDuelLeg', { duelId });
  for (let i = 0; i < count; i++) await u.call('submitDuelAnswer', { duelId, questionIndex: i, answerIndex });
}

const card = async (uid: string, duelId: string) => (await adminDb.doc(`users/${uid}/duels/${duelId}`).get()).data();
const session = async (duelId: string) => (await adminDb.doc(`duelSessions/${duelId}`).get()).data()!;

/** Rakiplerin korunması gereken hesap değerleri (XP, istatistik). */
async function keep(uid: string) {
  const u = await userDoc(uid);
  return { totalXp: u.totalXp, spendableXp: u.spendableXp, duelStats: u.duelStats ?? null, badges: u.badges };
}

async function expectAnyCallError(p: Promise<unknown>, codes: string[]) {
  try {
    await p;
  } catch (e) {
    const c = ((e as { code?: string }).code ?? '').replace('functions/', '');
    assert.ok(codes.includes(c), `beklenen ${codes.join('|')}, alınan ${c}: ${(e as Error).message}`);
    return;
  }
  assert.fail(`hata bekleniyordu (${codes.join('|')})`);
}

/** Silinen kullanıcının (uid, kullanıcı adı) hiçbir kayıtta — rakip kartları dahil — kalmadığını doğrular. */
async function assertNoTrace(deleted: TestUser, others: TestUser[]) {
  const uid = deleted.uid;
  assert.equal((await adminDb.doc(`users/${uid}`).get()).exists, false, 'users belgesi');
  assert.deepEqual((await adminDb.doc(`users/${uid}`).listCollections()).map((c) => c.id), [], 'alt koleksiyon kalmamalı');
  assert.equal((await adminDb.doc(`publicProfiles/${uid}`).get()).exists, false, 'herkese açık profil');
  const name = await adminDb.doc(`usernames/${deleted.username}`).get();
  assert.ok(!name.exists || name.data()!.uid !== uid, 'kullanıcı adı rezervasyonu');
  for (const [colName, fields] of [
    ['friendRequests', ['from', 'to']],
    ['duelSessions', ['uidA', 'uidB']],
    ['quizSessions', ['uid']],
    ['gameSessions', ['uid']],
    ['rewardClaims', ['uid']],
  ] as const) {
    for (const f of fields) {
      const q = await adminDb.collection(colName).where(f, '==', uid).get();
      assert.equal(q.size, 0, `${colName}.${f}`);
    }
  }
  for (const colName of ['duelSessions', 'duelLocks', 'friendRequests', 'publicProfiles']) {
    const all = await adminDb.collection(colName).get();
    for (const d of all.docs) {
      const blob = d.id + JSON.stringify(d.data());
      assert.ok(!blob.includes(uid), `${colName}/${d.id} silinen uid'yi içeriyor`);
    }
  }
  for (const o of others) {
    assert.equal((await adminDb.doc(`users/${o.uid}/friends/${uid}`).get()).exists, false, 'arkadaş kaydı');
    const cards = await adminDb.collection(`users/${o.uid}/duels`).get();
    for (const c of cards.docs) {
      const blob = JSON.stringify(c.data());
      assert.ok(!blob.includes(uid) && !blob.includes(deleted.username), `rakip kartı ${c.id} kimlik içeriyor`);
    }
    const friends = await adminDb.collection(`users/${o.uid}/friends`).get();
    for (const f of friends.docs) assert.ok(!JSON.stringify(f.data()).includes(deleted.username));
  }
  await assert.rejects(adminAuth.getUser(uid), 'Auth hesabı silinmiş olmalı');
}

before(async () => {
  await seedQuestions(12);
});

describe('Hesap silme: düello kayıtları (tamamlanmış / iptal / süresi dolmuş / bekleyen / aktif)', () => {
  test('rakibin geçmişi, skorları, sonuçları ve XP değerleri korunur; kimlik alanları kaldırılır', async () => {
    const s = await createTestUser();
    const r = await createTestUser();
    const r2 = await createTestUser();
    const r3 = await createTestUser();
    await makeFriends(s, r);
    await makeFriends(s, r2);
    await makeFriends(r3, s);

    // d1: tamamlanmış — S 10 doğru, R 10 yanlış → S kazanır.
    const d1 = (await s.call<any>('startDuel', { toUid: r.uid, category: CATEGORY })).duelId as string;
    await play(s, d1, 0);
    await play(r, d1, 1);
    assert.equal((await session(d1)).status, 'completed');
    // d2: iptal edilmiş (R davet edip iptal etti)
    const d2 = (await r.call<any>('startDuel', { toUid: s.uid, category: CATEGORY })).duelId as string;
    await r.call('cancelDuel', { duelId: d2 });
    // d3: süresi dolmuş (voided)
    const d3 = (await s.call<any>('startDuel', { toUid: r.uid, category: CATEGORY })).duelId as string;
    await adminDb.doc(`duelSessions/${d3}`).update({ expiresAtMs: Date.now() - 1 });
    await r.call('syncMyDuels');
    assert.equal((await session(d3)).status, 'voided');
    // d4: açık ama doğal olarak sonuçlanmış: S bitirdi, R'nin 150 sn'si doldu (henüz uzlaştırılmadı)
    const d4 = (await s.call<any>('startDuel', { toUid: r.uid, category: CATEGORY })).duelId as string;
    await play(s, d4, 0);
    await play(r, d4, 0, 2);
    await adminDb.doc(`duelSessions/${d4}`).update({ [`legs.${r.uid}.startedAtMs`]: Date.now() - 151_000 });
    // d5: bekleyen (iki taraf da başlamadı) — R2 ile
    const d5 = (await s.call<any>('startDuel', { toUid: r2.uid, category: CATEGORY })).duelId as string;
    // d6: aktif — R3 bölümünü bitirdi, S başlamadı
    const d6 = (await r3.call<any>('startDuel', { toUid: s.uid, category: CATEGORY })).duelId as string;
    await play(r3, d6, 0);

    const before = { r: await keep(r.uid), r2: await keep(r2.uid), r3: await keep(r3.uid) };
    const cardsBefore = { d1: await card(r.uid, d1), d6: await card(r3.uid, d6) };
    assert.equal(before.r.duelStats.losses, 1);

    await s.call('deleteAccount');

    // Tüm rakip kartları: kimlik alanları null, opponentDeleted.
    for (const [uid, id] of [[r.uid, d1], [r.uid, d2], [r.uid, d3], [r.uid, d4], [r2.uid, d5], [r3.uid, d6]] as const) {
      const c = (await card(uid, id))!;
      assert.equal(c.opponentDeleted, true, id);
      for (const k of ['opponentUid', 'opponentUsername', 'opponentDisplayName', 'opponentAvatarId'])
        assert.equal(c[k], null, `${id}.${k}`);
      const sd = await session(id);
      assert.equal(sd.participantDeleted, true, id);
      assert.ok(!JSON.stringify(sd).includes(s.uid), `${id} oturumu uid içermemeli`);
    }
    // d1 tamamlanmış: sonuç ve skorlar aynen
    const c1 = (await card(r.uid, d1))!;
    for (const k of ['overallStatus', 'outcome', 'myScore', 'oppScore', 'myTimeMs', 'oppTimeMs', 'myLegStatus', 'category'])
      assert.deepEqual(c1[k], cardsBefore.d1![k], `d1.${k}`);
    const s1 = await session(d1);
    assert.equal(s1.status, 'completed');
    assert.equal(s1.result.scores[r.uid], 0);
    assert.ok(Object.values(s1.result.scores).includes(10));
    assert.ok(String(s1.result.winnerUid).startsWith('deleted_'));
    // d2 iptal, d3 süresi dolmuş: durum değişmez
    assert.equal((await card(r.uid, d2))!.overallStatus, 'cancelled');
    assert.equal((await session(d2)).closedReason ?? null, null);
    assert.equal((await card(r.uid, d3))!.overallStatus, 'voided');
    // d4: silmeden önce normal uzlaştırma → doğal sonuç (R zaman aşımı, S kazandı) korunur
    const c4 = (await card(r.uid, d4))!;
    assert.equal(c4.overallStatus, 'completed');
    assert.equal(c4.outcome, 'loss');
    assert.equal(c4.oppScore, 10);
    // d5 bekleyen ve d6 aktif → iptal (istatistik üretmez); R3'ün kendi skoru kartında kalır
    const c5 = (await card(r2.uid, d5))!;
    assert.equal(c5.overallStatus, 'cancelled');
    assert.equal((await session(d5)).closedReason, 'participantDeleted');
    const c6 = (await card(r3.uid, d6))!;
    assert.equal(c6.overallStatus, 'cancelled');
    assert.equal(c6.myScore, cardsBefore.d6!.myScore);
    assert.equal(c6.myLegStatus, 'done');
    assert.equal(c6.outcome, null);

    // XP ve istatistikler: R yalnızca d4'ün doğal sonucuyla (+1 mağlubiyet); R2/R3 hiç değişmez
    const after = { r: await keep(r.uid), r2: await keep(r2.uid), r3: await keep(r3.uid) };
    assert.deepEqual(after.r2, before.r2);
    assert.deepEqual(after.r3, before.r3);
    assert.equal(after.r.totalXp, before.r.totalXp);
    assert.equal(after.r.spendableXp, before.r.spendableXp);
    assert.deepEqual(after.r.duelStats, { ...before.r.duelStats, losses: before.r.duelStats.losses + 1 });

    // Kilitler (belge kimliği silinen uid'yi içerir) kaldırıldı; iptal edilen düello oynanamaz
    for (const o of [r, r2, r3]) assert.equal((await adminDb.doc(`duelLocks/${pairKey(s.uid, o.uid)}`).get()).exists, false);
    const late = await r3.call<any>('submitDuelAnswer', { duelId: d6, questionIndex: 0, answerIndex: 0 });
    assert.equal(late.accepted, false);
    assert.equal((await r2.call<any>('startDuelLeg', { duelId: d5 })).started, false);
    assert.deepEqual(await r.call('syncMyDuels'), { reconciled: 0 });

    await assertNoTrace(s, [r, r2, r3]);
  });
});

describe('Hesap silme: yarış koşulları ve yeniden oluşturma', () => {
  test('silme ile eşzamanlı düello/arkadaşlık/profil/onay işlemleri silinen kullanıcının verisini yeniden oluşturmaz', async () => {
    const a = await createTestUser();
    const b = await createTestUser();
    const c = await createTestUser();
    const e = await createTestUser();
    await makeFriends(a, b);
    await makeFriends(a, c);
    const { duelId } = await c.call<any>('startDuel', { toUid: a.uid, category: CATEGORY });
    await a.call('sendFriendRequest', { username: e.username });
    const cBefore = await keep(c.uid);

    const results = await Promise.allSettled([
      a.call('deleteAccount'),
      b.call('startDuel', { toUid: a.uid, category: CATEGORY }),
      e.call('respondFriendRequest', { requestId: `${a.uid}_${e.uid}`, accept: true }),
      play(c, duelId, 0),
      a.call('updateProfile', { displayName: 'Yeniden Ad' }),
      a.call('updateConsent', { explicitConsent: true, explicitConsentLanguage: 'en' }),
      a.call('dailyCheckIn'),
      b.call('sendFriendRequest', { username: a.username }),
    ]);
    assert.equal(results[0].status, 'fulfilled', `silme başarısız: ${(results[0] as PromiseRejectedResult).reason}`);
    // Bir yarış, silme bittikten sonra yeni bir B↔A düellosu bıraktıysa bu da arındırılmış olmalı → assertNoTrace.
    await assertNoTrace(a, [b, c, e]);
    const cc = (await card(c.uid, duelId))!;
    assert.equal(cc.opponentDeleted, true);
    assert.equal(cc.overallStatus, 'cancelled'); // A başlamamıştı → doğal sonuç yok → iptal
    assert.deepEqual(await keep(c.uid), cBefore, "C'nin XP/istatistikleri değişmez");
  });

  test('silme başlamışken (işaretli, profil kaldırılmış) yeni düello/arkadaşlık/XP/profil/onay yazımı reddedilir', async () => {
    const x = await createTestUser();
    const f = await createTestUser();
    const g = await createTestUser();
    await makeFriends(x, f);
    await x.call('sendFriendRequest', { username: g.username });
    // deleteAccount 0. adımının sonrası (ör. işlem bu noktada kesildi) birebir canlandırılır
    await adminDb.doc(`users/${x.uid}`).update({ accountDeletion: { startedAt: new Date() } });
    await adminDb.doc(`publicProfiles/${x.uid}`).delete();
    await adminDb.doc(`usernames/${x.username}`).delete();

    await expectCallError(f.call('startDuel', { toUid: x.uid, category: CATEGORY }), 'failed-precondition');
    await expectCallError(g.call('respondFriendRequest', { requestId: `${x.uid}_${g.uid}`, accept: true }), 'not-found');
    await expectCallError(f.call('sendFriendRequest', { username: x.username }), 'not-found');
    await expectCallError(x.call('dailyCheckIn'), 'failed-precondition');
    await expectCallError(x.call('updateProfile', { displayName: 'Yeni' }), 'failed-precondition');
    await expectCallError(x.call('updateConsent', { explicitConsent: true, explicitConsentLanguage: 'tr' }), 'failed-precondition');
    assert.equal((await adminDb.doc(`publicProfiles/${x.uid}`).get()).exists, false);
    assert.equal((await adminDb.doc(`users/${g.uid}/friends/${x.uid}`).get()).exists, false);

    await x.call('deleteAccount'); // yarıda kalan silme aynı çağrıyla tamamlanır
    await assertNoTrace(x, [f, g]);
  });

  test('silme tamamlandıktan sonra eski kimlik belirteciyle veri yeniden oluşturulamaz', async () => {
    const a = await createTestUser();
    const b = await createTestUser();
    await makeFriends(a, b);
    await a.call('deleteAccount');
    await expectAnyCallError(
      a.call('completeRegistration', { username: a.username, displayName: 'Geri', kvkkNoticeAcknowledged: true, explicitConsent: false }),
      ['failed-precondition', 'unauthenticated'],
    );
    await expectAnyCallError(a.call('updateConsent', { explicitConsent: true }), ['failed-precondition', 'unauthenticated']);
    await expectAnyCallError(a.call('dailyCheckIn'), ['failed-precondition', 'unauthenticated']);
    await expectAnyCallError(a.call('updateProfile', { displayName: 'Geri' }), ['failed-precondition', 'unauthenticated']);
    await expectCallError(b.call('startDuel', { toUid: a.uid, category: CATEGORY }), 'failed-precondition');
    await expectCallError(b.call('sendFriendRequest', { username: a.username }), 'not-found');
    await assertNoTrace(a, [b]);
  });
});

describe('Hesap silme: tekrar denenebilirlik', () => {
  test('düelloları kısmen işlenmiş bir silme tamamlanır; rakip kartı bir kez ve doğru arındırılır', async () => {
    const a = await createTestUser();
    const b = await createTestUser();
    await makeFriends(a, b);
    const d = (await a.call<any>('startDuel', { toUid: b.uid, category: CATEGORY })).duelId as string;
    await play(a, d, 1);
    await play(b, d, 0);
    const bBefore = await keep(b.uid);
    const cardBefore = (await card(b.uid, d))!;
    // Önceki bir denemede yalnızca düello adımı tamamlanmış gibi (sonra işlem kesilmiş)
    const first = await scrubUserDuels(a.uid, async () => undefined);
    assert.deepEqual(first, { duels: 1, scrubbed: 1, cancelled: 0, cardsUpdated: 1, removed: 0 });
    const again = await scrubUserDuels(a.uid, async () => undefined);
    assert.equal(again.scrubbed + again.cardsUpdated, 0, 'ikinci geçiş hiçbir şeyi değiştirmemeli');

    await a.call('deleteAccount');
    const c = (await card(b.uid, d))!;
    assert.equal(c.outcome, cardBefore.outcome);
    assert.equal(c.myScore, cardBefore.myScore);
    assert.equal(c.opponentDeleted, true);
    assert.deepEqual(await keep(b.uid), bBefore);
    await assertNoTrace(a, [b]);
  });

  test('eşzamanlı iki silme çağrısı ve tamamlandıktan sonraki üçüncü çağrı tutarlı sonuç verir', async () => {
    const a = await createTestUser();
    const b = await createTestUser();
    await makeFriends(a, b);
    const d = (await b.call<any>('startDuel', { toUid: a.uid, category: CATEGORY })).duelId as string;
    await play(b, d, 0);
    const bBefore = await keep(b.uid);
    const results = await Promise.allSettled([a.call('deleteAccount'), a.call('deleteAccount')]);
    assert.ok(results.some((x) => x.status === 'fulfilled'), 'en az bir çağrı tamamlanmalı');
    try {
      await a.call('deleteAccount');
    } catch (e) {
      assert.ok(['functions/unauthenticated', 'functions/failed-precondition'].includes((e as { code: string }).code));
    }
    assert.equal((await card(b.uid, d))!.overallStatus, 'cancelled');
    assert.deepEqual(await keep(b.uid), bBefore);
    await assertNoTrace(a, [b]);
  });
});

describe('Onay kayıtları: metin dili (kvkkNoticeLanguage / explicitConsentLanguage)', () => {
  const register = (u: TestUser, extra: Record<string, unknown>) =>
    u.call('completeRegistration', {
      username: u.username,
      displayName: 'Dil Testi',
      kvkkNoticeAcknowledged: true,
      explicitConsent: false,
      ...extra,
    });

  test('kayıtta onay anındaki diller ayrı ayrı yazılır; sürümler değişmez', async () => {
    const u = await createTestUser({ register: false });
    await register(u, { explicitConsent: true, kvkkNoticeLanguage: 'en', explicitConsentLanguage: 'tr' });
    const c = (await userDoc(u.uid)).consents;
    assert.equal(c.kvkkNoticeLanguage, 'en');
    assert.equal(c.explicitConsentLanguage, 'tr');
    assert.equal(c.explicitConsent, true);
    assert.equal(c.kvkkNoticeVersion, '2026-11-v1');
    assert.equal(c.explicitConsentVersion, '2026-11-v1');
    assert.ok(c.kvkkNoticeAcknowledgedAt && c.explicitConsentAt);
  });

  test('dil gönderilmezse (eski uygulama / açık rıza kutusuna dokunulmadı) alan yazılmaz', async () => {
    const old = await createTestUser(); // eski istemci: dil alanı yok
    const c0 = (await userDoc(old.uid)).consents;
    assert.ok(!('kvkkNoticeLanguage' in c0) && !('explicitConsentLanguage' in c0));
    const u = await createTestUser({ register: false });
    await register(u, { kvkkNoticeLanguage: 'tr' });
    const c = (await userDoc(u.uid)).consents;
    assert.equal(c.kvkkNoticeLanguage, 'tr');
    assert.ok(!('explicitConsentLanguage' in c));
  });

  test('geçersiz dil değerleri reddedilir ve profil oluşturulmaz', async () => {
    for (const field of ['kvkkNoticeLanguage', 'explicitConsentLanguage']) {
      for (const v of ['de', 'TR', 'en_GB', '', 1, true]) {
        const u = await createTestUser({ register: false });
        await expectCallError(register(u, { [field]: v }), 'invalid-argument');
        assert.equal((await adminDb.doc(`users/${u.uid}`).get()).exists, false, `${field}=${JSON.stringify(v)}`);
      }
    }
  });

  test('açık rızanın geri alınması: karar, tarih ve dil kaydedilir; aydınlatma kaydı değişmez', async () => {
    const u = await createTestUser({ register: false });
    await register(u, { explicitConsent: true, kvkkNoticeLanguage: 'tr', explicitConsentLanguage: 'tr' });
    const before = (await userDoc(u.uid)).consents;
    await new Promise((r) => setTimeout(r, 20));
    await u.call('updateConsent', { explicitConsent: false, explicitConsentLanguage: 'en' });
    const after = (await userDoc(u.uid)).consents;
    assert.equal(after.explicitConsent, false);
    assert.equal(after.explicitConsentLanguage, 'en');
    assert.equal(after.explicitConsentVersion, '2026-11-v1');
    assert.ok(after.explicitConsentAt.toMillis() > before.explicitConsentAt.toMillis());
    for (const k of ['kvkkNoticeVersion', 'kvkkNoticeLanguage']) assert.equal(after[k], before[k], k);
    assert.ok(after.kvkkNoticeAcknowledgedAt.isEqual(before.kvkkNoticeAcknowledgedAt));
    // Eski istemci dil göndermezse önceki dil yeni karara bağlanmaz
    await u.call('updateConsent', { explicitConsent: true });
    const old = (await userDoc(u.uid)).consents;
    assert.equal(old.explicitConsent, true);
    assert.ok(!('explicitConsentLanguage' in old));
    // Geçersiz dil → reddedilir, kayıt değişmez
    await expectCallError(u.call('updateConsent', { explicitConsent: false, explicitConsentLanguage: 'fr' }), 'invalid-argument');
    assert.deepEqual((await userDoc(u.uid)).consents, old);
  });

  test('eski (dilsiz) kayıtlar geriye dönük doldurulmaz; yalnızca yeni açık rıza kararı dil alır', async () => {
    const u = await createTestUser();
    const before = (await userDoc(u.uid)).consents;
    await u.call('updateConsent', { explicitConsent: true, explicitConsentLanguage: 'en' });
    const after = (await userDoc(u.uid)).consents;
    assert.ok(!('kvkkNoticeLanguage' in after), 'aydınlatma kaydına dil uydurulmamalı');
    assert.equal(after.explicitConsentLanguage, 'en');
    assert.equal(after.kvkkNoticeVersion, before.kvkkNoticeVersion);
    assert.ok(after.kvkkNoticeAcknowledgedAt.isEqual(before.kvkkNoticeAcknowledgedAt));
  });

  test('kullanıcı başkasının onay kaydını değiştiremez (fonksiyon yalnızca çağıranı günceller; istemci yazımı kapalı)', async () => {
    const a = await createTestUser({ register: false });
    await register(a, { explicitConsent: true, kvkkNoticeLanguage: 'tr', explicitConsentLanguage: 'tr' });
    const b = await createTestUser();
    const aBefore = (await userDoc(a.uid)).consents;
    await b.call('updateConsent', { explicitConsent: false, explicitConsentLanguage: 'en', uid: a.uid });
    assert.deepEqual((await userDoc(a.uid)).consents, aBefore, 'B çağrısı A kaydını değiştirmemeli');
    assert.equal((await userDoc(b.uid)).consents.explicitConsentLanguage, 'en');

    const [host, port] = process.env.FIRESTORE_EMULATOR_HOST!.split(':');
    const dbB = getFirestore(b.app);
    connectFirestoreEmulator(dbB, host, Number(port));
    try {
      await assert.rejects(updateDoc(doc(dbB, `users/${a.uid}`), { 'consents.explicitConsent': false }));
      await assert.rejects(updateDoc(doc(dbB, `users/${b.uid}`), { 'consents.kvkkNoticeLanguage': 'en' }));
      await assert.rejects(getDoc(doc(dbB, `users/${a.uid}`)));
    } finally {
      await terminate(dbB); // açık kalan istemci bağlantısı test sürecinin bitmesini engellemesin
    }
    assert.deepEqual((await userDoc(a.uid)).consents, aBefore);
  });
});
