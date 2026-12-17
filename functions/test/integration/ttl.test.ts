/**
 * D3 (2026-11-30) — TTL altyapısı, YALNIZCA izole emulator. Gerçek TTL politikası yok; silme Admin SDK ile BENZETİLİR.
 * - Varsayılan: yeni quiz/oyun oturumlarında `deleteAt` alanı YOK.
 * - Tamamlanmış oturum (TTL ile) silinse bile: tekrar gönderim XP vermez, XP/ledger/dönem kayıtları değişmez.
 * - Süresi dolmuş ama henüz silinmemiş oturum (TTL gecikmesi) kodda zaten geçersizdir.
 */
import { describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { adminDb, createTestUser, expectCallError, userDoc } from './helpers';

async function seedQuiz(tag: string) {
  const batch = adminDb.batch();
  for (let i = 0; i < 12; i++) {
    batch.set(adminDb.collection('quizQuestions').doc(`ttl_${tag}_${i}`), {
      text: `TTL sorusu ${tag} ${i}?`, options: ['a', 'b', 'c', 'd'], correctIndex: 0, category: 'literature', published: true,
      text_en: `TTL question ${tag} ${i}?`, options_en: ['A', 'B', 'C', 'D'],
    });
  }
  await batch.commit();
}
const ledgerCount = async (uid: string) => (await adminDb.collection(`users/${uid}/ledger`).count().get()).data().count;

describe('D3 — TTL altyapısı (varsayılan kapalı)', () => {
  test('yeni quiz ve oyun oturumlarında deleteAt yazılmaz (expiresAt aynen)', async () => {
    await seedQuiz(`a${Date.now().toString(36)}`);
    const u = await createTestUser();
    const q = await u.call<any>('startQuiz', { category: 'literature' });
    const g = await u.call<any>('startGame');
    const qs = (await adminDb.doc(`quizSessions/${q.sessionId}`).get()).data()!;
    const gs = (await adminDb.doc(`gameSessions/${g.sessionId}`).get()).data()!;
    assert.equal('deleteAt' in qs, false);
    assert.equal('deleteAt' in gs, false);
    assert.ok(qs.expiresAt && gs.expiresAt);
  });

  test('tamamlanmış quiz oturumu TTL ile silinirse: tekrar gönderim reddedilir, XP/ledger değişmez', async () => {
    await seedQuiz(`b${Date.now().toString(36)}`);
    const u = await createTestUser();
    const q = await u.call<any>('startQuiz', { category: 'literature' });
    const r1 = await u.call<any>('submitQuiz', { sessionId: q.sessionId, answers: q.questions.map(() => 0) });
    assert.ok(r1.xpAwarded > 0);
    const again = await u.call<any>('submitQuiz', { sessionId: q.sessionId, answers: q.questions.map(() => 0) });
    assert.equal(again.xpAwarded, r1.xpAwarded, 'silinmeden önce tekrar gönderim aynı sonucu döner');
    const before = { xp: (await userDoc(u.uid)).totalXp, ledger: await ledgerCount(u.uid) };
    await adminDb.doc(`quizSessions/${q.sessionId}`).delete(); // TTL silmesinin benzetimi
    await expectCallError(u.call('submitQuiz', { sessionId: q.sessionId, answers: q.questions.map(() => 0) }), 'not-found');
    assert.deepEqual({ xp: (await userDoc(u.uid)).totalXp, ledger: await ledgerCount(u.uid) }, before);
  });

  test('oyun oturumu TTL ile silinirse gönderim reddedilir; süresi dolmuş ama silinmemiş oturum da geçersiz', async () => {
    const u = await createTestUser();
    const g = await u.call<any>('startGame');
    await adminDb.doc(`gameSessions/${g.sessionId}`).delete();
    await expectCallError(u.call('submitGame', { sessionId: g.sessionId, drops: [] }), 'not-found');
    const g2 = await u.call<any>('startGame').catch(async () => {
      await new Promise((r) => setTimeout(r, 50));
      return u.call<any>('startGame');
    });
    // TTL gecikmesi: belge duruyor ama geçerlilik süresi dolmuş → XP verilmez.
    await adminDb.doc(`gameSessions/${g2.sessionId}`).update({ expiresAt: new Date(Date.now() - 1000), startedAtMs: Date.now() - 20 * 60_000 });
    const xp = (await userDoc(u.uid)).totalXp;
    await u.call('submitGame', { sessionId: g2.sessionId, drops: [] }).catch(() => undefined);
    assert.equal((await userDoc(u.uid)).totalXp, xp);
  });
});
