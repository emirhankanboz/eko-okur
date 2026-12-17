import { DocumentData, DocumentReference, DocumentSnapshot, FieldPath, FieldValue, Query, Timestamp } from 'firebase-admin/firestore';
import { claimNotification, ClaimInfo, notificationRef, notifications } from '../lib/notifications';
import { bookXpForPages, DAILY_CAPS, DEFAULT_EMISSION_FACTORS, DEFAULT_REWARDS, MARKET } from '../config';
import { auth, col, db, storage } from '../lib/firebase';
import { matchesSignature, PROOF_MAX_BYTES, PROOF_TYPES, proofPathFor } from '../lib/proofs';
import { bool, int, obj, oneOf, requireAdmin, str } from '../lib/http';
import { adminCallable } from '../lib/access';
import { UserTx } from '../lib/userTx';
import { appError, fieldError } from '../lib/errors';
import {
  adminDeleteBookRevokingXp,
  adminDeletionNotice,
  bookId,
  previewBookXpRevoke,
  reviewBookSubmission,
  softDeleteBook,
} from './books';
import { deleteUserData } from './account';
import { freeTextRequired, parseReasonCode } from '../lib/auditRedaction';
import { setAdminRole } from '../lib/adminRoles';
import { computeXpBreakdown, LedgerRow } from '../lib/xpBreakdown';
import { dayKey } from '../lib/time';

/** Serbest açıklama: kategori yoksa veya `other` ise zorunlu (3–200); aksi hâlde isteğe bağlı (boş → null). */
function optionalReason(v: unknown, reasonCode: string | null): string | null {
  if (freeTextRequired(reasonCode)) return str(v, 'Erişim gerekçesi', 3, 200);
  if (v === undefined || v === null || (typeof v === 'string' && v.trim() === '')) return null;
  return str(v, 'Erişim gerekçesi', 3, 200);
}

function audit(adminUid: string, action: string, target: string, extra: Record<string, unknown> = {}) {
  return col.adminAudit().add({ adminUid, action, target, ...extra, at: FieldValue.serverTimestamp() });
}

/** Panel ana sayfası istatistikleri (aggregate count sorguları; belge okuma maliyeti düşüktür). */
export const adminStats = adminCallable(async (req) => {
  await requireAdmin(req);
  const count = async (q: Query) => (await q.count().get()).data().count;
  const [users, pending, completed, rejected, questions, published, books, activities] = await Promise.all([
    count(col.users()),
    count(col.rewardClaims().where('status', '==', 'pending')),
    count(col.rewardClaims().where('status', '==', 'completed')),
    count(col.rewardClaims().where('status', '==', 'rejected')),
    count(col.quizQuestions()),
    count(col.quizQuestions().where('published', '==', true)),
    count(db.collectionGroup('books')),
    count(db.collectionGroup('activities')),
  ]);
  return { users, claims: { pending, completed, rejected }, questions, published, books, activities };
});

/** Kullanıcı listesi (sayfalı). E-posta bu listede YER ALMAZ; ayrıca, kayıt altına alınarak istenir. */
export const adminListUsers = adminCallable(async (req) => {
  await requireAdmin(req);
  const d = obj(req.data ?? {});
  const pageSize = d.pageSize !== undefined ? int(d.pageSize, 'Sayfa boyutu', 1, 100) : 25;
  let q = col.users().orderBy('createdAt', 'desc').limit(pageSize);
  if (typeof d.startAfterId === 'string' && d.startAfterId) {
    const cursor = await col.users().doc(d.startAfterId).get();
    if (cursor.exists) q = q.startAfter(cursor);
  }
  const snap = await q.get();
  return {
    users: snap.docs.map((doc) => {
      const u = doc.data();
      return {
        uid: doc.id,
        username: u.username,
        displayName: u.displayName,
        totalXp: u.totalXp ?? 0,
        spendableXp: u.spendableXp ?? 0,
        counters: u.counters ?? {},
        co2eKgTotal: u.co2eKgTotal ?? 0,
        streak: u.streak ?? null,
        badges: u.badges ?? [],
        bookStats: u.bookStats ?? null,
        createdAt: (u.createdAt as Timestamp | undefined)?.toMillis() ?? null,
      };
    }),
    nextCursor: snap.size === pageSize ? snap.docs[snap.docs.length - 1].id : null,
  };
});

/** Yetkili e-posta erişimi: her erişim adminAudit koleksiyonuna kaydedilir. */
export const adminGetUserEmail = adminCallable(async (req) => {
  const adminUid = await requireAdmin(req);
  const d = obj(req.data);
  const uid = str(d.uid, 'Kullanıcı', 3, 128);
  // K10: yapılandırılmış kategori + (gerektiğinde) kısa serbest açıklama. Kategori yoksa/`other` ise açıklama zorunlu.
  const reasonCode = parseReasonCode('view_email', d.reasonCode);
  const reason = optionalReason(d.reason, reasonCode);
  const user = await auth.getUser(uid).catch(() => null);
  if (!user) throw appError('not-found', 'adminUserNotFound');
  await audit(adminUid, 'view_email', uid, { ...(reason !== null ? { reason } : {}), ...(reasonCode ? { reasonCode } : {}) });
  return { email: user.email ?? null, emailVerified: user.emailVerified };
});

/**
 * Teslim kanıtını SUNUCUDA yazar (2026-11-27). Admin SDK (Cloud Storage API) ile yazılan dosyaya Firebase indirme
 * erişim anahtarı EKLENMEZ → kanıta yalnızca kimlik doğrulamalı ve Storage kurallarına tabi yoldan erişilir (panelde
 * `getData`). Yalnızca yönetici; yalnızca bekleyen talep; yalnızca JPG/PNG/PDF (dosya imzası denetlenir), en fazla
 * 5 MB. Dönen `proofPath` ardından `adminUpdateClaim`'e verilir (talep güncellenemezse panel sahipsiz kaydı bildirir).
 * Loglara ve yanıta dosya içeriği, bağlantı veya anahtar YAZILMAZ.
 */
export const adminUploadClaimProof = adminCallable(async (req) => {
  await requireAdmin(req);
  const d = obj(req.data);
  const claimId = str(d.claimId, 'Talep', 5, 64);
  const contentType = str(d.contentType, 'Kanıt', 5, 40);
  if (!/^[A-Za-z0-9]+$/.test(claimId) || !PROOF_TYPES[contentType] || typeof d.dataBase64 !== 'string')
    throw appError('invalid-argument', 'adminInvalidProofFile');
  if (d.dataBase64.length > Math.ceil((PROOF_MAX_BYTES * 4) / 3) + 4) throw appError('invalid-argument', 'adminInvalidProofFile');
  const bytes = Buffer.from(d.dataBase64, 'base64');
  if (bytes.length === 0 || bytes.length >= PROOF_MAX_BYTES || !matchesSignature(contentType, bytes))
    throw appError('invalid-argument', 'adminInvalidProofFile');
  const claim = await col.rewardClaims().doc(claimId).get();
  if (!claim.exists) throw appError('not-found', 'adminClaimNotFound');
  if (claim.data()!.status !== 'pending') throw appError('failed-precondition', 'adminClaimNotPending');
  const proofPath = proofPathFor(claimId, contentType, Date.now());
  await storage().bucket().file(proofPath).save(bytes, { contentType, resumable: false });
  return { proofPath };
});

/**
 * Teslim kanıtını yöneticiye SUNUCU üzerinden verir (2026-11-27). Panel Storage istemci SDK'sını hiç kullanmaz:
 * Firebase API ile yapılan okuma/meta veri istekleri dosyaya indirme erişim anahtarı ekleyebilir (emulator'da
 * gözlemlendi; kaldırılmış anahtar yeniden oluşuyordu). Admin SDK okumasında anahtar OLUŞMAZ. Yalnızca yönetici;
 * yalnızca talebin kendi `proofPath`'i; her görüntüleme denetim kaydına yazılır (yalnızca talep kimliği).
 * Yanıt: içerik türü + base64 içerik; bağlantı/anahtar YOK.
 */
export const adminGetClaimProof = adminCallable(async (req) => {
  const adminUid = await requireAdmin(req);
  const claimId = str(obj(req.data).claimId, 'Talep', 5, 64);
  const claim = await col.rewardClaims().doc(claimId).get();
  if (!claim.exists) throw appError('not-found', 'adminClaimNotFound');
  const proofPath = claim.data()!.proofPath;
  if (typeof proofPath !== 'string' || !proofPath.startsWith(`claimProofs/${claimId}/`))
    throw appError('not-found', 'adminInvalidProofPath');
  const file = storage().bucket().file(proofPath);
  const [[meta], [bytes]] = await Promise.all([file.getMetadata(), file.download()]);
  if (bytes.length > PROOF_MAX_BYTES) throw appError('invalid-argument', 'adminInvalidProofFile');
  await audit(adminUid, 'view_proof', claimId);
  return { contentType: (meta.contentType as string) ?? 'application/octet-stream', dataBase64: bytes.toString('base64') };
});

/**
 * Sahipsiz teslim kanıtı kaydı (2026-11-27): panel dosyayı Storage'a yükledikten sonra `adminUpdateClaim` başarısız
 * olursa, dosya hiçbir talebe bağlanmadan kalır (Storage kuralları silmeye izin vermez; dosya SİLİNMEZ). Panel bu
 * durumu buraya bildirir; denetim kaydına yalnızca talep kimliği ve dosya yolu yazılır (indirme bağlantısı, erişim
 * anahtarı veya kişisel veri YOK).
 */
export const adminRecordOrphanProof = adminCallable(async (req) => {
  const adminUid = await requireAdmin(req);
  const d = obj(req.data);
  const claimId = str(d.claimId, 'Talep', 5, 64);
  const proofPath = str(d.proofPath, 'Kanıt', 5, 300);
  // Yalnızca panelin ürettiği biçim: claimProofs/<talep kimliği>/<zaman damgası>.<küçük harf uzantı>
  const prefix = `claimProofs/${claimId}/`;
  const name = proofPath.startsWith(prefix) ? proofPath.slice(prefix.length) : '';
  if (!/^[A-Za-z0-9]+$/.test(claimId) || !/^\d+\.[a-z0-9]{0,5}$/.test(name))
    throw appError('invalid-argument', 'adminInvalidProofPath');
  await audit(adminUid, 'orphan_proof', claimId, { proofPath });
  return { ok: true };
});

/**
 * Talep durumunu değiştirir. Yalnızca "pending" talepler sonuçlandırılabilir.
 * Ret durumunda XP iadesi ve stok iadesi aynı transaction içinde ve YALNIZCA BİR KEZ yapılır.
 */
export const adminUpdateClaim = adminCallable(async (req) => {
  const adminUid = await requireAdmin(req);
  const d = obj(req.data);
  const claimId = str(d.claimId, 'Talep', 5, 64);
  const status = oneOf(d.status, 'Durum', ['completed', 'rejected'] as const);
  const adminNote = d.adminNote ? str(d.adminNote, 'Not', 0, MARKET.maxNoteLength) : null;
  const proofPath = d.proofPath ? str(d.proofPath, 'Kanıt', 5, 300) : null;
  if (proofPath && !proofPath.startsWith(`claimProofs/${claimId}/`))
    throw appError('invalid-argument', 'adminInvalidProofPath');

  const result = await db.runTransaction(async (tx) => {
    const ref = col.rewardClaims().doc(claimId);
    const snap = await tx.get(ref);
    if (!snap.exists) throw appError('not-found', 'adminClaimNotFound');
    const c = snap.data()!;
    if (c.status !== 'pending') throw appError('failed-precondition', 'adminClaimNotPending');

    let ctx: UserTx | null = null;
    let rewardSnap: DocumentSnapshot | null = null;
    if (status === 'rejected') {
      if (c.uid) ctx = await new UserTx(tx, c.uid).load();
      rewardSnap = await tx.get(col.rewards().doc(c.rewardId));
    }
    const notifSnap = await tx.get(notificationRef(claimId));

    const patch: Record<string, unknown> = {
      status,
      adminNote,
      handledBy: adminUid,
      handledAt: FieldValue.serverTimestamp(),
      // Saklama başlangıcı (2026-12-03 kararı: ödül işlem kaydı 2 yıl, SONUÇLANMADAN itibaren). Yalnızca bekleyen →
      // sonuçlandı geçişinde BİR KEZ yazılır (yukarıdaki pending denetimi); sonraki güncellemeler değiştirmez.
      resolvedAt: FieldValue.serverTimestamp(),
      updatedAt: FieldValue.serverTimestamp(),
    };
    if (proofPath) patch.proofPath = proofPath;
    if (status === 'rejected' && !c.refunded) {
      if (ctx) {
        ctx.refund(c.priceXp, `refund:${c.rewardId}`, claimId);
        ctx.commit();
      }
      if (rewardSnap?.exists && typeof rewardSnap.data()!.stock === 'number')
        tx.update(rewardSnap.ref, { stock: FieldValue.increment(1) });
      patch.refunded = true;
      patch.refundedAt = FieldValue.serverTimestamp();
    }
    tx.update(ref, patch);
    // Bildirimdeki durum talep ile aynı transaction'da güncellenir (eski talepler için oluşturulur).
    const notifPatch = { claimStatus: status, handledBy: adminUid, updatedAt: FieldValue.serverTimestamp() };
    if (notifSnap.exists) tx.update(notifSnap.ref, notifPatch);
    else tx.set(notifSnap.ref, { ...claimNotification(claimId, claimInfo(c), c.createdAt ?? FieldValue.serverTimestamp()), ...notifPatch });
    return { ok: true, status, refunded: patch.refunded === true };
  });
  await audit(adminUid, `claim_${status}`, claimId, { note: adminNote });
  return result;
});

const claimInfo = (c: DocumentData): ClaimInfo => ({
  uid: (c.uid as string | null) ?? null,
  username: (c.username as string) ?? '',
  rewardId: (c.rewardId as string) ?? '',
  rewardName: (c.rewardName as string) ?? '',
  priceXp: Number(c.priceXp ?? 0),
});

/**
 * Bildirimleri bu yönetici için okundu/okunmadı işaretler. Okundu bilgisi yönetici bazındadır
 * (`readBy.{adminUid}`); bir yöneticinin işlemi diğerlerinin durumunu değiştirmez.
 * `all: true` ile okunmamış tüm bildirimler (en fazla 300) okundu yapılır.
 */
export const adminMarkNotifications = adminCallable(async (req) => {
  const adminUid = await requireAdmin(req);
  const d = obj(req.data);
  const read = bool(d.read, 'Okundu');
  let refs: DocumentReference[];
  if (d.all === true) {
    const snap = await notifications().orderBy('createdAt', 'desc').limit(300).get();
    refs = snap.docs.filter((x) => !(x.data().readBy ?? {})[adminUid]).map((x) => x.ref);
  } else {
    if (!Array.isArray(d.ids) || d.ids.length === 0 || d.ids.length > 100)
      throw appError('invalid-argument', 'adminInvalidNotificationList');
    refs = d.ids.map((id) => notificationRef(str(id, 'Bildirim', 5, 64)));
  }
  const existing = refs.length ? (await db.getAll(...refs)).filter((s) => s.exists) : [];
  const batch = db.batch();
  for (const s of existing) {
    batch.update(s.ref, new FieldPath('readBy', adminUid), read ? FieldValue.serverTimestamp() : FieldValue.delete());
  }
  if (existing.length) await batch.commit();
  return { ok: true, updated: existing.length };
});

/**
 * Bekleyen taleplerin her biri için bildirim olduğundan emin olur (eski kayıtlar veya olası
 * tutarsızlıklar için onarım). Bildirim kimliği talep kimliği olduğundan mükerrer oluşmaz.
 * Panel açılışında çağrılır.
 */
export const adminSyncNotifications = adminCallable(async (req) => {
  await requireAdmin(req);
  const pending = await col.rewardClaims().where('status', '==', 'pending').limit(300).get();
  if (pending.empty) return { created: 0 };
  const existing = await db.getAll(...pending.docs.map((c) => notificationRef(c.id)));
  const batch = db.batch();
  let created = 0;
  existing.forEach((n, i) => {
    if (n.exists) return;
    const c = pending.docs[i];
    batch.create(n.ref, claimNotification(c.id, claimInfo(c.data()), c.data().createdAt ?? FieldValue.serverTimestamp()));
    created++;
  });
  if (created) await batch.commit();
  return { created };
});

/** Yönetici yetkisi verme/alma (custom claims). Yalnızca mevcut yöneticiler çağırabilir. */
export const adminSetRole = adminCallable(async (req) => {
  const adminUid = await requireAdmin(req);
  const d = obj(req.data);
  const uid = str(d.uid, 'Kullanıcı', 3, 128);
  const isAdmin = bool(d.admin, 'Yetki');
  if (uid === adminUid && !isAdmin) throw appError('failed-precondition', 'adminSelfRevoke');
  // D4 + N-3: claim + adminRoles aynası birlikte (lib/adminRoles.ts; sıra fail-closed). Kaldırmada önce adminRoles
  // belgesi silinir (aday kuralla doğrudan Firestore erişimi HEMEN kapanır), sonra claim kaldırılır ve yenileme
  // token'ları iptal edilir → panel oturumu dakikalık denetimde kapanır; yeni callable çağrıları requireAdmin'in güncel
  // talep denetimiyle HEMEN reddedilir. Hesap Auth'ta yoksa verme işlemi getUser hatasıyla durur (belge yazılmaz).
  await setAdminRole({ db, auth }, uid, isAdmin, adminUid);
  await audit(adminUid, isAdmin ? 'grant_admin' : 'revoke_admin', uid);
  return { ok: true };
});

/** Varsayılan ödülleri ve emisyon katsayılarını eksikse oluşturur (mevcutların üzerine yazmaz). */
export const adminBootstrap = adminCallable(async (req) => {
  const adminUid = await requireAdmin(req);
  const batch = db.batch();
  for (const r of DEFAULT_REWARDS) {
    const ref = col.rewards().doc(r.id);
    if (!(await ref.get()).exists) {
      batch.set(ref, {
        name: r.name,
        description: r.description,
        name_en: r.name_en,
        description_en: r.description_en,
        priceXp: r.priceXp,
        icon: r.icon,
        stock: r.stock,
        order: r.order,
        active: true,
        createdAt: FieldValue.serverTimestamp(),
      });
    }
  }
  const fRef = col.config().doc('emissionFactors');
  if (!(await fRef.get()).exists) batch.set(fRef, DEFAULT_EMISSION_FACTORS);
  await batch.commit();
  await audit(adminUid, 'bootstrap', 'config');
  return { ok: true };
});

// ======================= Moderasyon (2026-11-28) =======================

/**
 * Yönetici kitap silmesi: kullanıcının `deleteBook` işlemiyle AYNI ortak işlem (`softDeleteBook`) — kitap kullanıcının
 * listesinden kalkar, güncel `bookStats` düşer; kazanılmış XP / ledger / rozet / tarihsel sayaç / görev DEĞİŞMEZ
 * (XP geri alma kararı kullanıcıya bırakıldı; mevcut kural korunur). Gerekçe zorunlu, denetim kaydına yazılır.
 * İdempotent: zaten silinmiş kitapta yeni denetim kaydı oluşmaz.
 */
export const adminDeleteBook = adminCallable(async (req) => {
  const adminUid = await requireAdmin(req);
  const d = obj(req.data);
  const uid = str(d.uid, 'Kullanıcı', 1, 128);
  const id = bookId(d.bookId);
  // Gerekçe kullanıcıya gösterilir (kitap silme bildirimi) → serbest metin ZORUNLU kalır; kategori isteğe bağlı eklenir.
  const reason = str(d.reason, 'Erişim gerekçesi', 3, 200);
  const reasonCode = parseReasonCode('delete_book', d.reasonCode);
  // XP geri alma İSTEĞE BAĞLI ve varsayılan KAPALI: yalnızca açıkça `true` gönderilirse uygulanır (2026-11-28).
  if (d.revokeXp === true) {
    const r = await adminDeleteBookRevokingXp(adminUid, uid, id, reason, reasonCode);
    return { deleted: true, alreadyDeleted: r.alreadyDeleted, xpRevoke: r.xpRevoke };
  }
  // T-4: XP'ye dokunulmadığı bildirim, silmeyle aynı transaction'daki yazımda (xp: null → "XP'n değişmedi").
  const r = await softDeleteBook(uid, id, { deletedBy: 'admin', ...adminDeletionNotice(reason, null, FieldValue.serverTimestamp()) });
  if (!r.alreadyDeleted) await audit(adminUid, 'delete_book', uid, { bookId: id, reason, ...(reasonCode ? { reasonCode } : {}) });
  return { deleted: true, alreadyDeleted: r.alreadyDeleted };
});

/**
 * Kitap silme onay penceresi için XP geri alma ÖNİZLEMESİ (salt okunur, 2026-11-28): kitabın ledger'daki gerçek
 * kazanımı, geri alınabilecek / harcandığı için geri alınamayacak miktar ve bekleyen ödül talebi sayısı.
 */
export const adminBookXpPreview = adminCallable(async (req) => {
  await requireAdmin(req);
  const d = obj(req.data);
  const uid = str(d.uid, 'Kullanıcı', 1, 128);
  const id = bookId(d.bookId);
  return previewBookXpRevoke(uid, id);
});

/**
 * Yönetici hesap silmesi: kullanıcının kendi silmesiyle AYNI ortak altyapı (`deleteUserData`). Yönetici hesapları ve
 * yöneticinin kendisi silinemez; gerekçe zorunlu; yanlış hesabı silmeyi önlemek için `confirmUsername` hesabın
 * güncel kullanıcı adıyla birebir eşleşmeli. Tekrar çağrı güvenlidir (yarım kalan silme tamamlanır; tamamen
 * silinmişse `alreadyDeleted`). Denetim kaydı silmeden ÖNCE yazılır (silme bu kayda uid içermeyen not ekler).
 */
export const adminDeleteUser = adminCallable(async (req) => {
  const adminUid = await requireAdmin(req);
  const d = obj(req.data);
  const uid = str(d.uid, 'Kullanıcı', 1, 128);
  const reasonCode = parseReasonCode('delete_user', d.reasonCode);
  const reason = optionalReason(d.reason, reasonCode);
  const confirmUsername = typeof d.confirmUsername === 'string' ? d.confirmUsername.trim().toLowerCase() : '';
  if (uid === adminUid) throw appError('failed-precondition', 'adminCannotDeleteSelf');

  const [authUser, uSnap] = await Promise.all([auth.getUser(uid).catch(() => null), col.users().doc(uid).get()]);
  if (authUser?.customClaims?.admin === true) throw appError('failed-precondition', 'adminCannotDeleteAdmin');
  if (!authUser && !uSnap.exists) return { deleted: true, alreadyDeleted: true };
  const u = uSnap.exists ? uSnap.data()! : null;
  if (u && !u.accountDeletion) {
    if (confirmUsername !== String(u.username ?? '').toLowerCase())
      throw fieldError('fieldInvalid', 'Kullanıcı adı');
    await audit(adminUid, 'delete_user', uid, { ...(reason !== null ? { reason } : {}), ...(reasonCode ? { reasonCode } : {}) });
  }
  await deleteUserData(uid, 'admin', adminUid);
  return { deleted: true, alreadyDeleted: false };
});

const REPORT_RESOLUTIONS = ['dismissed', 'actionTaken'] as const;
const msOf = (v: unknown) => (v instanceof Timestamp ? v.toMillis() : null);

/** Şikâyet listesi (en yeni 100; durum süzgeci bellekte — ek indeks gerekmez). Güncel profil durumu da döner. */
export const adminListReports = adminCallable(async (req) => {
  await requireAdmin(req);
  const status = oneOf(obj(req.data).status ?? 'open', 'Durum', ['open', 'resolved', 'all'] as const);
  const snap = await col.userReports().orderBy('createdAt', 'desc').limit(100).get();
  const docs = snap.docs.filter((r) => status === 'all' || r.data().status === status);
  const targets = [...new Set(docs.map((r) => r.data().targetUid as string | null).filter((x): x is string => !!x))];
  const profiles = targets.length ? await db.getAll(...targets.map((t) => col.publicProfiles().doc(t))) : [];
  const current = new Map(profiles.map((p) => [p.id, p.exists ? p.data()! : null]));
  return {
    reports: docs.map((r) => {
      const x = r.data();
      const p = x.targetUid ? current.get(x.targetUid) : null;
      return {
        id: r.id,
        reason: x.reason,
        note: x.note ?? null,
        status: x.status,
        resolution: x.resolution ?? null,
        resolutionNote: x.resolutionNote ?? null,
        createdAtMs: msOf(x.createdAt),
        resolvedAtMs: msOf(x.resolvedAt),
        reporterUsername: x.reporterUsername ?? null,
        targetUid: x.targetUid ?? null,
        targetUsername: x.targetUsername ?? null,
        targetDisplayName: x.targetDisplayName ?? null,
        targetCurrentUsername: (p?.username as string | undefined) ?? null,
        targetCurrentDisplayName: (p?.displayName as string | undefined) ?? null,
        targetExists: !!p,
      };
    }),
  };
});

/** Şikâyeti sonuçlandırır (reddedildi / işlem yapıldı); denetim kaydına yazılır. */
export const adminResolveReport = adminCallable(async (req) => {
  const adminUid = await requireAdmin(req);
  const d = obj(req.data);
  const reportId = str(d.reportId, 'Talep', 3, 300);
  const resolution = oneOf(d.resolution, 'Durum', REPORT_RESOLUTIONS);
  const note = d.note ? str(d.note, 'Not', 1, 300) : null;
  await db.runTransaction(async (tx) => {
    const ref = col.userReports().doc(reportId);
    const snap = await tx.get(ref);
    if (!snap.exists) throw appError('not-found', 'adminReportNotFound');
    tx.update(ref, {
      status: 'resolved',
      resolution,
      resolutionNote: note,
      resolvedBy: adminUid,
      resolvedAt: FieldValue.serverTimestamp(),
    });
  });
  await audit(adminUid, 'resolve_report', reportId, { resolution });
  return { ok: true };
});

// ---------------- Kitap Onayları (2026-11-28) ----------------

const BOOK_REVIEW_STATUSES = ['pending', 'approved', 'rejected'] as const;

/**
 * Kitap taleplerini listeler (yönetici). Sunucu tarafında collectionGroup sorgusu: istemci kurallarına gerek yok.
 * Bekleyenler en eskiden (ilk gelen ilk değerlendirilir), diğerleri en yeniden sıralanır; en fazla 100 kayıt.
 * Kullanıcı adı gönderim anındaki anlık görüntüdür (ek okuma yok). İnceleme notu: `duplicate` (daha önce XP kazandırmış
 * kitap → onayda XP vermez), `possibleDuplicate` (yazarsız eski kayıtla belirsiz eşleşme), `baseXp` (formül tahmini).
 */
export const adminListBookSubmissions = adminCallable(async (req) => {
  await requireAdmin(req);
  const d = obj(req.data ?? {});
  const status = oneOf(d.status ?? 'pending', 'Durum', BOOK_REVIEW_STATUSES);
  const snap = await db
    .collectionGroup('books')
    .where('status', '==', status)
    .orderBy('submittedAt', status === 'pending' ? 'asc' : 'desc')
    .limit(100)
    .get();
  return {
    items: snap.docs.map((doc) => {
      const b = doc.data();
      const pages = Number(b.pages ?? 0);
      return {
        uid: doc.ref.parent.parent!.id,
        bookId: doc.id,
        username: b.username ?? null,
        title: b.title ?? '',
        author: b.author ?? '',
        pages,
        review: b.review ?? '',
        status: b.status,
        submittedAt: (b.submittedAt as Timestamp | undefined)?.toMillis() ?? null,
        reviewedAt: (b.reviewedAt as Timestamp | undefined)?.toMillis() ?? null,
        dayKey: b.dayKey ?? null,
        duplicate: b.duplicate === true,
        possibleDuplicate: b.possibleDuplicate === true,
        baseXp: b.duplicate === true ? 0 : bookXpForPages(pages),
        xpAwarded: Number(b.xpAwarded ?? 0),
        rejectReason: b.rejectReason ?? null,
        rejectReasonCode: b.rejectReasonCode ?? null,
      };
    }),
  };
});

/** Bekleyen kitap sayısı (menü rozeti). Tek aggregate count sorgusu — belge okumaz; panel bunu seyrek yoklar. */
export const adminBookSubmissionCount = adminCallable(async (req) => {
  await requireAdmin(req);
  const snap = await db.collectionGroup('books').where('status', '==', 'pending').count().get();
  return { pending: snap.data().count };
});

/** Kitap talebini onaylar veya (zorunlu gerekçeyle) reddeder. Ayrıntı: `reviewBookSubmission`. */
export const adminReviewBook = adminCallable(async (req) => {
  const adminUid = await requireAdmin(req);
  const d = obj(req.data);
  const uid = str(d.uid, 'Kullanıcı', 1, 128);
  const id = bookId(d.bookId);
  const decision = oneOf(d.decision, 'Durum', ['approve', 'reject'] as const);
  // Ret (2026-12-03): yapılandırılmış kategori + gerektiğinde açıklama. Kategori yoksa veya `other` ise açıklama ZORUNLU
  // (eski davranış); kategori yeterliyse açıklama isteğe bağlı — kullanıcıya kategorinin yerelleştirilmiş adı gösterilir.
  const reasonCode = decision === 'reject' ? parseReasonCode('reject_book', d.reasonCode) : null;
  const reason = decision === 'reject' ? optionalReason(d.reason, reasonCode) : null;
  return reviewBookSubmission(adminUid, uid, id, decision, reason, reasonCode);
});

// ======================= D9: XP kaynak analizi (2026-11-28) =======================

/** Bir analizde okunacak en fazla ledger kaydı (sayfa başına 500). Aşılırsa sonuç "kısmi" işaretlenir. */
export const XP_BREAKDOWN_CAP = 1500;
const XP_BREAKDOWN_PAGE = 500;

/**
 * Ödül talebini / kullanıcıyı inceleyen yöneticiye XP kaynak dağılımı (D9; docs/XP_SECURITY_REVIEW.md öneri 3).
 * YALNIZCA yönetici isteğiyle çalışır (panel ekranı açıldığında otomatik/sürekli OKUMAZ). Okuma: profil + 1 count
 * aggregate + en çok XP_BREAKDOWN_CAP ledger kaydı (500'lük sayfalar, en yeniden) [+ talep belgesi]. Kısmi geçmişten
 * kesin toplam/uyum sonucu üretilmez (xpBreakdown.ts). Hiçbir şey yazılmaz/değiştirilmez; yalnızca erişim denetim
 * kaydına (`view_xp_breakdown`) yazılır. Otomatik engelleme/etiketleme/ret YOKTUR.
 */
export const adminXpBreakdown = adminCallable(async (req) => {
  const adminUid = await requireAdmin(req);
  const d = obj(req.data);
  let uid: string;
  let claim: Record<string, unknown> | null = null;
  if (d.claimId !== undefined) {
    const claimId = str(d.claimId, 'Talep', 5, 64);
    const c = await col.rewardClaims().doc(claimId).get();
    if (!c.exists) throw appError('not-found', 'adminClaimNotFound');
    const cd = c.data()!;
    if (typeof cd.uid !== 'string' || !cd.uid) throw appError('not-found', 'adminUserNotFound'); // hesap silinmiş
    uid = cd.uid;
    claim = {
      id: claimId,
      priceXp: typeof cd.priceXp === 'number' ? cd.priceXp : null,
      status: cd.status ?? null,
      createdAtMs: cd.createdAt?.toMillis?.() ?? null,
    };
  } else {
    uid = str(d.uid, 'Kullanıcı', 3, 128);
  }
  const uSnap = await col.users().doc(uid).get();
  if (!uSnap.exists) throw appError('not-found', 'adminUserNotFound');
  const u = uSnap.data()!;

  const ledger = col.users().doc(uid).collection('ledger');
  const ledgerCount = (await ledger.count().get()).data().count;
  const rows: LedgerRow[] = [];
  let last: DocumentSnapshot | null = null;
  while (rows.length < XP_BREAKDOWN_CAP) {
    let q = ledger
      .orderBy('createdAt', 'desc')
      .select('amount', 'category', 'reason', 'affectsTotal', 'spendableDelta', 'unrecovered', 'dayKey', 'createdAt')
      .limit(Math.min(XP_BREAKDOWN_PAGE, XP_BREAKDOWN_CAP - rows.length));
    if (last) q = q.startAfter(last);
    const page = await q.get();
    for (const doc of page.docs) {
      const x = doc.data();
      rows.push({
        amount: typeof x.amount === 'number' ? x.amount : 0,
        category: x.category ?? null,
        reason: x.reason ?? null,
        affectsTotal: x.affectsTotal ?? null,
        spendableDelta: typeof x.spendableDelta === 'number' ? x.spendableDelta : null,
        unrecovered: typeof x.unrecovered === 'number' ? x.unrecovered : null,
        dayKey: typeof x.dayKey === 'string' ? x.dayKey : null,
        createdAtMs: x.createdAt?.toMillis?.() ?? null,
      });
    }
    if (page.size < XP_BREAKDOWN_PAGE) break;
    last = page.docs[page.docs.length - 1];
  }

  const now = new Date();
  const back = (days: number) => dayKey(new Date(now.getTime() - days * 86_400_000));
  const breakdown = computeXpBreakdown({
    rows,
    ledgerCount,
    cap: XP_BREAKDOWN_CAP,
    todayKey: dayKey(now),
    last7FromKey: back(6),
    last30FromKey: back(29),
    caps: DAILY_CAPS,
    profile: { totalXp: Number(u.totalXp ?? 0), spendableXp: Number(u.spendableXp ?? 0) },
  });
  await audit(adminUid, 'view_xp_breakdown', uid, claim ? { claimId: claim.id } : {});
  const createdAtMs: number | null = u.createdAt?.toMillis?.() ?? null;
  return {
    uid,
    username: u.username ?? null,
    totalXp: Number(u.totalXp ?? 0),
    spendableXp: Number(u.spendableXp ?? 0),
    accountCreatedAtMs: createdAtMs,
    accountAgeDays: createdAtMs === null ? null : Math.floor((now.getTime() - createdAtMs) / 86_400_000),
    claim,
    dailyCaps: DAILY_CAPS,
    ...breakdown,
  };
});
