import { randomInt } from 'crypto';
import { FieldValue, Timestamp } from 'firebase-admin/firestore';
import { GAME, WASTE_ITEMS } from '../config';
import { col, db, userRef } from '../lib/firebase';
import { obj, requireAuth, str } from '../lib/http';
import { userCallable } from '../lib/access';
import { gameXp, GameDrop, scoreGame } from '../lib/rules';
import { assertActiveProfile, UserTx } from '../lib/userTx';
import { appError } from '../lib/errors';
import { readStartRate } from '../lib/startRate';
import { sessionTtlField } from '../lib/ttl';

/**
 * Atık Avcısı oturumu başlatır. Atık dizisini ve başlangıç zamanını SUNUCU belirler.
 */
export const startGame = userCallable(async (req) => {
  const uid = requireAuth(req);
  const sequence = Array.from({ length: GAME.sequenceLength }, () => randomInt(WASTE_ITEMS.length));
  const ref = col.gameSessions().doc();
  // Oturum, kullanıcı profilini okuyan bir transaction'da yazılır (2026-11-27): profili olmayan veya hesap silme
  // süreci başlamış kullanıcı için sahipsiz oyun oturumu OLUŞAMAZ. Atık dizisi (yukarıda, aynı randomInt),
  // süreler, alanlar ve puanlama DEĞİŞMEDİ; tek fark profil belgesinin okunmasıdır (+1 okuma).
  await db.runTransaction(async (tx) => {
    assertActiveProfile(await tx.get(userRef(uid)));
    const recordStart = await readStartRate(tx, uid, 'game'); // D2: teknik kötüye kullanım koruması
    recordStart();
    tx.set(ref, {
      uid,
      sequence,
      status: 'active',
      startedAt: FieldValue.serverTimestamp(),
      startedAtMs: Date.now(),
      expiresAt: Timestamp.fromMillis(Date.now() + GAME.maxSubmitDelayMs),
      ...sessionTtlField(Date.now()), // D3: TTL alanı — varsayılan KAPALI (lib/ttl.ts)
    });
  });
  return {
    sessionId: ref.id,
    sequence,
    durationMs: GAME.durationMs,
    spawnIntervalMs: GAME.spawnIntervalMs,
    pointsPerCorrect: GAME.pointsPerCorrect,
  };
});

/**
 * Oyun sonucu. İstemcinin skoru kullanılmaz; bırakma olayları sunucuda yeniden puanlanır:
 * süre, sıra, tekrar, insanüstü hız ve atığın doğma zamanı kontrol edilir.
 */
export const submitGame = userCallable(async (req) => {
  const uid = requireAuth(req);
  const d = obj(req.data);
  const sessionId = str(d.sessionId, 'Oturum', 10, 40);
  if (!Array.isArray(d.drops)) throw appError('invalid-argument', 'gameInvalidData');
  const drops: GameDrop[] = (d.drops as unknown[]).map((x) => {
    const o = (x ?? {}) as Record<string, unknown>;
    return { i: o.i as number, bin: o.bin as GameDrop['bin'], t: o.t as number };
  });

  return db.runTransaction(async (tx) => {
    const ref = col.gameSessions().doc(sessionId);
    const snap = await tx.get(ref);
    if (!snap.exists || snap.data()!.uid !== uid) throw appError('not-found', 'gameSessionNotFound');
    const s = snap.data()!;
    if (s.status === 'completed' || s.status === 'rejected') return s.result;

    const elapsed = Date.now() - (s.startedAtMs as number);
    const reject = (reason: string) => {
      const result = { rejected: true, reason, points: 0, xpAwarded: 0 };
      tx.update(ref, { status: 'rejected', result, completedAt: FieldValue.serverTimestamp() });
      return result;
    };
    if (elapsed > GAME.maxSubmitDelayMs) return reject('expired');
    if (elapsed < GAME.durationMs - GAME.clockSkewMs) return reject('too_early');
    const maxT = drops.reduce((m, x) => Math.max(m, Number(x.t) || 0), 0);
    if (maxT > elapsed + GAME.clockSkewMs) return reject('time_mismatch');

    const v = scoreGame(s.sequence as number[], drops);
    if (!v.ok) return reject(v.reason ?? 'invalid');

    const ctx = await new UserTx(tx, uid).load();
    const baseXp = gameXp(v.correct, v.wrong);
    const xpAwarded = ctx.grant('game', baseXp, 'game', sessionId);
    ctx.user.counters.gamePoints += v.points;
    ctx.user.counters.games += 1;
    ctx.refreshBadges();
    ctx.settleQuests();
    ctx.commit();

    const result = {
      rejected: false,
      correct: v.correct,
      wrong: v.wrong,
      points: v.points,
      baseXp,
      xpAwarded,
      capReached: xpAwarded < baseXp,
      ...ctx.summary(),
    };
    tx.update(ref, { status: 'completed', result, completedAt: FieldValue.serverTimestamp() });
    return result;
  });
});
