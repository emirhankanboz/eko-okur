/**
 * K10 (2026-12-03, Seçenek A onaylandı): hesap silindiğinde YÖNETİCİ DENETİM KAYITLARINDAN gereksiz kişisel verilerin
 * GERÇEKTEN kaldırılması + yapılandırılmış gerekçe kategorileri.
 *
 * Yapılandırılmış gerekçe: uygun eylemlerde `reasonCode` (sabit kategori) + gerektiğinde kısa serbest açıklama
 * (`reason`). Kategori hesap silmede KORUNUR; kişisel veri içerebilen serbest açıklama KALDIRILIR. Eski kayıtlarda kategori
 * yoksa gerçek dışı kategori ÜRETİLMEZ: redaksiyonda `reasonCode: null` (= "yapılandırılmış gerekçe kaydedilmemiş") yazılır.
 * Mevcut şikâyet nedenleri (`REPORT_REASONS`) ile aynı anlamdaki kodlar aynı adla kullanılır (çoğaltılmaz).
 *
 * Redaksiyon (iz bırakan, ek-yalnızca belgeleme):
 *  - Silinen kullanıcıya bağlı her `adminAudit` kaydı ayrı, küçük bir TRANSACTION'da güncellenir (2 yazma; Firestore
 *    transaction sınırlarından uzak) ve AYNI transaction'da `adminAuditRedactions/{auditId}` kaydı `create` edilir. Redaksiyon
 *    kaydı yalnızca HANGİ alanların kaldırıldığını, kategorinin korunduğunu, tetikleyiciyi ve zamanı içerir — eski değerler
 *    KOPYALANMAZ ve LOGLANMAZ. Asıl kayıt `redacted: true` + `redactedAt` taşır (değişiklik görünür ve belgelidir).
 *  - Korunur: `adminUid` (işlemi yapan yönetici), `action`, `at`, `reasonCode`, işlemin denetimi için gerekli ve orantılı
 *    teknik alanlar (ör. `resolution`, `xpRevoke` sayıları, `xpAwarded`, kanıt yolu — sunucu üretir, kişisel veri içermez).
 *  - Kaldırılır/azaltılır: `target` silinen kullanıcının uid'si veya uid içeren şikâyet kimliği ise rastgele TAKMA KİMLİK
 *    (`deleted_…`; tek silme çalıştırmasında aynı) — bu ANONİMLEŞTİRME DEĞİLDİR; serbest metin `reason`, `note`;
 *    kullanıcıya bağlanan `bookId`, `claimId`. Ödül talebini hedefleyen kayıtlarda `target` (talep kimliği; talep zaten
 *    kimlikten arındırılmış 2 yıllık işlem kaydıdır) korunur, serbest `note` kaldırılır.
 *  - İdempotent ve sürdürülebilir: redaksiyon kaydı varsa atlanır; `target == uid` sorgusu sayfalanarak (200) boşalana dek
 *    tekrarlanır (redakte edilen kayıt artık eşleşmez) → yarım kalan işlem tekrar çalıştırılınca kaldığı yerden sürer.
 *    Eş zamanlı iki silme: `create` çakışması transaction'ı yeniden dener, ikinci tur kaydı "zaten redakte" görür.
 *  - Yasal saklama kilidi (`legalHolds/{uid}`, `active !== false`): redaksiyon ERTELENİR; yalnızca ileride bulmak için gereken
 *    talep/şikâyet kimlikleri AYNI kilit belgesine (`deferredRedaction`) yazılır (yeni kişisel veri kopyası oluşmaz; belge
 *    zaten bu kullanıcıya aittir ve istemciye kapalıdır). Kilit `active: false` yapıldıktan sonra
 *    `completeDeferredRedaction(uid)` işlemi tamamlar ve kilit belgesini siler.
 *  - İşlem sonunda `destructionLog`'a sayısal özet yazılır (kişi bilgisi yok).
 */
import { randomBytes } from 'node:crypto';
import { FieldValue } from 'firebase-admin/firestore';
import { appError } from './errors';
import { col, db } from './firebase';
import { DestructionActor, recordDestruction } from './destruction';
import { AUDIT_REDACTIONS_COLLECTION, LEGAL_HOLDS_COLLECTION } from './retention';

/** Eylem başına yapılandırılmış gerekçe kategorileri. */
export const ADMIN_REASON_CODES = {
  delete_user: ['userRequest', 'inappropriateName', 'harassment', 'cheating', 'repeatedViolations', 'other'],
  delete_book: ['fakeRecord', 'duplicateRecord', 'invalidInfo', 'inappropriateContent', 'other'],
  reject_book: ['fakeRecord', 'duplicateRecord', 'invalidInfo', 'inappropriateContent', 'other'],
  view_email: ['rewardDelivery', 'accountDeletionNotice', 'bookDeletionNotice', 'supportRequest', 'legalRequest', 'other'],
} as const;
export type ReasonAction = keyof typeof ADMIN_REASON_CODES;

/**
 * İsteğe bağlı `reasonCode` doğrulaması: gönderilmediyse null (eski panel — kategori UYDURULMAZ); gönderildiyse eyleme ait
 * listede olmalı.
 */
export function parseReasonCode(action: ReasonAction, v: unknown): string | null {
  if (v === undefined || v === null || v === '') return null;
  if (typeof v !== 'string' || !(ADMIN_REASON_CODES[action] as readonly string[]).includes(v))
    throw appError('invalid-argument', 'invalidRequest');
  return v;
}

/**
 * Serbest açıklama gerekli mi? Kategori yoksa (eski panel) veya `other` ise EVET (önceki davranış korunur); diğer
 * kategorilerde isteğe bağlı.
 */
export function freeTextRequired(reasonCode: string | null): boolean {
  return reasonCode === null || reasonCode === 'other';
}

/** Kişisel veri içerebilen serbest metin alanları. */
export const FREE_TEXT_FIELDS = ['reason', 'note'] as const;
/** Kullanıcıya bağlanan ve silinen kullanıcı için gereksiz kalan bağlantı alanları. */
export const LINK_FIELDS = ['bookId', 'claimId'] as const;

export interface RedactionPlan {
  /** Asıl kayda uygulanacak güncelleme. */
  patch: Record<string, unknown>;
  /** Redaksiyon kaydı (eski değer YOK). */
  record: Record<string, unknown>;
  redactedFields: string[];
}

/**
 * SAF: tek bir denetim kaydı için redaksiyon planı. [subjectIds]: silinen kullanıcının uid'si ve uid içeren şikâyet
 * kimlikleri (hedefi takma kimlikle değiştirilir). [claimIds]: kullanıcının ödül talepleri (hedef korunur, not kaldırılır).
 * Kayıt bu kullanıcıyla ilgisizse null.
 */
export function planAuditRedaction(
  audit: Record<string, unknown>,
  opts: { subjectIds: ReadonlySet<string>; claimIds: ReadonlySet<string>; pseudonym: string; trigger: string; at: unknown },
): RedactionPlan | null {
  if (audit.redacted === true) return null;
  const target = typeof audit.target === 'string' ? audit.target : null;
  const subject = target !== null && opts.subjectIds.has(target);
  const claim = target !== null && opts.claimIds.has(target);
  const linkedClaim = typeof audit.claimId === 'string' && opts.claimIds.has(audit.claimId);
  if (!subject && !claim && !linkedClaim) return null;
  const patch: Record<string, unknown> = {};
  const redactedFields: string[] = [];
  if (subject) {
    patch.target = opts.pseudonym;
    redactedFields.push('target');
  }
  for (const f of FREE_TEXT_FIELDS)
    if (f in audit) {
      patch[f] = FieldValue.delete();
      redactedFields.push(f);
    }
  if (subject || linkedClaim)
    for (const f of LINK_FIELDS)
      if (f in audit && !(claim && f === 'claimId')) {
        patch[f] = FieldValue.delete();
        redactedFields.push(f);
      }
  const reasonCode = typeof audit.reasonCode === 'string' ? audit.reasonCode : null;
  patch.reasonCode = reasonCode;
  patch.redacted = true;
  patch.redactedAt = opts.at;
  return {
    patch,
    redactedFields,
    record: {
      action: typeof audit.action === 'string' ? audit.action : null,
      redactedFields,
      pseudonymised: subject,
      reasonCode,
      reasonCodeRecorded: reasonCode !== null,
      trigger: opts.trigger,
      at: opts.at,
    },
  };
}

const PAGE = 200;

/** Silme çalıştırması için takma kimlik (uid'den türetilmez). */
export function auditPseudonym(): string {
  return 'deleted_' + randomBytes(12).toString('hex');
}

async function redactOne(auditId: string, opts: Parameters<typeof planAuditRedaction>[1]): Promise<boolean> {
  return db.runTransaction(async (tx) => {
    const ref = col.adminAudit().doc(auditId);
    const redRef = db.collection(AUDIT_REDACTIONS_COLLECTION).doc(auditId);
    const [snap, red] = await Promise.all([tx.get(ref), tx.get(redRef)]);
    if (!snap.exists || red.exists) return false;
    const plan = planAuditRedaction(snap.data()!, opts);
    if (!plan) return false;
    tx.update(ref, plan.patch);
    tx.create(redRef, { auditId, ...plan.record });
    return true;
  });
}

export interface RedactionInput {
  uid: string;
  /** Kullanıcının ödül talebi kimlikleri (talep kaydı anonimleştirilmeden ÖNCE toplanır). */
  claimIds: string[];
  /** Kullanıcıyı içeren şikâyet belgelerinin ESKİ kimlikleri (`{şikâyetEden}_{şikâyetEdilen}`). */
  reportIds: string[];
  actor: DestructionActor;
}

/** Kilit etkin mi? (`active: false` → kaldırılmış, ertelenmiş işlem tamamlanabilir) */
export function holdActive(data: Record<string, unknown> | undefined): boolean {
  return data !== undefined && data.active !== false;
}

/**
 * Silinen kullanıcıya bağlı denetim kayıtlarını redakte eder (veya yasal kilitte erteler). Hesap silme akışında
 * çağrılır; yeniden çalıştırılabilir.
 */
export async function redactAuditForDeletedUser(
  input: RedactionInput,
  trigger: 'accountDeletion' | 'deferredAfterHoldRelease' = 'accountDeletion',
): Promise<{ redacted: number; deferred: boolean }> {
  const holdRef = db.collection(LEGAL_HOLDS_COLLECTION).doc(input.uid);
  const hold = await holdRef.get();
  if (holdActive(hold.exists ? hold.data() : undefined)) {
    await holdRef.set(
      {
        deferredRedaction: {
          pending: true,
          ...(input.claimIds.length ? { claimIds: FieldValue.arrayUnion(...input.claimIds) } : {}),
          ...(input.reportIds.length ? { reportIds: FieldValue.arrayUnion(...input.reportIds) } : {}),
          requestedAt: FieldValue.serverTimestamp(),
        },
      },
      { merge: true },
    );
    await recordDestruction({ category: 'adminAuditRedaction', method: 'redaction', count: 0, actor: input.actor, result: 'deferredLegalHold' });
    return { redacted: 0, deferred: true };
  }
  const opts = {
    subjectIds: new Set([input.uid, ...input.reportIds]),
    claimIds: new Set(input.claimIds),
    pseudonym: auditPseudonym(),
    trigger,
    at: FieldValue.serverTimestamp(),
  };
  let redacted = 0;
  // 1) Hedefi kullanıcı olan kayıtlar — redakte edilen artık eşleşmez; sayfa boşalana dek.
  for (;;) {
    const page = await col.adminAudit().where('target', '==', input.uid).limit(PAGE).get();
    if (page.empty) break;
    let progressed = 0;
    for (const d of page.docs) if (await redactOne(d.id, opts)) progressed++;
    redacted += progressed;
    if (progressed === 0) break; // kalanlar redaksiyon kaydı olan (eş zamanlı) kayıtlar — sonsuz döngü yok
  }
  // 2) Talep/şikâyet kimliğini hedefleyen veya talep kimliği taşıyan kayıtlar (30'luk parçalar).
  const ids = [...new Set([...input.claimIds, ...input.reportIds])];
  for (let i = 0; i < ids.length; i += 30) {
    const chunk = ids.slice(i, i + 30);
    const [byTarget, byClaim] = await Promise.all([
      col.adminAudit().where('target', 'in', chunk).get(),
      col.adminAudit().where('claimId', 'in', chunk).get(),
    ]);
    const seen = new Set<string>();
    for (const d of [...byTarget.docs, ...byClaim.docs]) {
      if (seen.has(d.id) || d.data().redacted === true) continue;
      seen.add(d.id);
      if (await redactOne(d.id, opts)) redacted++;
    }
  }
  await recordDestruction({ category: 'adminAuditRedaction', method: 'redaction', count: redacted, actor: input.actor, result: 'completed' });
  return { redacted, deferred: false };
}

/**
 * Yasal kilit KALDIRILDIKTAN sonra (kilit belgesinde `active: false`) ertelenmiş redaksiyonu tamamlar ve kilit belgesini
 * siler. Kilit hâlâ etkinse `failed-precondition`. Yönetici prosedürüyle (Admin SDK) çağrılır; yeni panel sayfası YOK.
 */
export async function completeDeferredRedaction(uid: string, actor: DestructionActor): Promise<{ redacted: number }> {
  const holdRef = db.collection(LEGAL_HOLDS_COLLECTION).doc(uid);
  const hold = await holdRef.get();
  if (!hold.exists) return { redacted: 0 };
  const data = hold.data()!;
  if (holdActive(data)) throw appError('failed-precondition', 'invalidRequest');
  const dr = (data.deferredRedaction ?? {}) as { claimIds?: unknown; reportIds?: unknown };
  const arr = (v: unknown) => (Array.isArray(v) ? v.filter((x): x is string => typeof x === 'string') : []);
  const r = await redactAuditForDeletedUser({ uid, claimIds: arr(dr.claimIds), reportIds: arr(dr.reportIds), actor }, 'deferredAfterHoldRelease');
  await holdRef.delete();
  return { redacted: r.redacted };
}
