import { FunctionsErrorCode, HttpsError } from 'firebase-functions/v2/https';

/**
 * Sunucu hata sebepleri — TEK KAYNAK (L-Aşama 4).
 *
 * Her HttpsError `details.reason` (kararlı, dil bağımsız kimlik) ve gerekiyorsa `details.params`
 * (tipli değerler) taşır. Hata kodu ve Türkçe `message` DEĞİŞMEDİ: eski istemciler aynı mesajı görür;
 * yeni istemci `reason` ile seçili dildeki metni (ARB) gösterir. Var olan detay anahtarları
 * (`emailNotVerified`, `reauth`, `requestIdConflict`, `expired`) aynen korunur.
 */

/** Doğrulama etiketleri (Türkçe, mesajda kullanılan) → kararlı alan anahtarı. */
export const FIELD_KEYS: Readonly<Record<string, string>> = {
  'Açık rıza': 'consent',
  'Arkadaş': 'friend',
  'Bildirim': 'notification',
  'Cevap': 'answer',
  'Değerlendirme': 'review',
  'Durum': 'status',
  'Düello': 'duel',
  'Erişim gerekçesi': 'accessReason',
  'Faaliyet türü': 'activityType',
  'Görünen ad': 'displayName',
  'Kanıt': 'proof',
  'Kategori': 'category',
  'Kitap adı': 'bookTitle',
  'Kullanıcı': 'user',
  'Kullanıcı adı': 'username',
  'Kullanıcı rolü': 'userRole',
  'Mesafe (km)': 'distanceKm',
  'Metin dili': 'textLanguage',
  'Not': 'note',
  'Okundu': 'read',
  'Oturum': 'session',
  'Sayfa boyutu': 'pageSize',
  'Sayfa sayısı': 'pageCount',
  'Soru sırası': 'questionIndex',
  'Talep': 'claim',
  'Toplu taşıma türü': 'transitMode',
  'Yanıt': 'reply',
  'Yazar adı': 'authorName',
  'Yetki': 'permission',
  'Ödül': 'reward',
  'İstek': 'request',
};

export type ErrorParams = Record<string, string | number>;
type Template = (p: ErrorParams & { label: string }) => string;

/** Sebep → Türkçe mesaj şablonu (sunucunun bugüne kadar gönderdiği metinlerle BİREBİR aynı). */
export const REASONS = {
  // ---- genel / altyapı ----
  internal: () => 'Beklenmeyen bir hata oluştu. Lütfen tekrar deneyin.',
  unauthenticated: () => 'Bu işlem için giriş yapmalısın.',
  adminRequired: () => 'Yönetici yetkisi gerekli.',
  closedTestOnly: () => 'Eko Okur şu anda kapalı testte. Bu hesap test katılımcısı olarak tanımlanmamış.',
  invalidRequest: () => 'Geçersiz istek.',
  invalidRequestId: () => 'Geçersiz istek kimliği.',
  requestIdConflict: () => 'Bu istek kimliği başka bir işlem için zaten kullanılmış. Lütfen tekrar deneyin.',
  // ---- alan doğrulama (params.field = FIELD_KEYS değeri) ----
  fieldRequired: (p) => `${p.label} gerekli.`,
  fieldTooShort: (p) => `${p.label} en az ${p.min} karakter olmalı.`,
  fieldTooLong: (p) => `${p.label} en fazla ${p.max} karakter olabilir.`,
  fieldNotInteger: (p) => `${p.label} tam sayı olmalı.`,
  fieldNotNumber: (p) => `${p.label} sayı olmalı.`,
  fieldOutOfRange: (p) => `${p.label} ${p.min}–${p.max} arasında olmalı.`,
  fieldInvalid: (p) => `${p.label} geçersiz.`,
  // ---- hesap ----
  usernameFormat: () => 'Kullanıcı adı 3–20 karakter; yalnızca küçük harf, rakam ve _ içerebilir.',
  invalidAvatar: () => 'Geçersiz avatar.',
  consentRequired: () => 'KVKK aydınlatma metnini okuduğunu onaylamalısın.',
  termsRequired: () => 'Devam etmek için kullanım koşullarını kabul etmelisin.',
  legalVersionOutdated: () => 'Hukuki metinler güncellendi. Lütfen uygulamayı yenileyip güncel metinleri okuyarak tekrar dene.',
  invalidUserRole: () => 'Geçersiz kullanıcı rolü.',
  profileExists: () => 'Profil zaten oluşturulmuş.',
  usernameTaken: () => 'Bu kullanıcı adı alınmış.',
  usernameInappropriate: () => 'Bu kullanıcı adı uygun değil. Lütfen başka bir kullanıcı adı seç.',
  displayNameInappropriate: () => 'Bu görünen ad uygun değil. Lütfen başka bir ad seç.',
  profileNotFound: () => 'Profil bulunamadı.',
  profileIncomplete: () => 'Profil bulunamadı. Lütfen kaydı tamamla.',
  reauthRequired: () => 'Güvenlik için şifreni yeniden girip tekrar dene.',
  insufficientXp: () => 'Yetersiz XP bakiyesi.',
  // ---- kitaplar ----
  dailyBookLimit: (p) => `Bir günde en fazla ${p.limit} kitap ekleyebilirsin.`,
  invalidBookId: () => 'Geçersiz kitap kimliği.',
  bookNotFound: () => 'Kitap bulunamadı.',
  // 2026-11-28: kitap onay sistemi + kullanıcı silmesinde XP geri alma
  bookAlreadyPending: () => 'Bu kitap için zaten onay bekleyen bir talebin var.',
  bookAlreadyInList: () => 'Bu kitap zaten kitap listende bulunuyor.',
  bookPendingReview: () => 'Bu kitap yönetici onayı bekliyor; bu işlem şimdilik yapılamaz.',
  bookSubmissionClosed: () => 'Bu kitap talebi artık beklemede değil.',
  bookDeleteInsufficientXp: () => 'Bu kitabı silmek için yeterli XP bakiyen yok.',
  // 2026-11-28: quiz/oyun/düello başlatma hız sınırı (teknik kötüye kullanım koruması)
  tooManyStarts: () => 'Çok hızlı yeni oyun başlatıyorsun. Lütfen biraz bekleyip tekrar dene.',
  // ---- çevre ----
  ecoAlreadyLoggedToday: () => 'Bu faaliyeti bugün zaten kaydettin. Yarın tekrar kaydedebilirsin.',
  // ---- arkadaşlık ----
  friendUserNotFound: () => 'Bu kullanıcı adıyla bir kullanıcı bulunamadı.',
  friendSelf: () => 'Kendine arkadaşlık isteği gönderemezsin.',
  friendAlready: () => 'Zaten arkadaşsınız.',
  friendRequestAlreadySent: () => 'Bu kullanıcıya zaten istek gönderdin.',
  friendTooManyPending: () => 'Çok fazla bekleyen isteğin var.',
  friendRequestNotFound: () => 'İstek bulunamadı.',
  friendCannotRespond: () => 'Bu isteği yanıtlayamazsın.',
  friendRequestAnswered: () => 'İstek zaten yanıtlanmış.',
  friendLimitReached: () => 'Arkadaş sınırına ulaştın.',
  // ---- düello ----
  duelNotFound: () => 'Düello bulunamadı.',
  duelSelf: () => 'Kendine düello gönderemezsin.',
  duelFriendsOnly: () => 'Sadece arkadaşlarına düello gönderebilirsin.',
  duelNotEnoughQuestions: () => 'Bu kategoride düello için henüz yeterli soru yok. Lütfen daha sonra tekrar dene.',
  duelAlreadyOpen: () => 'Bu arkadaşınla açık bir düellon zaten var.',
  duelNotYours: () => 'Bu düello sana ait değil.',
  // ---- yarışma ----
  quizNotEnoughQuestions: () => 'Bu kategoride henüz yeterli soru yok. Lütfen daha sonra tekrar dene.',
  quizInvalidAnswers: () => 'Cevap listesi geçersiz.',
  quizSessionNotFound: () => 'Yarışma oturumu bulunamadı.',
  quizSessionClosed: () => 'Bu yarışma oturumu kapanmış.',
  // ---- oyun ----
  gameInvalidData: () => 'Oyun verisi geçersiz.',
  gameSessionNotFound: () => 'Oyun oturumu bulunamadı.',
  // ---- market ----
  emailNotVerified: () => 'Ödül talebi için önce e-posta adresini doğrulamalısın.',
  rewardUnavailable: () => 'Bu ödül şu anda mevcut değil.',
  rewardInvalidPrice: () => 'Ödül fiyatı geçersiz.',
  rewardOutOfStock: () => 'Bu ödülün stoğu tükendi.',
  accountTooNew: (p) => `Ödül talebi için hesabın en az ${p.days} günlük olmalı.`,
  claimsPending: () => 'Bekleyen talepler sonuçlanmadan yeni talep oluşturamazsın.',
  claimAlreadyPending: () => 'Bu ödül için zaten bekleyen bir talebin var.',
  // ---- engelleme / şikâyet (2026-11-28) ----
  socialBlocked: () => 'Bu kullanıcıyla şu anda etkileşim kurulamıyor.',
  blockSelf: () => 'Kendini engelleyemezsin.',
  reportSelf: () => 'Kendini şikâyet edemezsin.',
  reportLimit: () => 'Bugün çok fazla şikâyet gönderdin. Lütfen daha sonra tekrar dene.',
  // ---- yönetici paneli (panel Türkçe kalır; sebepler tutarlılık için) ----
  adminUserNotFound: () => 'Kullanıcı bulunamadı.',
  adminInvalidProofPath: () => 'Kanıt dosya yolu geçersiz.',
  adminInvalidProofFile: () => "Kanıt dosyası geçersiz (yalnızca 5 MB'tan küçük JPG, PNG veya PDF).",
  adminClaimNotFound: () => 'Talep bulunamadı.',
  adminClaimNotPending: () => 'Yalnızca bekleyen talepler güncellenebilir.',
  adminInvalidNotificationList: () => 'Bildirim listesi geçersiz.',
  adminSelfRevoke: () => 'Kendi yönetici yetkini kaldıramazsın.',
  adminCannotDeleteAdmin: () => 'Yönetici hesapları panelden silinemez. Önce yönetici yetkisini kaldırın.',
  adminCannotDeleteSelf: () => 'Kendi hesabını panelden silemezsin.',
  adminReportNotFound: () => 'Şikâyet bulunamadı.',
  adminBookNotApproved: () => 'Yalnızca onaylanmış kitaplar bu işlemle silinebilir; bekleyen kitaplar Kitap Onayları bölümünden değerlendirilir.',
} satisfies Record<string, Template>;

export type Reason = keyof typeof REASONS;
export const REASON_IDS = Object.keys(REASONS) as Reason[];

/**
 * Sebep kodlu HttpsError üretir. [extra] var olan geriye uyumlu detay anahtarları içindir
 * (ör. `{ emailNotVerified: true }`); `reason`/`params` ile çakışmaz.
 */
export function appError(
  code: FunctionsErrorCode,
  reason: Reason,
  params?: ErrorParams,
  extra?: Record<string, unknown>,
): HttpsError {
  const message = (REASONS[reason] as Template)({ label: '', ...(params ?? {}) });
  return new HttpsError(code, message, { ...(extra ?? {}), reason, ...(params ? { params } : {}) });
}

/** Alan doğrulama hatası: Türkçe mesajda etiket, detayda kararlı alan anahtarı. */
export function fieldError(reason: Reason, label: string, params: ErrorParams = {}): HttpsError {
  const field = FIELD_KEYS[label] ?? 'unknown';
  const message = (REASONS[reason] as Template)({ ...params, label });
  return new HttpsError('invalid-argument', message, { reason, params: { field, ...params } });
}
