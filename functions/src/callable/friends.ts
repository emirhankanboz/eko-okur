import { FieldValue } from 'firebase-admin/firestore';
import { col, db, userSub } from '../lib/firebase';
import { bool, obj, requireAuth, str } from '../lib/http';
import { userCallable } from '../lib/access';
import { appError } from '../lib/errors';
import { isBlockedEitherWay } from '../lib/blocks';

const MAX_OUTGOING_PENDING = 50;
const MAX_FRIENDS = 500;

/**
 * Kullanıcı adıyla arkadaşlık isteği gönderir.
 * - Kendine istek ve aynı kişiye yinelenen istek engellenir.
 * - Karşı taraf zaten istek göndermişse istek otomatik kabul edilir.
 */
export const sendFriendRequest = userCallable(async (req) => {
  const uid = requireAuth(req);
  const username = str(obj(req.data).username, 'Kullanıcı adı', 3, 20).toLowerCase();

  return db.runTransaction(async (tx) => {
    const nameSnap = await tx.get(col.usernames().doc(username));
    if (!nameSnap.exists) throw appError('not-found', 'friendUserNotFound');
    const to = nameSnap.data()!.uid as string;
    if (to === uid) throw appError('invalid-argument', 'friendSelf');
    // Engelleme (2026-11-28): iki yönde de yeni istek oluşamaz (engellenen tarafa nedeni açıklanmaz).
    if (await isBlockedEitherWay(tx, uid, to)) throw appError('failed-precondition', 'socialBlocked');

    const fwdRef = col.friendRequests().doc(`${uid}_${to}`);
    const revRef = col.friendRequests().doc(`${to}_${uid}`);
    const [fwd, rev, already, me, them] = await tx.getAll(
      fwdRef,
      revRef,
      userSub(uid, 'friends').doc(to),
      col.publicProfiles().doc(uid),
      col.publicProfiles().doc(to),
    );
    const pending = await tx.get(
      col.friendRequests().where('from', '==', uid).where('status', '==', 'pending').limit(MAX_OUTGOING_PENDING),
    );
    if (already.exists) throw appError('already-exists', 'friendAlready');
    if (fwd.exists && fwd.data()!.status === 'pending')
      throw appError('already-exists', 'friendRequestAlreadySent');
    if (!me.exists || !them.exists) throw appError('failed-precondition', 'profileNotFound');
    const ts = FieldValue.serverTimestamp();
    const meP = me.data()!;
    const themP = them.data()!;

    if (rev.exists && rev.data()!.status === 'pending') {
      tx.delete(revRef);
      tx.set(userSub(uid, 'friends').doc(to), {
        username: themP.username,
        displayName: themP.displayName,
        avatarId: themP.avatarId ?? null,
        since: ts,
      });
      tx.set(userSub(to, 'friends').doc(uid), {
        username: meP.username,
        displayName: meP.displayName,
        avatarId: meP.avatarId ?? null,
        since: ts,
      });
      return { status: 'accepted' };
    }
    if (pending.size >= MAX_OUTGOING_PENDING)
      throw appError('resource-exhausted', 'friendTooManyPending');

    tx.set(fwdRef, {
      from: uid,
      to,
      fromUsername: meP.username,
      fromDisplayName: meP.displayName,
      fromAvatarId: meP.avatarId ?? null,
      toUsername: themP.username,
      toDisplayName: themP.displayName,
      toAvatarId: themP.avatarId ?? null,
      status: 'pending',
      createdAt: ts,
    });
    return { status: 'pending' };
  });
});

/** İsteği kabul/ret. Yalnızca isteğin alıcısı yanıtlayabilir. */
export const respondFriendRequest = userCallable(async (req) => {
  const uid = requireAuth(req);
  const d = obj(req.data);
  const requestId = str(d.requestId, 'İstek', 3, 200);
  const accept = bool(d.accept, 'Yanıt');

  return db.runTransaction(async (tx) => {
    const ref = col.friendRequests().doc(requestId);
    const snap = await tx.get(ref);
    if (!snap.exists) throw appError('not-found', 'friendRequestNotFound');
    const r = snap.data()!;
    if (r.to !== uid) throw appError('permission-denied', 'friendCannotRespond');
    if (r.status !== 'pending') throw appError('failed-precondition', 'friendRequestAnswered');
    // Taraflardan biri hesabını silmekteyse (herkese açık profil silmenin ilk adımında kaldırılır) istek
    // geçersizdir: silinen kullanıcının adı/avatarı yeni bir arkadaş kaydına KOPYALANMAZ.
    const [fromP, toP] = await tx.getAll(col.publicProfiles().doc(r.from), col.publicProfiles().doc(uid));
    if (!fromP.exists || !toP.exists) throw appError('not-found', 'friendRequestNotFound');
    if (accept && (await isBlockedEitherWay(tx, uid, r.from as string)))
      throw appError('failed-precondition', 'socialBlocked');
    const myCount = await tx.get(userSub(uid, 'friends').limit(MAX_FRIENDS));
    if (accept && myCount.size >= MAX_FRIENDS) throw appError('resource-exhausted', 'friendLimitReached');
    tx.delete(ref);
    if (accept) {
      const ts = FieldValue.serverTimestamp();
      tx.set(userSub(uid, 'friends').doc(r.from), {
        username: r.fromUsername,
        displayName: r.fromDisplayName,
        avatarId: r.fromAvatarId ?? null,
        since: ts,
      });
      tx.set(userSub(r.from, 'friends').doc(uid), {
        username: r.toUsername,
        displayName: r.toDisplayName,
        avatarId: r.toAvatarId ?? null,
        since: ts,
      });
    }
    return { status: accept ? 'accepted' : 'rejected' };
  });
});

/** Gönderilen bekleyen isteği geri çeker. */
export const cancelFriendRequest = userCallable(async (req) => {
  const uid = requireAuth(req);
  const to = str(obj(req.data).to, 'Kullanıcı', 3, 128);
  const ref = col.friendRequests().doc(`${uid}_${to}`);
  await ref.delete();
  return { ok: true };
});

export const removeFriend = userCallable(async (req) => {
  const uid = requireAuth(req);
  const friendUid = str(obj(req.data).friendUid, 'Arkadaş', 3, 128);
  const batch = db.batch();
  batch.delete(userSub(uid, 'friends').doc(friendUid));
  batch.delete(userSub(friendUid, 'friends').doc(uid));
  await batch.commit();
  return { ok: true };
});
