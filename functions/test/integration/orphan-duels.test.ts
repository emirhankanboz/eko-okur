/**
 * T5 (2026-11-28): yetim düello kayıtlarının kimlikten arındırılması bakım betiği — YALNIZCA izole emulator.
 * Plan salt okunurdur; uygulama hesap silmedeki `scrubUserDuels` ile aynıdır; tekrar çalıştırma güvenlidir.
 */
import { describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { adminDb, createTestUser } from './helpers';
import { existingUids, planOrphanDuels } from '../../scripts/anonymize-orphan-duels';
import { scrubUserDuels } from '../../src/lib/accountDeletion';
import { reconcileStoredDuel } from '../../src/callable/duels';
import { pairKey } from '../../src/lib/rules';

const snapshot = async () => {
  const out: Record<string, unknown> = {};
  for (const c of ['duelSessions', 'duelLocks']) for (const d of (await adminDb.collection(c).get()).docs) out[d.ref.path] = d.data();
  for (const d of (await adminDb.collectionGroup('duels').get()).docs) out[d.ref.path] = d.data();
  return JSON.stringify(out);
};

describe('Yetim düello kimlik arındırma betiği', () => {
  test('dry-run yazmaz; uygulama kimliği kaldırır, skor/sonuç/istatistik korunur; ikinci çalıştırma 0', async () => {
    const r = await createTestUser();
    const ghost = 'ghostUid' + Date.now().toString(36) + 'xxxxxxxxxx';
    const duelId = 'orphanDuel' + Date.now().toString(36);
    const pk = pairKey(ghost, r.uid);
    await adminDb.doc(`duelSessions/${duelId}`).set({
      pairKey: pk, uidA: ghost, uidB: r.uid, category: 'general', status: 'completed', createdAtMs: 1, expiresAtMs: 2,
      questions: [], cancelledBy: null, resolvedAtMs: 3,
      result: { winnerUid: r.uid, scores: { [ghost]: 1, [r.uid]: 5 }, times: { [ghost]: 1000, [r.uid]: 900 } },
      legs: {
        [ghost]: { status: 'done', startedAtMs: 1, answeredCount: 2, answers: [1, 2], score: 1, timeMs: 1000, finishReason: 'completed' },
        [r.uid]: { status: 'done', startedAtMs: 1, answeredCount: 1, answers: [0], score: 5, timeMs: 900, finishReason: 'completed' },
      },
    });
    await adminDb.doc(`users/${r.uid}/duels/${duelId}`).set({
      opponentUid: ghost, opponentUsername: 'hayalet', opponentDisplayName: 'Hayalet Kullanıcı', opponentAvatarId: 'avatar_07',
      myScore: 5, oppScore: 1, outcome: 'win', overallStatus: 'completed', updatedAtMs: 3,
    });
    await adminDb.doc(`duelLocks/${pk}`).set({ activeDuelId: null, updatedAtMs: 3 });
    await adminDb.doc(`users/${r.uid}`).update({ 'duelStats.wins': 7 });

    const existing = await existingUids(adminDb);
    assert.ok(existing.has(r.uid));
    assert.ok(!existing.has(ghost));
    const before = await snapshot();
    const plans = (await planOrphanDuels(adminDb, existing)).filter((p) => p.orphanUid === ghost);
    assert.equal(plans.length, 1);
    assert.equal(plans[0].sessions.length, 1);
    assert.equal(plans[0].cards.length, 1);
    assert.deepEqual(plans[0].cards[0].removeFields, {
      opponentUid: ghost, opponentUsername: 'hayalet', opponentDisplayName: 'Hayalet Kullanıcı', opponentAvatarId: 'avatar_07',
    });
    assert.deepEqual(plans[0].locks, [`duelLocks/${pk}`]);
    assert.equal(await snapshot(), before, 'plan (dry-run) hiçbir şey yazmaz');
    // Var olan kullanıcılar yetim sayılmaz
    assert.ok(!(await planOrphanDuels(adminDb, existing)).some((p) => p.orphanUid === r.uid));

    const res = await scrubUserDuels(ghost, reconcileStoredDuel);
    assert.equal(res.scrubbed, 1);
    assert.equal(res.cardsUpdated, 1);
    const s = (await adminDb.doc(`duelSessions/${duelId}`).get()).data()!;
    assert.ok(!JSON.stringify(s).includes(ghost), 'oturumda silinen uid kalmaz');
    assert.ok(String(s.uidA).startsWith('deleted_'), 'takma kimlik');
    assert.equal(s.uidB, r.uid);
    assert.equal(s.result.winnerUid, r.uid);
    assert.equal(s.result.scores[r.uid], 5);
    assert.deepEqual(Object.values(s.result.scores).sort(), [1, 5], 'skorlar korunur');
    assert.equal(s.status, 'completed');
    const card = (await adminDb.doc(`users/${r.uid}/duels/${duelId}`).get()).data()!;
    assert.deepEqual(
      [card.opponentUid, card.opponentUsername, card.opponentDisplayName, card.opponentAvatarId, card.opponentDeleted],
      [null, null, null, null, true],
    );
    assert.deepEqual([card.myScore, card.oppScore, card.outcome, card.overallStatus], [5, 1, 'win', 'completed']);
    assert.equal((await adminDb.doc(`duelLocks/${pk}`).get()).exists, false);
    assert.equal((await adminDb.doc(`users/${r.uid}`).get()).data()!.duelStats.wins, 7, 'rakibin istatistiği değişmez');

    const after = await snapshot();
    assert.ok(!(await planOrphanDuels(adminDb, await existingUids(adminDb))).some((p) => p.orphanUid === ghost), 'ikinci plan boş');
    await scrubUserDuels(ghost, reconcileStoredDuel);
    assert.equal(await snapshot(), after, 'tekrar çalıştırma değişiklik yapmaz');
  });
});
