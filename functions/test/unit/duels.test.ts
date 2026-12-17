import { test } from 'node:test';
import assert from 'node:assert/strict';
import { DUEL } from '../../src/config';
import {
  DuelLeg,
  DuelState,
  duelWinner,
  isDuplicateSameAnswer,
  maybeFinalizeDuel,
  pairKey,
  reconcileDuelState,
} from '../../src/lib/rules';

function leg(partial: Partial<DuelLeg> = {}): DuelLeg {
  return {
    status: 'not_started',
    startedAtMs: null,
    answeredCount: 0,
    answers: Array(DUEL.questionsPerDuel).fill(null),
    score: 0,
    timeMs: null,
    finishReason: null,
    ...partial,
  };
}

function duel(partial: Partial<DuelState> = {}): DuelState {
  const base: DuelState = {
    pairKey: pairKey('alice', 'bob'),
    uidA: 'alice',
    uidB: 'bob',
    category: 'general',
    status: 'open',
    createdAtMs: 0,
    expiresAtMs: DUEL.inviteTtlMs,
    questions: [],
    legs: { alice: leg(), bob: leg() },
    result: null,
    cancelledBy: null,
    resolvedAtMs: null,
  };
  return { ...base, ...partial };
}

test('pairKey: sıraya bağlı değil, deterministik', () => {
  assert.equal(pairKey('a', 'b'), pairKey('b', 'a'));
  assert.equal(pairKey('alice', 'bob'), 'alice_bob');
  assert.notEqual(pairKey('alice', 'bob'), pairKey('alice', 'carol'));
});

test('duelWinner: skor > süre > berabere', () => {
  assert.equal(duelWinner('a', 8, 100_000, 'b', 6, 50_000), 'a'); // yüksek skor kazanır
  assert.equal(duelWinner('a', 6, 100_000, 'b', 6, 50_000), 'b'); // eşit skor, kısa süre kazanır
  assert.equal(duelWinner('a', 6, 50_000, 'b', 6, 50_000), null); // tam eşitlik: berabere
});

test('isDuplicateSameAnswer: aynı indekse aynı değer güvenli, farklı değer değil', () => {
  const l = leg({ answeredCount: 3, answers: [1, 2, 0, null, null, null, null, null, null, null] });
  assert.equal(isDuplicateSameAnswer(l, 1, 2), true);
  assert.equal(isDuplicateSameAnswer(l, 1, 3), false);
  assert.equal(isDuplicateSameAnswer(l, 3, 0), false); // henüz cevaplanmamış indeks
});

test('maybeFinalizeDuel: her iki bölüm bitmeden sonuçlanmaz', () => {
  const d = duel({ legs: { alice: leg({ status: 'done', score: 8, timeMs: 90_000 }), bob: leg({ status: 'in_progress' }) } });
  const r = maybeFinalizeDuel(d, 1000);
  assert.equal(r.status, 'open');
  assert.equal(r.result, null);
});

test('maybeFinalizeDuel: ikisi de bitince sonuç ve kazanan hesaplanır', () => {
  const d = duel({
    legs: {
      alice: leg({ status: 'done', score: 8, timeMs: 90_000 }),
      bob: leg({ status: 'done', score: 6, timeMs: 50_000 }),
    },
  });
  const r = maybeFinalizeDuel(d, 5000);
  assert.equal(r.status, 'completed');
  assert.equal(r.resolvedAtMs, 5000);
  assert.deepEqual(r.result, {
    winnerUid: 'alice',
    scores: { alice: 8, bob: 6 },
    times: { alice: 90_000, bob: 50_000 },
  });
});

test('reconcileDuelState: zaten açık değilse değişmez', () => {
  const d = duel({ status: 'completed' });
  const r = reconcileDuelState(d, 999_999_999, DUEL.totalTimeMs);
  assert.equal(r.changed, false);
  assert.equal(r.state, d);
});

test('reconcileDuelState: 24h dolmadıysa ve kimse zaman aşımına uğramadıysa değişmez', () => {
  const d = duel({ createdAtMs: 0, expiresAtMs: DUEL.inviteTtlMs });
  const r = reconcileDuelState(d, 1000, DUEL.totalTimeMs);
  assert.equal(r.changed, false);
});

test('reconcileDuelState: 24h dolunca — devam eden bölüm olsa bile — bütünüyle voided olur (150sn kuralından önce gelir)', () => {
  // bob henüz 140 sn'de, kişisel 150sn bütçesi dolmamış olsa da 24h sınırı geçti.
  const startedAtMs = DUEL.inviteTtlMs - 140_000;
  const d = duel({
    createdAtMs: 0,
    expiresAtMs: DUEL.inviteTtlMs,
    legs: { alice: leg({ status: 'done', score: 10, timeMs: 80_000 }), bob: leg({ status: 'in_progress', startedAtMs }) },
  });
  const now = DUEL.inviteTtlMs + 1; // 24h sınırı geçti
  const r = reconcileDuelState(d, now, DUEL.totalTimeMs);
  assert.equal(r.changed, true);
  assert.equal(r.state.status, 'voided');
  assert.equal(r.state.result, null);
  // bob'un bölümü ayrıca 'done' işaretlenmedi — düello bütünüyle geçersiz sayıldı.
  assert.equal(r.state.legs.bob.status, 'in_progress');
});

test('reconcileDuelState: 24h dolmadan kişisel 150sn aşılırsa sadece o bölüm zaman aşımına uğrar', () => {
  const startedAtMs = 0;
  const d = duel({
    createdAtMs: 0,
    expiresAtMs: DUEL.inviteTtlMs,
    legs: { alice: leg({ status: 'in_progress', startedAtMs }), bob: leg({ status: 'not_started' }) },
  });
  const now = DUEL.totalTimeMs + 1;
  const r = reconcileDuelState(d, now, DUEL.totalTimeMs);
  assert.equal(r.changed, true);
  assert.equal(r.state.status, 'open'); // bob henüz bitirmedi
  assert.equal(r.state.legs.alice.status, 'done');
  assert.equal(r.state.legs.alice.finishReason, 'timeout');
  assert.equal(r.state.legs.alice.timeMs, DUEL.totalTimeMs);
});

test('reconcileDuelState: geç başlayan oyuncunun bütçesi 24h ile aynı anda tükenir — sonuç hep voided, asla leg-timeout değil', () => {
  // bob, süresi dolmasına 50 sn kala başladı: etkin bütçesi 150sn değil 50sn'dir (budget =
  // min(150000, expiresAt - startedAt)). Bu bütçe aşıldığında aynı anda 24h de dolmuş olur,
  // bu yüzden 24h kuralı (daha yüksek öncelik) her zaman önce devreye girer.
  const startedAtMs = DUEL.inviteTtlMs - 50_000;
  const d = duel({
    createdAtMs: 0,
    expiresAtMs: DUEL.inviteTtlMs,
    legs: { alice: leg({ status: 'done', score: 5, timeMs: 60_000 }), bob: leg({ status: 'in_progress', startedAtMs }) },
  });
  const now = DUEL.inviteTtlMs + 1; // bob'un 50sn bütçesi de dolmuş olurdu, ama 24h sınırı önce geçti
  const r = reconcileDuelState(d, now, DUEL.totalTimeMs);
  assert.equal(r.changed, true);
  assert.equal(r.state.status, 'voided');
  assert.equal(r.state.result, null);
});

test('reconcileDuelState: iki bölüm de zaman aşımına uğrarsa düello tamamlanır', () => {
  const d = duel({
    createdAtMs: 0,
    expiresAtMs: DUEL.inviteTtlMs,
    legs: {
      alice: leg({ status: 'in_progress', startedAtMs: 0 }),
      bob: leg({ status: 'in_progress', startedAtMs: 0 }),
    },
  });
  const now = DUEL.totalTimeMs + 1;
  const r = reconcileDuelState(d, now, DUEL.totalTimeMs);
  assert.equal(r.state.status, 'completed');
  assert.equal(r.state.result?.winnerUid, null); // ikisi de 0 skor, eşit süre -> berabere
});
