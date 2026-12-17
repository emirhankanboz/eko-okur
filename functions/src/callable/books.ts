import { DocumentData, FieldValue, Transaction } from 'firebase-admin/firestore';
import { BOOK, bookXpForPages } from '../config';
import { col, db, userRef, userSub } from '../lib/firebase';
import { int, obj, requestId, requireAuth, str } from '../lib/http';
import { userCallable } from '../lib/access';
import { fieldError } from '../lib/errors';
import { applyBookChange, bookEarnedXp, bookKey, bookKey2, bookMatchKeys, BookStats, bookStatus, compactText, computeBookStats, planXpRevoke, XpRevokePlan } from '../lib/rules';
import { assertActiveProfile, periodRefs, readRequest, saveRequest, UserTx } from '../lib/userTx';
import { dateOfDayKey, periods, weekKeyOfDay } from '../lib/time';
import { appError } from '../lib/errors';

/*
 * Veri modeli (DECISIONS.md D-20, D-21):
 * - users.bookStats {active, activeEligible} → GÜNCEL kitaplık (silme/düzenlemeyle değişir).
 * - users.counters.books / eligibleBooks    → TARİHSEL başarı sayaçları (yalnızca artar; rozet/görev).
 * - users/{uid}/bookKeys + ledger           → kalıcı XP kazanım kayıtları (asla silinmez).
 */

/**
 * Güncel kitap istatistiğini okur. Alan yoksa (eski hesap) kullanıcının tüm kitapları okunup
 * baştan hesaplanır; `total` yalnızca bu geçişte döner (tarihsel `counters.books` onarımı için).
 * Transaction kuralı gereği yazmalardan ÖNCE çağrılmalıdır.
 */
async function readBookStats(
  tx: Transaction,
  uid: string,
  user: DocumentData | undefined,
): Promise<{ stats: BookStats; total: number | null }> {
  const bs = user?.bookStats;
  if (bs && typeof bs.active === 'number' && typeof bs.activeEligible === 'number') {
    return { stats: { active: bs.active, activeEligible: bs.activeEligible }, total: null };
  }
  const all = await tx.get(userSub(uid, 'books'));
  // `total` tarihsel `counters.books` onarımı içindir: yalnızca ONAYLANMIŞ (silinmiş dahil) kitaplar sayılır (2026-11-28).
  const approved = all.docs.filter((d) => bookStatus(d.data()) === 'approved').length;
  return { stats: computeBookStats(all.docs.map((d) => d.data()), BOOK.eligibleMinPages), total: approved };
}

/** Tarihsel `counters.books` hiçbir zaman toplam eklenen kitap sayısının altında kalmaz. */
function userBookPatch(uData: DocumentData | undefined, bookStats: BookStats, total: number | null) {
  const patch: Record<string, unknown> = { bookStats, updatedAt: FieldValue.serverTimestamp() };
  const books = (uData?.counters?.books as number | undefined) ?? 0;
  if (total !== null && total > books) patch.counters = { books: total };
  return patch;
}

/**
 * Kitap GÖNDERİMİ (2026-11-28, kitap onay sistemi). Kitap artık doğrudan onaylı okuma kaydı olmaz:
 * - `status: 'pending'` ile saklanır; onaylanana kadar XP, istatistik (`bookStats`/`counters`), görev, rozet ve
 *   sıralamayı ETKİLEMEZ. Gönderim günü/haftası (`dayKey`/`weekKey`) SUNUCU saatinden (Türkiye) belirlenir; istemci
 *   tarih gönderemez. XP onayda bu güne göre hesaplanır (bkz. `reviewBookSubmission`).
 * - Kitap adı, yazar adı ve sayfa sayısı zorunlu; yalnızca boşluk/noktalama içeren ad ve yazar reddedilir.
 * - Aynı kitap (v1/v2 anahtarı) için ikinci BEKLEYEN talep oluşamaz (`bookPending/{key2}` rezervasyonu; eşzamanlı
 *   gönderimlerde transaction tek kaydı bırakır). Daha önce XP kazandırmış kitap yine gönderilebilir ama `duplicate`
 *   işaretlenir ve onayda XP vermez (mevcut kural). Yazarsız eski kayıtla belirsiz eşleşme yalnızca `possibleDuplicate`
 *   uyarısıdır; otomatik birleştirilmez (yönetici karar verir).
 * - Günlük gönderim sınırı (`maxBooksPerDay`) korunur; `requestId` ile tekrar önleme aynıdır.
 */
export const addBook = userCallable(async (req) => {
  const uid = requireAuth(req);
  const d = obj(req.data);
  const rid = requestId(d.requestId);
  const title = str(d.title, 'Kitap adı', 1, BOOK.maxTitleLength);
  const author = str(d.author, 'Yazar adı', 1, BOOK.maxAuthorLength);
  const pages = int(d.pages, 'Sayfa sayısı', 1, BOOK.maxPages);
  const review = str(d.review, 'Değerlendirme', BOOK.minReviewLength, BOOK.maxReviewLength);
  if (!compactText(title)) throw fieldError('fieldInvalid', 'Kitap adı');
  if (!compactText(author)) throw fieldError('fieldInvalid', 'Yazar adı');
  const keys = bookMatchKeys(title, author);
  const [key, key2] = keys.exact;

  return db.runTransaction(async (tx) => {
    const prev = await readRequest(tx, uid, rid, 'addBook');
    if (prev) return prev.result;

    const p = periods(new Date());
    const dayRef = periodRefs(uid, p).day;
    const pendRef = userSub(uid, 'bookPending').doc(key2);
    const keyRefs = [...keys.exact, ...keys.titleOnly].map((k) => userSub(uid, 'bookKeys').doc(k));
    const [uSnap, daySnap, pendSnap, ...keySnaps] = await tx.getAll(userRef(uid), dayRef, pendRef, ...keyRefs);
    assertActiveProfile(uSnap);
    if (pendSnap.exists) {
      const holder = await tx.get(userSub(uid, 'books').doc(String(pendSnap.data()!.bookId)));
      if (holder.exists && holder.data()!.deleted !== true && bookStatus(holder.data()) === 'pending')
        throw appError('already-exists', 'bookAlreadyPending');
    }
    const bookCount = Number(daySnap.data()?.bookCount ?? 0);
    if (bookCount >= BOOK.maxBooksPerDay)
      throw appError('resource-exhausted', 'dailyBookLimit', { limit: BOOK.maxBooksPerDay });

    // Eski (v2 anahtarı olmayan) onaylı kitaplarla da karşılaştır: ad + yazar sadeleştirilmiş biçimde aynıysa yinelenen;
    // eski kayıtta yazar YOKSA ve ad aynıysa yalnızca belirsiz eşleşme (yönetici görür, otomatik birleştirilmez).
    const ownBooks = await tx.get(userSub(uid, 'books'));
    const cTitle = compactText(title);
    const cAuthor = compactText(author);
    let legacyExact = false;
    let legacyTitleOnly = false;
    for (const b of ownBooks.docs) {
      const x = b.data();
      if (bookStatus(x) !== 'approved') continue;
      const sameKey = x.key2 === key2 || x.key === key;
      const sameTitle = compactText(String(x.title ?? '')) === cTitle;
      const a = compactText(String(x.author ?? ''));
      // D10 (2026-11-28): aynı kitap ONAYLI ve AKTİF olarak listede varsa yeni kopya oluşturulamaz (istatistik şişirme yok).
      // Yazarsız eski kayıtla yalnızca başlık eşleşmesi bu engele GİRMEZ (belirsiz eşleşme; aşağıda uyarı).
      if (x.deleted !== true && (sameKey || (sameTitle && a === cAuthor))) throw appError('already-exists', 'bookAlreadyInList');
      if (!sameTitle) continue;
      if (a === cAuthor) legacyExact = true;
      else if (a === '') legacyTitleOnly = true;
    }
    const duplicate = legacyExact || keySnaps.slice(0, keys.exact.length).some((k) => k.exists);
    const possibleDuplicate = !duplicate && (legacyTitleOnly || keySnaps.slice(keys.exact.length).some((k) => k.exists));
    const ts = FieldValue.serverTimestamp();
    const bookRef = userSub(uid, 'books').doc();
    tx.set(bookRef, {
      title,
      author,
      pages,
      review,
      key,
      key2,
      status: 'pending',
      duplicate,
      possibleDuplicate,
      eligible: false,
      xpAwarded: 0,
      deleted: false,
      dayKey: p.dayKey,
      weekKey: p.weekKey,
      username: uSnap.data()!.username ?? null,
      submittedAt: ts,
      createdAt: ts,
    });
    tx.set(pendRef, { bookId: bookRef.id, createdAt: ts });
    tx.set(dayRef, { dayKey: p.dayKey, bookCount: bookCount + 1, updatedAt: ts }, { merge: true });

    const result = {
      bookId: bookRef.id,
      status: 'pending',
      xpAwarded: 0,
      baseXp: duplicate ? 0 : bookXpForPages(pages),
      duplicate,
      possibleDuplicate,
    };
    saveRequest(tx, uid, rid, 'addBook', result);
    return result;
  });
});

/** Kitap belge kimliği doğrulaması (Firestore otomatik kimlikleri). */
export function bookId(v: unknown): string {
  if (typeof v !== 'string' || !/^[A-Za-z0-9_-]{1,64}$/.test(v)) {
    throw appError('invalid-argument', 'invalidBookId');
  }
  return v;
}

/**
 * Kullanıcının kendi kitabını düzenler (ad, yazar, sayfa, değerlendirme).
 * XP güvenliği (DECISIONS.md D-20, D-21):
 * - Düzenleme hiçbir zaman XP vermez/almaz; `xpAwarded`, `eligible` (eklendiği andaki XP/görev
 *   uygunluğu) ve `duplicate` dondurulur. Tarihsel sayaçlara, dönem (görev) belgelerine ve
 *   ledger'a dokunulmaz; sayfa sayısını artırmak ek XP, görev veya rozet ilerlemesi sağlamaz.
 * - Yalnızca güncel `bookStats.activeEligible`, sayfa sayısı 30 eşiğini geçerse ±1 değişir.
 * - Ad/yazar değişirse yeni anahtar da `bookKeys`'e kaydedilir; eski anahtar asla silinmez.
 * - Yol `users/{auth.uid}/books` olduğundan başka kullanıcının kitabına erişilemez.
 */
export const updateBook = userCallable(async (req) => {
  const uid = requireAuth(req);
  const d = obj(req.data);
  const id = bookId(d.bookId);
  const title = str(d.title, 'Kitap adı', 1, BOOK.maxTitleLength);
  const author = str(d.author, 'Yazar adı', 1, BOOK.maxAuthorLength);
  const pages = int(d.pages, 'Sayfa sayısı', 1, BOOK.maxPages);
  const review = str(d.review, 'Değerlendirme', BOOK.minReviewLength, BOOK.maxReviewLength);
  const key = bookKey(title, author);
  const key2 = bookKey2(title, author);

  return db.runTransaction(async (tx) => {
    const ref = userSub(uid, 'books').doc(id);
    const keyRef = userSub(uid, 'bookKeys').doc(key);
    const key2Ref = userSub(uid, 'bookKeys').doc(key2);
    const [snap, keySnap, uSnap, key2Snap] = await tx.getAll(ref, keyRef, userRef(uid), key2Ref);
    if (!snap.exists || snap.data()!.deleted === true) throw appError('not-found', 'bookNotFound');
    const book = snap.data()!;
    // Yalnızca ONAYLI kitaplar düzenlenir: bekleyen talep düzenlenemez (sayfa/ad değiştirerek onaylanacak XP'yi
    // etkileyemez — iptal edip yeniden gönderilir); reddedilen/iptal edilen düzeltilip YENİ talep olarak gönderilir.
    if (bookStatus(book) === 'pending') throw appError('failed-precondition', 'bookPendingReview');
    if (bookStatus(book) !== 'approved') throw appError('failed-precondition', 'bookSubmissionClosed');
    const { stats, total } = await readBookStats(tx, uid, uSnap.data());
    const bookStats = applyBookChange(stats, book, { ...book, pages }, BOOK.eligibleMinPages);

    tx.update(ref, {
      title,
      author,
      pages,
      review,
      key,
      key2,
      // İlk eklemedeki anahtar denetim için saklanır.
      originalKey: book.originalKey ?? book.key ?? key,
      editCount: FieldValue.increment(1),
      updatedAt: FieldValue.serverTimestamp(),
    });
    if (!keySnap.exists) {
      tx.set(keyRef, { bookId: id, source: 'edit', xpAwarded: false, createdAt: FieldValue.serverTimestamp() });
    }
    if (!key2Snap.exists) {
      tx.set(key2Ref, { bookId: id, source: 'edit', xpAwarded: false, createdAt: FieldValue.serverTimestamp() });
    }
    if (uSnap.exists) tx.set(userRef(uid), userBookPatch(uSnap.data(), bookStats, total), { merge: true });
    return {
      bookId: id,
      xpAwarded: 0,
      xpUnchanged: true,
      previousXpAwarded: (book.xpAwarded as number | undefined) ?? 0,
      bookStats,
    };
  });
});

/**
 * Kullanıcının kendi kitabını silmesi (2026-11-28 — DAVRANIŞ DEĞİŞTİ, kullanıcı kararı):
 * - ONAYLI kitap: kitaptan kazanılan XP (kalıcı ledger kaydından) OTOMATİK geri alınır. Harcanabilir bakiye yetmezse kitap
 *   SİLİNMEZ (`bookDeleteInsufficientXp`; ayrıntıda bakiye/gerekli/eksik). XP kazandırmamış kitap doğrudan silinir.
 *   Genel ve ilgili haftalık sıralama güncellenir, XP Hareketleri'ne ters kayıt eklenir; rozet, tamamlanmış görev ve
 *   günlük sınır kayıtları korunur. Ayrıntı: `deleteBookRevokingXp`.
 * - BEKLEYEN talep silinmez, `cancelBookSubmission` ile iptal edilir (`bookPendingReview`).
 * - REDDEDİLEN / İPTAL EDİLEN talep listeden kaldırılır (XP/istatistik etkisi yok).
 * - `bookKeys` asla silinmez: silinen kitap yeniden eklenirse XP vermez.
 */
export const deleteBook = userCallable(async (req) => {
  const uid = requireAuth(req);
  const d = obj(req.data);
  const id = bookId(d.bookId);
  return deleteBookRevokingXp(uid, id, { by: 'user' });
});

/** Kullanıcının silme onay penceresi için önizleme (salt okunur): geri alınacak XP, bakiye ve eksik miktar. */
export const previewDeleteBook = userCallable(async (req) => {
  const uid = requireAuth(req);
  const d = obj(req.data);
  const id = bookId(d.bookId);
  const p = await previewBookXpRevoke(uid, id);
  const missing = Math.max(0, p.earned - p.spendableXp);
  return {
    bookId: id,
    status: p.status,
    earned: p.earned,
    spendableXp: p.spendableXp,
    missing,
    canDelete: p.status !== 'pending' && !p.deleted && missing === 0,
  };
});

/**
 * Bekleyen kitap talebini ücretsiz iptal eder. Onay/ret ile eşzamanlı çağrılarda transaction'lar sıralanır:
 * önce onaylanırsa iptal `bookSubmissionClosed` verir (XP/istatistik tutarlı kalır); önce iptal edilirse onay reddedilir.
 * Tekrar çağrı güvenlidir (`alreadyCancelled`).
 */
export const cancelBookSubmission = userCallable(async (req) => {
  const uid = requireAuth(req);
  const d = obj(req.data);
  const id = bookId(d.bookId);
  return db.runTransaction(async (tx) => {
    const ref = userSub(uid, 'books').doc(id);
    const snap = await tx.get(ref);
    if (!snap.exists || snap.data()!.deleted === true) throw appError('not-found', 'bookNotFound');
    const book = snap.data()!;
    const st = bookStatus(book);
    if (st === 'cancelled') return { bookId: id, status: st, alreadyCancelled: true };
    if (st !== 'pending') throw appError('failed-precondition', 'bookSubmissionClosed');
    const pendRef = typeof book.key2 === 'string' ? userSub(uid, 'bookPending').doc(book.key2) : null;
    const pendSnap = pendRef ? await tx.get(pendRef) : null;
    tx.update(ref, { status: 'cancelled', cancelledAt: FieldValue.serverTimestamp() });
    if (pendRef && pendSnap?.exists && pendSnap.data()!.bookId === id) tx.delete(pendRef);
    return { bookId: id, status: 'cancelled', alreadyCancelled: false };
  });
});

/** Onay/ret sonucunun kullanıcı tarafından görüldüğünü işaretler (bildirim noktası). Yalnızca kendi kitapları; XP etkisi yok. */
export const markBookDecisionsSeen = userCallable(async (req) => {
  const uid = requireAuth(req);
  const d = obj(req.data);
  const ids = Array.isArray(d.bookIds) ? d.bookIds.slice(0, 50).map(bookId) : [];
  if (!ids.length) return { updated: 0 };
  const snaps = await db.getAll(...ids.map((id) => userSub(uid, 'books').doc(id)));
  const batch = db.batch();
  let updated = 0;
  for (const s of snaps) {
    if (s.exists && s.data()!.decisionSeen === false) {
      batch.update(s.ref, { decisionSeen: true });
      updated++;
    }
  }
  if (updated) await batch.commit();
  return { updated };
});

/**
 * Yönetici: kitabı silindi olarak işaretler, XP'ye DOKUNMAZ (yönetici silmesinde "XP'yi geri al" seçilmediğinde).
 * Yalnızca onaylı kitaplar (bekleyenler Kitap Onayları'ndan değerlendirilir). İdempotent.
 * [extra]: yalnızca kitap belgesine eklenecek işaret alanları (`deletedBy: 'admin'`).
 */
/**
 * T-4 (2026-11-30): yönetici gerekçesinin KULLANICIYA gösterilen kopyası. Denetim kaydındaki asıl gerekçe değişmez;
 * kullanıcı kopyasında e-posta adresi, web adresi ve 7+ haneli numara (telefon, kimlik no vb.) `[…]` ile gizlenir.
 */
export function userFacingAdminReason(reason: string): string {
  return reason
    .replace(/[^\s@]+@[^\s@]+\.[^\s@]+/g, '[…]')
    .replace(/\b(?:https?:\/\/|www\.)\S+/gi, '[…]')
    .replace(/\+?\d[\d\s().-]{5,}\d/g, (m) => (m.replace(/\D/g, '').length >= 7 ? '[…]' : m))
    .trim();
}

/**
 * T-4: yönetici kitap silmesinin kullanıcı bildirimi — mevcut onay/ret bildirim altyapısıyla AYNI alan (`decisionSeen:
 * false` → Kitaplar sekmesi kırmızı noktası + "Anladım"). Kitap belgesine, silmeyle AYNI yazımda eklenir: başarısız silme
 * bildirim üretmez, tekrar istek (zaten silinmiş) yeni bildirim üretmez. XP alanları gerçek geri alma planından gelir;
 * XP geri alınmadıysa `xpRevoked: false` ve tutarlar 0 (kullanıcıya "XP'n değişmedi" gösterilir).
 */
export function adminDeletionNotice(reason: string, xp: { revokedTotal: number; recovered: number } | null, at: unknown) {
  return {
    decisionSeen: false,
    adminDeletion: {
      reason: userFacingAdminReason(reason),
      at,
      xpRevoked: !!xp && xp.revokedTotal > 0,
      revokedTotal: xp ? xp.revokedTotal : 0,
      recovered: xp ? xp.recovered : 0,
    },
  };
}

export async function softDeleteBook(uid: string, id: string, extra: Record<string, unknown> = {}) {
  return db.runTransaction(async (tx) => {
    const ref = userSub(uid, 'books').doc(id);
    const [snap, uSnap] = await tx.getAll(ref, userRef(uid));
    if (!snap.exists) throw appError('not-found', 'bookNotFound');
    const book = snap.data()!;
    if (book.deleted === true) return { bookId: id, deleted: true, alreadyDeleted: true };
    if (bookStatus(book) !== 'approved') throw appError('failed-precondition', 'adminBookNotApproved');
    const { stats, total } = await readBookStats(tx, uid, uSnap.data());
    const bookStats = applyBookChange(stats, book, { ...book, deleted: true }, BOOK.eligibleMinPages);

    tx.update(ref, { deleted: true, deletedAt: FieldValue.serverTimestamp(), ...extra });
    if (uSnap.exists) tx.set(userRef(uid), userBookPatch(uSnap.data(), bookStats, total), { merge: true });
    return { bookId: id, deleted: true, alreadyDeleted: false, bookStats };
  });
}

// ---------------- Yönetici: kitap silme + XP geri alma (2026-11-28) ----------------

/** Kitabın kalıcı XP kazanım kayıtlarını (ledger, `sourceId` = kitap kimliği) okur. Yazmalardan ÖNCE çağrılmalıdır. */
async function readBookLedger(tx: Transaction, uid: string, id: string) {
  const snap = await tx.get(userSub(uid, 'ledger').where('sourceId', '==', id));
  return snap.docs.map((d) => d.data());
}

/** Kullanıcının bekleyen ödül talebi sayısı (yalnızca yöneticiye uyarı; talepler DEĞİŞTİRİLMEZ). */
async function pendingClaimCount(tx: Transaction, uid: string): Promise<number> {
  return (await tx.get(col.rewardClaims().where('uid', '==', uid).where('status', '==', 'pending'))).size;
}

/**
 * Önizleme (salt okunur): onay penceresinde gösterilecek, SUNUCUNUN hesapladığı XP geri alma planı. Yazma yapmaz.
 * Asıl işlem sırasında aynı hesap transaction içinde güncel verilerle YENİDEN yapılır (önizleme bayatlamış olabilir).
 */
export async function previewBookXpRevoke(uid: string, id: string) {
  return db.runTransaction(async (tx) => {
    const [snap, uSnap] = await tx.getAll(userSub(uid, 'books').doc(id), userRef(uid));
    if (!snap.exists) throw appError('not-found', 'bookNotFound');
    const book = snap.data()!;
    const u = uSnap.data() ?? {};
    const earned = bookEarnedXp(await readBookLedger(tx, uid, id), id);
    const pendingClaims = await pendingClaimCount(tx, uid);
    const plan = planXpRevoke({
      earned,
      spendableXp: Number(u.spendableXp ?? 0),
      totalXp: Number(u.totalXp ?? 0),
      bookWeekXp: null,
      profileWeeklyXp: null,
    });
    return {
      bookId: id,
      title: typeof book.title === 'string' ? book.title : '',
      status: bookStatus(book),
      deleted: book.deleted === true,
      xpRevoked: book.xpRevoked === true,
      earned,
      spendableXp: Number(u.spendableXp ?? 0),
      recoverable: plan.recovered,
      unrecoverable: plan.unrecovered,
      pendingClaims,
    };
  }, { readOnly: true });
}

type DeleteMode = { by: 'user' } | { by: 'admin'; adminUid: string; reason: string; reasonCode?: string | null };

/**
 * Kitap silme + kazanılmış XP'nin geri alınması — TEK atomik transaction (yönetici "XP'yi geri al" ve kullanıcı silmesi).
 * - Miktar kitabın kalıcı ledger kaydından sunucuda belirlenir (istemci miktar GÖNDEREMEZ).
 * - Yönetici: harcanabilir XP negatife düşmez; karşılanamayan kısım sonuçta döner ve denetim kaydına yazılır (borç YOK).
 * - Kullanıcı: bakiye yetmezse HİÇBİR şey yazılmaz, `bookDeleteInsufficientXp` (ayrıntı: balance/required/missing).
 * - Toplam XP (genel sıralama), kitabın haftasının haftalık XP'si ve (aynı haftaysa) herkese açık haftalık XP birlikte güncellenir.
 * - Rozetler, tarihsel sayaçlar (`counters`), görev durumları, günlük sınır kayıtları ve ödül talepleri DEĞİŞMEZ.
 * - Ledger'a ters kayıt eklenir (`revoke:admin` / `revoke:user`; eski kayıt silinmez). İdempotent: kitap zaten silinmişse
 *   hiçbir şey değişmez (eşzamanlı istekler transaction ile sıralanır → tek düşüm).
 */
export async function deleteBookRevokingXp(uid: string, id: string, mode: DeleteMode) {
  return db.runTransaction(async (tx) => {
    const ref = userSub(uid, 'books').doc(id);
    const [snap, uSnap, profSnap] = await tx.getAll(ref, userRef(uid), col.publicProfiles().doc(uid));
    if (!snap.exists) throw appError('not-found', 'bookNotFound');
    const book = snap.data()!;
    if (book.deleted === true) return { bookId: id, deleted: true, alreadyDeleted: true, xpRevoke: null };
    const st = bookStatus(book);
    if (mode.by === 'admin' && st !== 'approved') throw appError('failed-precondition', 'adminBookNotApproved');
    if (st === 'pending') throw appError('failed-precondition', 'bookPendingReview');
    if (st !== 'approved') {
      // Reddedilen / iptal edilen talep: yalnızca listeden kaldırılır (hiç XP/istatistik etkisi olmadı).
      tx.update(ref, { deleted: true, deletedAt: FieldValue.serverTimestamp(), deletedBy: 'user' });
      return { bookId: id, deleted: true, alreadyDeleted: false, xpRevoke: null };
    }
    assertActiveProfile(uSnap);
    const u = uSnap.data()!;

    const earned = bookEarnedXp(await readBookLedger(tx, uid, id), id);
    const pendingClaims = mode.by === 'admin' ? await pendingClaimCount(tx, uid) : 0;
    const bookWeek = weekKeyOfDay(book.dayKey);
    const weekRef = bookWeek ? userSub(uid, 'periods').doc(`w_${bookWeek}`) : null;
    const weekSnap = weekRef ? await tx.get(weekRef) : null;
    const { stats, total } = await readBookStats(tx, uid, u);
    // ---- okumalar bitti ----

    const balance = Math.max(0, Math.trunc(Number(u.spendableXp ?? 0)));
    if (mode.by === 'user' && earned > balance) {
      throw appError('failed-precondition', 'bookDeleteInsufficientXp', undefined, {
        balance,
        required: earned,
        missing: earned - balance,
      });
    }
    const prof = profSnap.exists ? profSnap.data()! : null;
    const profileSameWeek = prof !== null && bookWeek !== null && prof.weekKey === bookWeek;
    const plan: XpRevokePlan = planXpRevoke({
      earned,
      spendableXp: balance,
      totalXp: Number(u.totalXp ?? 0),
      bookWeekXp: weekSnap?.exists ? Number(weekSnap.data()!.xp ?? 0) : null,
      profileWeeklyXp: profileSameWeek ? Number(prof!.weeklyXp ?? 0) : null,
    });
    const xpRevoke = { earned, revokedTotal: plan.revokedTotal, recovered: plan.recovered, unrecovered: plan.unrecovered };
    const ts = FieldValue.serverTimestamp();
    const bookStats = applyBookChange(stats, book, { ...book, deleted: true }, BOOK.eligibleMinPages);

    tx.update(ref, {
      deleted: true,
      deletedAt: ts,
      deletedBy: mode.by,
      xpRevoked: earned > 0,
      xpRevoke,
      // T-4: yönetici silmesinde kullanıcı bildirimi (aynı yazım → silme ↔ bildirim ↔ XP tutarlı).
      ...(mode.by === 'admin' ? adminDeletionNotice(mode.reason, plan, ts) : {}),
    });
    tx.set(
      userRef(uid),
      { ...userBookPatch(u, bookStats, total), spendableXp: plan.spendableXp, totalXp: plan.totalXp },
      { merge: true },
    );
    if (earned > 0) {
      if (weekRef && weekSnap?.exists) tx.update(weekRef, { xp: plan.bookWeekXp, updatedAt: ts });
      if (prof) {
        tx.set(
          col.publicProfiles().doc(uid),
          { totalXp: plan.totalXp, ...(profileSameWeek ? { weeklyXp: plan.profileWeeklyXp } : {}) },
          { merge: true },
        );
      }
      tx.set(userSub(uid, 'ledger').doc(), {
        amount: -plan.revokedTotal,
        spendableDelta: -plan.recovered,
        unrecovered: plan.unrecovered,
        category: 'book',
        reason: `revoke:${mode.by}`,
        sourceId: id,
        affectsTotal: true,
        dayKey: book.dayKey ?? null,
        weekKey: bookWeek,
        createdAt: ts,
      });
    }
    if (mode.by === 'admin') {
      tx.set(col.adminAudit().doc(), {
        adminUid: mode.adminUid,
        action: 'delete_book',
        target: uid,
        bookId: id,
        reason: mode.reason,
        ...(mode.reasonCode ? { reasonCode: mode.reasonCode } : {}),
        xpRevoke: { ...xpRevoke, pendingClaims },
        at: ts,
      });
      return { bookId: id, deleted: true, alreadyDeleted: false, xpRevoke: { ...xpRevoke, pendingClaims } };
    }
    return { bookId: id, deleted: true, alreadyDeleted: false, xpRevoke };
  });
}

/** Yönetici kitap silmesi + XP geri alma (mevcut davranış; ortak `deleteBookRevokingXp`). */
export async function adminDeleteBookRevokingXp(adminUid: string, uid: string, id: string, reason: string, reasonCode: string | null = null) {
  return deleteBookRevokingXp(uid, id, { by: 'admin', adminUid, reason, reasonCode });
}

// ---------------- Yönetici: kitap onayı (2026-11-28) ----------------

/**
 * Bekleyen kitap talebini onaylar veya reddeder — TEK atomik, tekrar güvenli transaction (yalnızca sunucu).
 * Onay: mevcut kitap ekleme ve XP kuralları AYNEN uygulanır (formül, günlük sınır, yinelenen kitap, ≥30 sayfa uygunluk,
 * tarihsel sayaçlar, haftalık görev, rozetler) — XP ve görevler kullanıcının GÖNDERİM gününe/haftasına işlenir
 * (`UserTx` dönem tarihi = `dayKey`). Günlük kitap XP sınırı yalnızca kitap kaynağına aittir (`day.xp.book`); başka XP
 * kaynaklarıyla paylaşılmaz. Aynı gün gönderilen kitapların o güne düşen TOPLAM XP'si onay sırasından bağımsızdır
 * (min(sınır, toplam taban XP)). Geçmiş haftaya işlenen XP güncel haftanın sıralamasını değiştirmez.
 * Ret: XP/istatistik etkisi yok; gerekçe kullanıcıya gösterilir. İkisi de denetim kaydına yazılır.
 * Zaten aynı kararla sonuçlanmışsa hiçbir şey değişmez (`alreadyDecided`); iptal edilmiş/başka karar → `bookSubmissionClosed`.
 */
export async function reviewBookSubmission(
  adminUid: string,
  uid: string,
  id: string,
  decision: 'approve' | 'reject',
  reason: string | null,
  reasonCode: string | null = null,
) {
  return db.runTransaction(async (tx) => {
    const ref = userSub(uid, 'books').doc(id);
    const snap = await tx.get(ref);
    if (!snap.exists) throw appError('not-found', 'bookNotFound');
    const book = snap.data()!;
    const st = bookStatus(book);
    const target = decision === 'approve' ? 'approved' : 'rejected';
    if (st !== 'pending' || book.deleted === true) {
      if (st === target && book.status === target) {
        return { bookId: id, status: st, alreadyDecided: true, xpAwarded: Number(book.xpAwarded ?? 0) };
      }
      throw appError('failed-precondition', 'bookSubmissionClosed');
    }
    const ts = FieldValue.serverTimestamp();
    const pendRef = typeof book.key2 === 'string' ? userSub(uid, 'bookPending').doc(book.key2) : null;

    if (decision === 'reject') {
      const pendSnap = pendRef ? await tx.get(pendRef) : null;
      tx.update(ref, {
        status: 'rejected',
        rejectReason: reason,
        ...(reasonCode ? { rejectReasonCode: reasonCode } : {}),
        reviewedAt: ts,
        reviewedBy: adminUid,
        decisionSeen: false,
      });
      if (pendRef && pendSnap?.exists && pendSnap.data()!.bookId === id) tx.delete(pendRef);
      tx.set(col.adminAudit().doc(), { adminUid, action: 'reject_book', target: uid, bookId: id, reason, ...(reasonCode ? { reasonCode } : {}), at: ts });
      return { bookId: id, status: 'rejected', alreadyDecided: false, xpAwarded: 0 };
    }

    const submitted = dateOfDayKey(book.dayKey) ?? new Date();
    const ctx = await new UserTx(tx, uid, new Date(), submitted).load();
    // D10: aynı kitabın onaylı ve aktif bir kopyası listede varsa (ör. kural öncesi oluşmuş bekleyen talep) onaylanmaz.
    const ownBooks = await tx.get(userSub(uid, 'books'));
    const cT = compactText(String(book.title ?? ''));
    const cA = compactText(String(book.author ?? ''));
    const activeTwin = ownBooks.docs.some((b) => {
      if (b.id === id) return false;
      const x = b.data();
      if (x.deleted === true || bookStatus(x) !== 'approved') return false;
      return (typeof book.key2 === 'string' && x.key2 === book.key2) || (typeof book.key === 'string' && x.key === book.key)
        || (compactText(String(x.title ?? '')) === cT && compactText(String(x.author ?? '')) === cA);
    });
    if (activeTwin) throw appError('already-exists', 'bookAlreadyInList');
    const keyIds = [book.key, book.key2].filter((k): k is string => typeof k === 'string');
    const keySnaps = keyIds.length ? await tx.getAll(...keyIds.map((k) => userSub(uid, 'bookKeys').doc(k))) : [];
    const pendSnap = pendRef ? await tx.get(pendRef) : null;
    const { stats, total } = await readBookStats(tx, uid, ctx.user);
    // ---- okumalar bitti ----

    const pages = Number(book.pages ?? 0);
    const duplicate = book.duplicate === true || keySnaps.some((k) => k.exists);
    const eligible = !duplicate && pages >= BOOK.eligibleMinPages;
    const baseXp = duplicate ? 0 : bookXpForPages(pages);
    const xpAwarded = ctx.grant('book', baseXp, 'book', id);
    if (total !== null) ctx.user.counters.books = Math.max(ctx.user.counters.books, total);
    // D10 (2026-11-28): tarihsel `counters.books` = farklı kitap sayısı; daha önce sayılmış (yinelenen) kitap tekrar
    // sayılmaz. Güncel `bookStats` (aktif liste) silinip yeniden eklenen kitap için bir kez sayılır (önceki kopya silindi).
    if (!duplicate) ctx.user.counters.books += 1;
    if (eligible) {
      ctx.user.counters.eligibleBooks += 1;
      ctx.week.eligibleBooks += 1;
    }
    ctx.settleQuests();
    ctx.refreshBadges();
    const bookStats = applyBookChange(stats, book, { ...book, status: 'approved' }, BOOK.eligibleMinPages);

    tx.update(ref, {
      status: 'approved',
      approvedAt: ts,
      reviewedAt: ts,
      reviewedBy: adminUid,
      xpAwarded,
      eligible,
      duplicate,
      decisionSeen: false,
    });
    // Kalıcı XP geçmişi (v1 + v2 anahtarları): silme veya düzenlemeyle asla kaldırılmaz.
    if (!duplicate) {
      for (const k of keyIds) {
        tx.set(userSub(uid, 'bookKeys').doc(k), { bookId: id, source: 'approve', xpAwarded: xpAwarded > 0, createdAt: ts });
      }
    }
    if (pendRef && pendSnap?.exists && pendSnap.data()!.bookId === id) tx.delete(pendRef);
    ctx.commit();
    tx.set(userRef(uid), { bookStats }, { merge: true });
    tx.set(col.adminAudit().doc(), {
      adminUid, action: 'approve_book', target: uid, bookId: id, xpAwarded, baseXp, duplicate, dayKey: book.dayKey ?? null, at: ts,
    });
    return { bookId: id, status: 'approved', alreadyDecided: false, xpAwarded, baseXp, duplicate, eligible, ...ctx.summary() };
  });
}
