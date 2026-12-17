/**
 * T-3 (2026-11-30) + Aşama 2.5 teknik paketi (2026-12-03): veri saklama süresi ALTYAPISI — OTOMATİK SİLME ETKİN DEĞİL.
 * TTL politikası, zamanlanmış görev, otomatik/periyodik silme ve mevcut belgelere toplu alan yazımı (migration) YOKTUR.
 * Bu modül yalnızca (1) taslak süre tablosunu, (2) bir kaydın silinebileceği tarihi hesaplayan SAF fonksiyonu ve
 * (3) salt okunur dry-run aracının (`scripts/retention-dry-run.ts`) ve yalnızca izole testte çağrılan temizleme
 * işlevlerinin (`retentionPurge.ts`) kurallarını tanımlar.
 *
 * Süreler kullanıcının onayladığı TASLAK sürelerdir (docs/legal/VERI_SAKLAMA_VE_IMHA_POLITIKASI.md); `legalReview: true`
 * olanlar hukukçu onayı olmadan KESİN sayılmaz. `RETENTION_WRITE_ENABLED = false` iken hiçbir yeni belgeye saklama alanı
 * yazılmaz (geçici oturumların ayrı D3 altyapısı `lib/ttl.ts` de varsayılan KAPALI).
 *
 * Süre hesabı: gün cinsinden kurallar (30 gün) sabit 86 400 000 ms × gün; YIL cinsinden kurallar (1/2/3 yıl) "365/730"
 * gün yaklaşımıyla DEĞİL, UTC TAKVİM yılı eklenerek hesaplanır (ör. 2027-02-28 + 1 yıl = 2028-02-28; artık gün 29 Şubat
 * + 1 yıl = 1 Mart). Böylece süre hiçbir zaman takvim yılından KISA olmaz (365 gün artık yılı kapsayan aralıkta 1 gün
 * eksik kalırdı). `days` alanı yalnızca gösterim/karşılaştırma içindir (yıl × 365).
 *
 * Güvenlik kuralları:
 *  - Hesap ömrü boyunca tutulan veriler (profil, kitaplar, XP geçmişi/ledger, bookKeys, dönemler, arkadaşlık, TEKRAR-İSTEK
 *    kayıtları `users/{uid}/requests`) bu tabloda süreli DEĞİLDİR; yalnızca hesap silinince silinir (`ACCOUNT_LIFETIME`).
 *    XP, kitap tekrar engeli, ödül bütünlüğü ve tekrar-istek mekanizmaları bu altyapıdan etkilenmez (K18: kesin karar).
 *  - Oturumlar yalnızca TAMAMLANMIŞ (completed/rejected/expired) olduğunda süre alır; `active` oturuma ASLA tarih atanmaz.
 *  - Bekleyen ödül talebi ve açık (incelenmemiş) şikâyet süre ALMAZ.
 *  - Yasal saklama kilidi (`legalHolds/{uid}` — itiraz/uyuşmazlık) olan kullanıcının kayıtları hiçbir koşulda silinebilir
 *    sayılmaz. Kilit koleksiyonu istemciye kapalıdır (kural eşleşmesi yok → varsayılan red); yalnızca Admin SDK yazar.
 *  - Kişisel veri silme/imha kayıtları (hesap silme denetimi, `adminAuditAnnotations`, `adminAuditRedactions`,
 *    `destructionLog`) GENEL denetim kayıtlarından AYRI tutulur: 3 yıl (hukukçu doğrulaması gerekli). Genel denetim
 *    temizliği bu koleksiyonlara DOKUNMAZ (farklı koleksiyon) ve `delete_user` eylemini genel kurala sokmaz.
 *  - Başlangıç zamanı bulunmayan (eski) kayıtlara tarih UYDURULMAZ: silinebilir sayılmaz, dry-run'da "inceleme gerekli".
 */

/** Saklama alanı yazımı KAPALI (TTL/otomatik silme yok). Açmak ayrı karar + gerçek Firebase'de TTL politikası ister. */
export const RETENTION_WRITE_ENABLED = false;
/** Saklama alanının adı (TTL politikası oluşturulursa bu alan kullanılır; D3 ile aynı ad). */
export const RETENTION_FIELD = 'deleteAt';
/** Yasal saklama kilitleri (itiraz / hukuki uyuşmazlık): `legalHolds/{uid}`. */
export const LEGAL_HOLDS_COLLECTION = 'legalHolds';
/** Denetim kaydı redaksiyon kayıtları (K10) — imha kaydı sayılır (3 yıl). */
export const AUDIT_REDACTIONS_COLLECTION = 'adminAuditRedactions';
/** Kişisel veri imha işlem kayıtları (K14) — 3 yıl. */
export const DESTRUCTION_LOG_COLLECTION = 'destructionLog';

/** Hesap ömrü boyunca saklanan (süresiz) koleksiyonlar — süre tablosunda BULUNMAZ (birim test denetler). */
export const ACCOUNT_LIFETIME = ['users', 'books', 'ledger', 'bookKeys', 'periods', 'friends', 'requests', 'publicProfiles', 'usernames'] as const;

export type RetentionKind =
  | 'quizSession'
  | 'gameSession'
  | 'userReport'
  | 'adminAudit'
  | 'deletionRecord'
  | 'auditRedaction'
  | 'destructionLog'
  | 'rewardClaim'
  | 'deletedDuelSession'
  | 'deletedDuelCard';

export interface RetentionRule {
  collection: string;
  /** true → koleksiyon grubu (ör. `users/{uid}/duels`). */
  collectionGroup?: boolean;
  /** Nominal gün (yıl kurallarında yıl × 365; gösterim içindir). */
  days: number;
  /** Varsa süre UTC takvim yılı eklenerek hesaplanır (days yerine). */
  years?: number;
  /** Sürenin başladığı zaman alanı (yoksa kayıt silinebilir SAYILMAZ). */
  startField: string;
  /** Başlangıç alanı yoksa kullanılacak ikinci GÜVENİLİR alan (ör. süre dolumuyla kapanan quiz: `expiredAt`). */
  fallbackStartField?: string;
  /** Yalnızca bu durumdaki kayıtlar süre alır (ör. tamamlanmış oturum). Boş = tüm kayıtlar. */
  eligibleStatuses?: readonly string[];
  /** Bu durumdaki kayıtlar süre ALMAZ (ör. incelenmemiş şikâyet). */
  ineligibleStatuses?: readonly string[];
  /** Yalnızca bu alan `true` olan kayıtlar kapsamdadır (ör. silinmiş katılımcılı düello). */
  requiredFlag?: string;
  /** Hukukçu onayı olmadan kesin değil. */
  legalReview: boolean;
  note: string;
}

export const RETENTION_RULES: Readonly<Record<RetentionKind, RetentionRule>> = {
  quizSession: {
    collection: 'quizSessions',
    days: 30,
    startField: 'completedAt',
    fallbackStartField: 'expiredAt',
    eligibleStatuses: ['completed', 'expired'],
    legalReview: false,
    note: 'Tamamlanmış veya süresi dolup kapatılmış (sessionExpiry.ts) bilgi yarışması oturumu; XP ledger ve dönem kayıtlarından bağımsız.',
  },
  gameSession: {
    collection: 'gameSessions',
    days: 30,
    startField: 'completedAt',
    eligibleStatuses: ['completed', 'rejected'],
    legalReview: false,
    note: 'Tamamlanmış/reddedilmiş Atık Avcısı oturumu.',
  },
  userReport: {
    collection: 'userReports',
    days: 365,
    years: 1,
    startField: 'createdAt',
    ineligibleStatuses: ['open'],
    legalReview: true,
    note: 'Şikâyet kaydı (oluşturulduğu tarihten 1 yıl, taslak). İncelenmemiş (open) şikâyet süre almaz; hesap silmede taşınan kayıtta createdAt korunur.',
  },
  adminAudit: {
    collection: 'adminAudit',
    days: 365,
    years: 1,
    startField: 'at',
    legalReview: true,
    note: 'GENEL yönetici denetim kaydı (1 yıl, taslak). Hesap silme kayıtları (delete_user) hariç (deletionRecord politikası).',
  },
  deletionRecord: {
    collection: 'adminAuditAnnotations',
    days: 3 * 365,
    years: 3,
    startField: 'at',
    legalReview: true,
    note: 'Kişisel veri silme/imha kayıtları — ayrı politika, 3 yıl (hukukçu doğrulaması gerekli).',
  },
  auditRedaction: {
    collection: AUDIT_REDACTIONS_COLLECTION,
    days: 3 * 365,
    years: 3,
    startField: 'at',
    legalReview: true,
    note: 'Denetim kaydı redaksiyon kayıtları (K10) — imha kaydı sayılır, 3 yıl. Eski kişisel değerleri İÇERMEZ.',
  },
  destructionLog: {
    collection: DESTRUCTION_LOG_COLLECTION,
    days: 3 * 365,
    years: 3,
    startField: 'at',
    legalReview: true,
    note: 'İmha işlem kayıtları (K14) — 3 yıl. Silinen verinin kendisini İÇERMEZ.',
  },
  rewardClaim: {
    collection: 'rewardClaims',
    days: 2 * 365,
    years: 2,
    startField: 'resolvedAt',
    fallbackStartField: 'handledAt',
    eligibleStatuses: ['completed', 'rejected', 'cancelled'],
    legalReview: true,
    note:
      'Ödül işlem kaydı (talebin SONUÇLANDIĞI tarihten 2 yıl, taslak; 2026-12-03 kararı). resolvedAt yalnızca bekleyen → sonuç geçişinde bir kez yazılır; ' +
      'eski kayıtlarda yönetici sonucunda bir kez yazılan handledAt kullanılır; ikisi de yoksa (ör. eski hesap silme iptali) silinebilir sayılmaz. ' +
      'Vergi/ticaret mevzuatı daha uzun süre gerektirebilir; bekleyen talep süre almaz.',
  },
  deletedDuelSession: {
    collection: 'duelSessions',
    days: 365,
    years: 1,
    startField: 'participantDeletedAtMs',
    requiredFlag: 'participantDeleted',
    legalReview: true,
    note: 'Silinen kullanıcının takma kimlikli ortak düello kaydı (K11): hesabın silindiği tarihten en fazla 1 yıl. Tarihsiz eski kayıt: inceleme gerekli.',
  },
  deletedDuelCard: {
    collection: 'duels',
    collectionGroup: true,
    days: 365,
    years: 1,
    startField: 'opponentDeletedAtMs',
    requiredFlag: 'opponentDeleted',
    legalReview: true,
    note: 'Rakibin geçmişindeki "Silinmiş kullanıcı" kartı (K11): en fazla 1 yıl. Rakibin istatistik/XP/rozetleri ayrı belgelerdedir, etkilenmez.',
  },
};

/** Hesap silme denetim eylemleri: genel denetimden ayrı (3 yıl) değerlendirilir. */
export const DELETION_AUDIT_ACTIONS: readonly string[] = ['delete_user'];

/** Firestore dışı (gerçek Firebase aşaması, T-6) ve destek kutusu (Gmail, elle prosedür): yalnızca belgelenir. */
export const OUT_OF_FIRESTORE_RETENTION = { securityLogsDays: 90, productionBackupsDays: 30 } as const;
export const MANUAL_RETENTION = {
  /** Destek yazışmaları, hesap silme talepleri, itirazlar: sonuçlanmadan itibaren 1 yıl (Gmail, elle). */
  supportCorrespondenceYears: 1,
  /** Teslimat bilgileri: teslimat TAMAMLANDIĞINDA veya talep KAPANDIĞINDA (iptal/teslim edilemedi) 30 gün (Gmail, elle). */
  deliveryDataDays: 30,
  /** Periyodik imha kontrolü: aylık (görev ETKİN DEĞİL; elle prosedür). */
  periodicReview: 'monthly',
} as const;

export interface RetentionInput {
  status?: unknown;
  /** Başlangıç alanının değeri (ms); yoksa null. */
  startMs: number | null;
  /** Kayıt sahibi yasal saklama kilidi altında mı? */
  onHold?: boolean;
  /** Genel denetim kaydında eylem (hesap silme kayıtları ayrı politikaya gider). */
  action?: unknown;
  /** `requiredFlag` alanının değeri. */
  flag?: unknown;
}

/** UTC takvim yılı ekler (29 Şubat → 1 Mart; ay sonu taşmaları ileri gider, süre hiçbir zaman kısalmaz). */
export function addUtcYears(ms: number, years: number): number {
  const d = new Date(ms);
  const target = new Date(Date.UTC(d.getUTCFullYear() + years, d.getUTCMonth(), d.getUTCDate(), d.getUTCHours(), d.getUTCMinutes(), d.getUTCSeconds(), d.getUTCMilliseconds()));
  return target.getTime();
}

/**
 * SAF: kaydın silinebileceği an (ms) — silinebilir değilse null. Aktif/bekleyen kayıt, başlangıç zamanı olmayan kayıt,
 * yasal kilit ve hesap silme denetim kaydı (genel denetim kuralıyla) için HER ZAMAN null.
 */
export function retentionDeleteAtMs(kind: RetentionKind, x: RetentionInput): number | null {
  const rule = RETENTION_RULES[kind];
  if (x.onHold) return null;
  if (x.startMs === null || !Number.isFinite(x.startMs)) return null;
  if (rule.requiredFlag && x.flag !== true) return null;
  if (rule.eligibleStatuses && !rule.eligibleStatuses.includes(String(x.status))) return null;
  if (rule.ineligibleStatuses && rule.ineligibleStatuses.includes(String(x.status))) return null;
  if (kind === 'adminAudit' && DELETION_AUDIT_ACTIONS.includes(String(x.action))) return null;
  return rule.years ? addUtcYears(x.startMs, rule.years) : x.startMs + rule.days * 86_400_000;
}

/**
 * Yeni belgeye yazılacak saklama alanı. `RETENTION_WRITE_ENABLED = false` iken HER ZAMAN boş nesne (hiçbir alan yazılmaz).
 * `enabled` yalnızca birim testte davranışı doğrulamak için verilir.
 */
export function retentionField(kind: RetentionKind, x: RetentionInput, enabled = RETENTION_WRITE_ENABLED): Record<string, number> {
  if (!enabled) return {};
  const at = retentionDeleteAtMs(kind, x);
  return at === null ? {} : { [RETENTION_FIELD]: at };
}
