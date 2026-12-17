import { FieldValue } from 'firebase-admin/firestore';
import { col, db, userSub } from '../lib/firebase';
import { obj, oneOf, requireAuth, str } from '../lib/http';
import { userCallable } from '../lib/access';
import { appError } from '../lib/errors';
import { blockedByRef, blockRef } from '../lib/blocks';
import { pairKey } from '../lib/rules';
import type { DuelState } from '../lib/rules';
import { dayKey } from '../lib/time';

/** Basit kullanıcı engelleme ve şikâyet (2026-11-28; mağaza gereklilikleri). */

export const REPORT_REASONS = ['inappropriateName', 'harassment', 'cheating', 'other'] as const;
export const REPORTS_PER_DAY = 10;
export const REPORT_NOTE_MAX = 300;

const targetUidOf = (v: unknown) => str(v, 'Kullanıcı', 1, 128);

/**
 * Kullanıcıyı engeller. Aynı işlemde: iki yöndeki bekleyen arkadaşlık istekleri silinir, arkadaşlık (varsa) iki
 * taraftan kaldırılır. Ardından iki tarafın da henüz BAŞLAMADIĞI açık düello daveti iptal edilir (istatistik üretmez).
 * Başlamış bir düello DEĞİŞTİRİLMEZ: normal yoldan sonuçlanır/süresi dolar (engelleme ile sonuç bozulamaz; düello
 * XP vermez). Tamamlanmış düello geçmişi korunur. İdempotent.
 */
export const blockUser = userCallable(async (req) => {
  const uid = requireAuth(req);
  const target = targetUidOf(obj(req.data).uid);
  if (target === uid) throw appError('invalid-argument', 'blockSelf');

  await db.runTransaction(async (tx) => {
    const [targetProfile, existing] = await tx.getAll(col.publicProfiles().doc(target), blockRef(uid, target));
    if (!targetProfile.exists && !existing.exists) throw appError('not-found', 'profileNotFound');
    const ts = FieldValue.serverTimestamp();
    if (!existing.exists) {
      tx.set(blockRef(uid, target), { createdAt: ts });
      tx.set(blockedByRef(target, uid), { createdAt: ts });
    }
    tx.delete(col.friendRequests().doc(`${uid}_${target}`));
    tx.delete(col.friendRequests().doc(`${target}_${uid}`));
    tx.delete(userSub(uid, 'friends').doc(target));
    tx.delete(userSub(target, 'friends').doc(uid));
  });
  const cancelledDuel = await cancelUnstartedDuel(uid, target);
  return { blocked: true, cancelledDuel };
});

/** Engeli kaldırır (arkadaşlık geri gelmez). İdempotent. */
export const unblockUser = userCallable(async (req) => {
  const uid = requireAuth(req);
  const target = targetUidOf(obj(req.data).uid);
  const batch = db.batch();
  batch.delete(blockRef(uid, target));
  batch.delete(blockedByRef(target, uid));
  await batch.commit();
  return { blocked: false };
});

/** Kendi engel listesi (en fazla 200). Ad/avatar herkese açık profilden okunur; profili olmayan = silinmiş hesap. */
export const listBlockedUsers = userCallable(async (req) => {
  const uid = requireAuth(req);
  const blocks = await userSub(uid, 'blocks').orderBy('createdAt', 'desc').limit(200).get();
  if (blocks.empty) return { users: [] };
  const profiles = await db.getAll(...blocks.docs.map((b) => col.publicProfiles().doc(b.id)));
  return {
    users: blocks.docs.map((b, i) => {
      const p = profiles[i].exists ? profiles[i].data()! : null;
      return {
        uid: b.id,
        username: (p?.username as string | undefined) ?? null,
        displayName: (p?.displayName as string | undefined) ?? null,
        avatarId: (p?.avatarId as string | undefined) ?? null,
        deleted: p === null,
      };
    }),
  };
});

/**
 * Kullanıcıyı şikâyet eder. Kendini şikâyet edemez; aynı kişi için açık bir şikâyeti varken yenisi OLUŞMAZ (aynı
 * belge, idempotent); günde en fazla [REPORTS_PER_DAY] yeni şikâyet. Şikâyet eden kimliği şikâyet edilene HİÇBİR
 * yerde gösterilmez (kayıtlar istemcilere kapalı; yalnızca yönetici paneli sunucu fonksiyonuyla okur).
 */
export const reportUser = userCallable(async (req) => {
  const uid = requireAuth(req);
  const d = obj(req.data);
  const target = targetUidOf(d.uid);
  const reason = oneOf(d.reason, 'Durum', REPORT_REASONS);
  const note = d.note === undefined || d.note === null || d.note === '' ? null : str(d.note, 'Not', 1, REPORT_NOTE_MAX);
  if (target === uid) throw appError('invalid-argument', 'reportSelf');

  const reportRef = col.userReports().doc(`${uid}_${target}`);
  const limitRef = col.reportLimits().doc(`${uid}_${dayKey(new Date())}`);
  return db.runTransaction(async (tx) => {
    const [existing, limit, targetProfile, me] = await tx.getAll(
      reportRef,
      limitRef,
      col.publicProfiles().doc(target),
      col.publicProfiles().doc(uid),
    );
    if (existing.exists && existing.data()!.status === 'open') return { status: 'alreadyReported' as const };
    if (!targetProfile.exists || !me.exists) throw appError('not-found', 'profileNotFound');
    const count = limit.exists ? (limit.data()!.count as number) : 0;
    if (count >= REPORTS_PER_DAY) throw appError('resource-exhausted', 'reportLimit');
    const t = targetProfile.data()!;
    tx.set(reportRef, {
      reporterUid: uid,
      reporterUsername: me.data()!.username,
      targetUid: target,
      // Şikâyet anındaki ad (uygunsuz ad şikâyetinde sonradan değişse de incelenebilsin)
      targetUsername: t.username,
      targetDisplayName: t.displayName,
      reason,
      note,
      status: 'open',
      createdAt: FieldValue.serverTimestamp(),
      resolution: null,
      resolvedBy: null,
      resolvedAt: null,
      resolutionNote: null,
    });
    tx.set(limitRef, { count: count + 1, uid, expireAt: new Date(Date.now() + 2 * 86_400_000) });
    return { status: 'reported' as const };
  });
});

/**
 * İki tarafın da henüz başlamadığı açık düello davetini iptal eder (`cancelDuel` ile aynı koşul ve alanlar;
 * `closedReason: 'blocked'`). Aksi hâlde hiçbir şey yapmaz.
 */
async function cancelUnstartedDuel(a: string, b: string): Promise<boolean> {
  const key = pairKey(a, b);
  const lock = await col.duelLocks().doc(key).get();
  const duelId = lock.exists ? (lock.data()!.activeDuelId as string | null) : null;
  if (!duelId) return false;
  const duelRef = col.duelSessions().doc(duelId);
  return db.runTransaction(async (tx) => {
    const snap = await tx.get(duelRef);
    if (!snap.exists) return false;
    const d = snap.data() as DuelState;
    if (d.status !== 'open' || d.expiresAtMs <= Date.now()) return false;
    if (d.legs[d.uidA]?.status !== 'not_started' || d.legs[d.uidB]?.status !== 'not_started') return false;
    const now = Date.now();
    tx.set(duelRef, { ...d, status: 'cancelled', cancelledBy: a, resolvedAtMs: now, closedReason: 'blocked' });
    tx.update(col.duelLocks().doc(d.pairKey), { activeDuelId: null, updatedAtMs: now });
    tx.update(userSub(d.uidA, 'duels').doc(duelId), { overallStatus: 'cancelled', updatedAtMs: now });
    tx.update(userSub(d.uidB, 'duels').doc(duelId), { overallStatus: 'cancelled', updatedAtMs: now });
    return true;
  });
}
