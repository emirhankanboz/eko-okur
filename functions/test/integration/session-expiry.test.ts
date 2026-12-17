/**
 * Yarım kalmış oturumların kapatılması (2026-11-30) — YALNIZCA izole emulator (helpers.ts fail-closed). Dry-run veri değiştirmez;
 * apply yalnızca süresi gerçekten dolmuş aktif oturumu kapatır; kapalı oturumdan XP kazanılamaz; yarış ve tekrar güvenli.
 */
import { describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { Timestamp } from 'firebase-admin/firestore';
import { adminDb, createTestUser, expectCallError, TestUser, userDoc } from './helpers';
import { EXPIRY_GRACE_MS, sweepExpiredSessions } from '../../src/lib/sessionExpiry';

const CATEGORY = 'general';

async function seedQuestions(n = 12) {
  const batch = adminDb.batch();
  for (let i = 0; i < n; i++) {
    batch.set(adminDb.collection('quizQuestions').doc(), {
      text: `Oturum testi soru ${i}?`,
      options: ['a', 'b', 'c', 'd'],
      correctIndex: 0,
      category: CATEGORY,
      published: true,
    });
  }
  await batch.commit();
}

async function startQuiz(u: TestUser) {
  const r = await u.call<any>('startQuiz', { category: CATEGORY });
  return r.sessionId as string;
}
async function startGame(u: TestUser) {
  const r = await u.call<any>('startGame', {});
  return r.sessionId as string;
}
const quiz = (id: string) => adminDb.doc(`quizSessions/${id}`);
const game = (id: string) => adminDb.doc(`gameSessions/${id}`);
/** Oturumu süresi geçmiş gibi geriye çeker (yalnızca izole emulator verisi). */
async function age(ref: FirebaseFirestore.DocumentReference, ms: number) {
  const s = (await ref.get()).data()!;
  const patch: Record<string, unknown> = { expiresAt: Timestamp.fromMillis(s.expiresAt.toMillis() - ms) };
  if (typeof s.startedAtMs === 'number') patch.startedAtMs = s.startedAtMs - ms;
  await ref.update(patch);
}
const ledgerCount = async (uid: string) => (await adminDb.collection(`users/${uid}/ledger`).get()).size;
const snapshotAll = async () => {
  const out: Record<string, unknown> = {};
  for (const c of ['quizSessions', 'gameSessions']) for (const d of (await adminDb.collection(c).get()).docs) out[`${c}/${d.id}`] = d.data();
  return JSON.stringify(out);
};

describe('Yarım oturum kapatma', { concurrency: false }, () => {
  test('dry-run HİÇBİR şey değiştirmez; süresi dolmuşu ve hâlâ geçerliyi ayrı raporlar', async () => {
    await seedQuestions();
    const u = await createTestUser();
    const valid = await startQuiz(u);
    const old = await startQuiz(u);
    await age(quiz(old), 60 * 60 * 1000);
    const before = await snapshotAll();
    const r = await sweepExpiredSessions(adminDb);
    assert.equal(r.apply, false);
    assert.ok(r.kinds.quiz.expired.includes(old));
    assert.ok(r.kinds.quiz.stillValid.includes(valid));
    assert.equal(r.kinds.quiz.closed, 0);
    assert.equal(await snapshotAll(), before, 'dry-run veri değiştirmemeli');
  });

  test('apply: yalnızca süresi + pay geçmiş aktif oturum kapanır; geçerli/yeni dolmuş oturuma dokunulmaz; idempotent', async () => {
    const u = await createTestUser();
    const valid = await startQuiz(u);
    const justExpired = await startQuiz(u);
    const expired = await startQuiz(u);
    const g = await startGame(u);
    const qs = (await quiz(justExpired).get()).data()!;
    // Süresi az önce doldu ama pay (5 dk) geçmedi → dokunulmaz.
    await age(quiz(justExpired), qs.expiresAt.toMillis() - Date.now() + EXPIRY_GRACE_MS / 2);
    await age(quiz(expired), 60 * 60 * 1000);
    await age(game(g), 60 * 60 * 1000);
    const r = await sweepExpiredSessions(adminDb, { apply: true });
    assert.ok(r.kinds.quiz.closed >= 1 && r.kinds.game.closed >= 1);
    const e = (await quiz(expired).get()).data()!;
    assert.equal(e.status, 'expired');
    assert.equal(e.expiredBy, 'sweep');
    assert.ok(e.expiredAt);
    const gg = (await game(g).get()).data()!;
    assert.equal(gg.status, 'rejected');
    assert.deepEqual(gg.result, { rejected: true, reason: 'expired', points: 0, xpAwarded: 0 });
    assert.equal((await quiz(valid).get()).data()!.status, 'active');
    assert.equal((await quiz(justExpired).get()).data()!.status, 'active');
    const again = await sweepExpiredSessions(adminDb, { apply: true });
    assert.ok(!again.kinds.quiz.expired.includes(expired), 'kapalı oturum tekrar işlenmez');
    assert.equal((await quiz(expired).get()).data()!.expiredAt.isEqual(e.expiredAt), true);
  });

  test('kapatılan oturumdan XP/sayaç/görev kazanılamaz; geçerli oturum normal tamamlanır', async () => {
    const u = await createTestUser();
    const q = await startQuiz(u);
    const g = await startGame(u);
    await age(quiz(q), 60 * 60 * 1000);
    await age(game(g), 60 * 60 * 1000);
    await sweepExpiredSessions(adminDb, { apply: true });
    const before = await userDoc(u.uid);
    const n = await ledgerCount(u.uid);
    await expectCallError(u.call('submitQuiz', { sessionId: q, answers: Array(10).fill(0) }), 'failed-precondition');
    const gr = await u.call<any>('submitGame', { sessionId: g, drops: [] });
    assert.equal(gr.reason, 'expired');
    assert.equal(gr.xpAwarded, 0);
    const after = await userDoc(u.uid);
    assert.equal(after.totalXp, before.totalXp);
    assert.deepEqual(after.counters, before.counters);
    assert.equal(await ledgerCount(u.uid), n);
    // Geçerli oturum etkilenmez.
    const ok = await startQuiz(u);
    await sweepExpiredSessions(adminDb, { apply: true });
    const res = await u.call<any>('submitQuiz', { sessionId: ok, answers: Array(10).fill(0) });
    assert.ok(res.correctCount >= 0 && !res.expired);
  });

  test('eşzamanlı gönderim + kapatma: tek terminal durum, XP yok, ledger değişmez', async () => {
    const u = await createTestUser();
    const ids = [await startQuiz(u), await startQuiz(u)];
    for (const id of ids) await age(quiz(id), 60 * 60 * 1000);
    const n = await ledgerCount(u.uid);
    const xp = (await userDoc(u.uid)).totalXp;
    const results = await Promise.allSettled([
      ...ids.map((id) => u.call('submitQuiz', { sessionId: id, answers: Array(10).fill(0) })),
      sweepExpiredSessions(adminDb, { apply: true }),
      sweepExpiredSessions(adminDb, { apply: true }),
    ]);
    for (const r of results.slice(0, 2)) {
      if (r.status === 'fulfilled') assert.deepEqual(r.value, { expired: true });
    }
    for (const id of ids) assert.equal((await quiz(id).get()).data()!.status, 'expired');
    assert.equal(await ledgerCount(u.uid), n);
    assert.equal((await userDoc(u.uid)).totalXp, xp);
  });
});
