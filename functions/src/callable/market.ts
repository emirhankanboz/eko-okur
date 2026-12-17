import { FieldValue, Timestamp } from 'firebase-admin/firestore';
import { MARKET } from '../config';
import { col, db } from '../lib/firebase';
import { obj, requestId, requireAuth, str } from '../lib/http';
import { userCallable } from '../lib/access';
import { claimNotification, notificationRef } from '../lib/notifications';
import { readRequest, saveRequest, UserTx } from '../lib/userTx';
import { appError } from '../lib/errors';

/**
 * Ödül talebi. XP düşme, stok azaltma ve talep oluşturma TEK transaction içinde yapılır.
 * Suistimal kontrolleri: doğrulanmış e-posta, en az 3 günlük hesap,
 * kullanıcı başına en fazla 2 bekleyen talep, aynı ödülden en fazla 1 bekleyen talep.
 */
export const redeemReward = userCallable(async (req) => {
  const uid = requireAuth(req);
  const d = obj(req.data);
  const rid = requestId(d.requestId);
  const rewardId = str(d.rewardId, 'Ödül', 1, 64);

  if (MARKET.requireEmailVerified && req.auth!.token.email_verified !== true)
    throw appError('failed-precondition', 'emailNotVerified', undefined, { emailNotVerified: true });

  return db.runTransaction(async (tx) => {
    const prev = await readRequest(tx, uid, rid, 'redeem');
    if (prev) return prev.result;

    const ctx = await new UserTx(tx, uid).load();
    const rewardRef = col.rewards().doc(rewardId);
    const rewardSnap = await tx.get(rewardRef);
    const pending = await tx.get(col.rewardClaims().where('uid', '==', uid).where('status', '==', 'pending'));

    if (!rewardSnap.exists || rewardSnap.data()!.active !== true)
      throw appError('not-found', 'rewardUnavailable');
    const reward = rewardSnap.data()!;
    const price = Number(reward.priceXp);
    if (!Number.isInteger(price) || price <= 0) throw appError('failed-precondition', 'rewardInvalidPrice');
    if (typeof reward.stock === 'number' && reward.stock <= 0)
      throw appError('resource-exhausted', 'rewardOutOfStock');

    const createdAt = ctx.user.createdAt as Timestamp | undefined;
    const ageDays = createdAt ? (Date.now() - createdAt.toMillis()) / 86_400_000 : 0;
    if (ageDays < MARKET.minAccountAgeDays)
      throw appError('failed-precondition', 'accountTooNew', { days: MARKET.minAccountAgeDays });
    if (pending.size >= MARKET.maxPendingClaimsPerUser)
      throw appError('resource-exhausted', 'claimsPending');
    if (pending.docs.filter((c) => c.data().rewardId === rewardId).length >= MARKET.maxPendingPerReward)
      throw appError('already-exists', 'claimAlreadyPending');

    const claimRef = col.rewardClaims().doc();
    ctx.spend(price, `reward:${rewardId}`, claimRef.id);

    if (typeof reward.stock === 'number') tx.update(rewardRef, { stock: FieldValue.increment(-1) });
    tx.set(claimRef, {
      uid,
      username: ctx.user.username,
      rewardId,
      rewardName: reward.name,
      rewardIcon: typeof reward.icon === 'string' ? reward.icon : null,
      priceXp: price,
      status: 'pending',
      refunded: false,
      adminNote: null,
      proofPath: null,
      createdAt: FieldValue.serverTimestamp(),
      updatedAt: FieldValue.serverTimestamp(),
    });
    // Yönetici bildirimi AYNI transaction'da ve talep kimliğiyle yazılır:
    // talep varsa bildirimi de vardır; aynı talep için ikinci bildirim oluşamaz (D-22).
    tx.set(
      notificationRef(claimRef.id),
      claimNotification(claimRef.id, { uid, username: ctx.user.username, rewardId, rewardName: reward.name, priceXp: price }),
    );
    ctx.commit();
    const result = { claimId: claimRef.id, priceXp: price, spendableXp: ctx.user.spendableXp };
    saveRequest(tx, uid, rid, 'redeem', result);
    return result;
  });
});
