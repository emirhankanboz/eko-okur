/**
 * T-1 / T-2 (2026-11-30): hukuki metin sürüm yönetimi ve kabul/rıza GEÇMİŞİ.
 *
 * Üç belge BİRBİRİNDEN AYRIDIR ve aynı hukuki işlem sayılmaz:
 *  - `kvkkNotice`      : KVKK aydınlatma metni → "bilgilendirildim" (onay/rıza DEĞİL; zorunlu bilgilendirme).
 *  - `terms`           : kullanım koşulları → sözleşme kabulü (zorunlu; YALNIZCA bir sürüm yürürlükteyse).
 *  - `explicitConsent` : isteğe bağlı açık rıza → verilmemesi temel özellikleri ENGELLEMEZ; her an geri alınabilir.
 *
 * Kayıt modeli:
 *  - `users/{uid}.consents` = GÜNCEL DURUM (mevcut alanlar aynen korunur; eski kayıtlar değiştirilmez/tahmin edilmez).
 *    Yeni alanlar yalnızca YENİ olaylarda yazılır: `termsVersion`, `termsAcceptedAt`, `termsLanguage`,
 *    `explicitConsentWithdrawnAt`, `kvkkNoticeReacknowledgedAt`.
 *  - `users/{uid}/legalEvents/{otomatik}` = EKLEME-YALNIZCA GEÇMİŞ. Yalnızca Functions yazar (`create`); güncelleme/silme
 *    kodu yoktur. Güvenlik kuralı: `users/{uid}/{sub}` istemci yazımına kapalı, sahibin okuma listesinde değil (yalnızca
 *    yönetici okur) → KURAL DEĞİŞİKLİĞİ GEREKMEDİ. Hesap silinince profil ile birlikte silinir (saklama: hukukçu sorusu).
 *    Geçmişe dönük olay YAZILMAZ: mevcut 5 hesabın geçmişi bu altyapıdan önceki tek `consents` kaydıdır.
 *
 * Yürürlük: aşağıdaki `ACTIVE_LEGAL` tek doğru kaynaktır. Kullanım koşulları hukukçu onayı almadığı için `terms: null`
 * (YÜRÜRLÜKTE DEĞİL) → kayıtta koşul kabulü İSTENMEZ ve YAZILMAZ. Etkinleştirme ayrı onayla: sürüm kimliği + yürürlük
 * tarihi yazılır, istemcideki `legal_versions.dart` birlikte güncellenir (tutarlılık testleri iki tarafı karşılaştırır),
 * T-9 yayın kontrolü (`scripts/legal-release-check.js`) bilgileri doğrular.
 */
import { FieldValue } from 'firebase-admin/firestore';
import { db } from './firebase';
import { EXPLICIT_CONSENT_VERSION, KVKK_NOTICE_VERSION } from '../config';
import { appError } from './errors';
import { userSub } from './firebase';
import { LegalTextLanguage, parseLegalLanguage } from './legal';
import { bool } from './http';

export interface LegalDocVersion {
  /** Sürüm kimliği (ör. `2026-11-v1`). */
  version: string;
  /** Yürürlük tarihi `YYYY-AA-GG`; bilinmiyorsa null (UYDURULMAZ — yayın kontrolü T-9 bunu ister). */
  effectiveDate: string | null;
}

/**
 * K4 (2026-12-03): kullanım koşulları sürüm modeli. Sürüm kimlikleri (`2026-12-v2` gibi) ASLA alfabetik
 * karşılaştırılmaz; sıralama yalnızca TAM SAYI `seq` ile yapılır.
 *  - `seq`: bu sürümün sıra numarası (1, 2, 3 …; her yeni sürümde artar).
 *  - `requiredSeq`: SON ESASLI sürümün sıra numarası = zorunlu kabul eşiği. Esaslı olmayan (yazım/biçim) yeni sürümde
 *    `seq` artar ama `requiredSeq` DEĞİŞMEZ → önceki kabul geçerli kalır, yeniden kabul istenmez.
 * Kullanıcı koşulları kabul etmiş sayılır ⇔ `consents.termsSeq` tam sayı ve ≥ `requiredSeq` (sunucu kaydı; istemci
 * önbelleği veya token talebi KULLANILMAZ).
 */
export interface TermsVersion extends LegalDocVersion {
  seq: number;
  requiredSeq: number;
}

/**
 * Esaslı değişikliğin ÖNCEDEN bildirimi: yürürlüğe girecek sürüm (yalnızca bilgi; kabul istenmez, erişim kısıtlanmaz).
 * Bildirim süresi hukuken belirlenmediği için kodda süre YOKTUR; yürürlük tarihi `effectiveDate` olarak yazılır.
 */
export interface UpcomingTerms {
  version: string;
  seq: number;
  effectiveDate: string;
  material: boolean;
}

export interface LegalRegistry {
  kvkkNotice: LegalDocVersion;
  explicitConsent: LegalDocVersion;
  /** null = kullanım koşulları YÜRÜRLÜKTE DEĞİL (kabul istenmez/yazılmaz, erişim kısıtlanmaz). */
  terms: TermsVersion | null;
}

/** Yürürlükteki sürümler. `2026-11-v1` yürürlük tarihi kayıtlı değildi → null (tahmin edilmedi). */
export const ACTIVE_LEGAL: LegalRegistry = {
  kvkkNotice: { version: KVKK_NOTICE_VERSION, effectiveDate: null },
  explicitConsent: { version: EXPLICIT_CONSENT_VERSION, effectiveDate: null },
  terms: null,
};

/** Duyurulmuş ama henüz yürürlüğe girmemiş koşul sürümü (bugün YOK). İstemci aynası: `legal_versions.dart`. */
export const TERMS_UPCOMING: UpcomingTerms | null = null;

/** Sürüm modeli doğrulaması (yanlış yapılandırma yayından önce yakalanır; birim test). */
export function validateTermsVersion(t: TermsVersion | null): string[] {
  if (t === null) return [];
  const p: string[] = [];
  if (!t.version || typeof t.version !== 'string') p.push('version');
  if (!Number.isInteger(t.seq) || t.seq < 1) p.push('seq');
  if (!Number.isInteger(t.requiredSeq) || t.requiredSeq < 1 || t.requiredSeq > t.seq) p.push('requiredSeq');
  return p;
}

/** Kullanıcı yürürlükteki koşulları (son esaslı sürümü) kabul etmiş mi? Koşullar yürürlükte değilse daima true. */
export function termsAccepted(consents: unknown, reg: LegalRegistry): boolean {
  if (!reg.terms) return true;
  const seq = (consents as { termsSeq?: unknown } | null | undefined)?.termsSeq;
  return typeof seq === 'number' && Number.isInteger(seq) && seq >= reg.terms.requiredSeq;
}

/**
 * İZOLE TEST ETKİNLEŞTİRMESİ (yalnızca `demo-eko-okur-isolated-test` + emulator): testler `__testOverrides/legal`
 * belgesine `terms` yazarak koşul zorunluluğunu uçtan uca doğrular. Başka HER ortamda (kalıcı geliştirme emulator'ı,
 * üretim eşdeğeri test projesi, gerçek Firebase) bu okuma YAPILMAZ ve `ACTIVE_LEGAL` aynen kullanılır.
 */
export const LEGAL_TEST_OVERRIDE_PROJECT = 'demo-eko-okur-isolated-test';
export function legalTestOverrideAllowed(
  projectId: string | undefined = process.env.GCLOUD_PROJECT,
  emulator: string | undefined = process.env.FUNCTIONS_EMULATOR,
): boolean {
  return projectId === LEGAL_TEST_OVERRIDE_PROJECT && emulator === 'true';
}

/** Yürürlükteki kayıt (normal yapılandırmada ek okuma YOK). */
export async function effectiveLegalRegistry(): Promise<LegalRegistry> {
  if (!legalTestOverrideAllowed()) return ACTIVE_LEGAL;
  const o = await db.collection('__testOverrides').doc('legal').get();
  const terms = o.exists ? ((o.data()!.terms ?? null) as TermsVersion | null) : null;
  if (terms && validateTermsVersion(terms).length) throw new Error('Geçersiz test koşul yapılandırması');
  return terms ? { ...ACTIVE_LEGAL, terms } : ACTIVE_LEGAL;
}

/**
 * Aday güvenlik kuralının (`firestore.terms-candidate.rules`) okuduğu sunucu aynası `legalState/current`. Etkinleştirme
 * adımında Admin SDK ile yazılır (bugün YAZILMAZ). İstemciye kapalı (kural eşleşmesi yok).
 */
export function legalStateDoc(reg: LegalRegistry): Record<string, unknown> {
  return { termsVersion: reg.terms?.version ?? null, termsSeq: reg.terms?.seq ?? null, requiredTermsSeq: reg.terms?.requiredSeq ?? null };
}

/** Taslak koşulların sürüm kimliği (YÜRÜRLÜKTE DEĞİL; yalnızca testlerde ve taslak sayfada). */
export const TERMS_DRAFT_VERSION = '2026-12-draft';
/** v2 aydınlatma TASLAĞININ sürüm kimliği (`legal_texts_draft.dart`; YÜRÜRLÜKTE DEĞİL). */
export const NOTICE_DRAFT_VERSION = '2026-12-draft';

/**
 * T-9 (2026-11-30): hukuki web sayfalarının kaynağı. `draft` → sayfa TASLAK metinden üretilir (sürüm = taslak kimliği,
 * durum `draft`; yayın kontrolü ENGELLER). `active` → yürürlükteki sürüm ve yürürlük tarihi `ACTIVE_LEGAL`'dan alınır.
 * Değer `scripts/build_legal_pages.py` tarafından okunur (tek kaynak). Bugün üç sayfa da TASLAK.
 */
export const LEGAL_PAGE_SOURCES = {
  gizlilik: 'draft',
  'hesap-silme': 'draft',
  'kullanim-kosullari': 'draft',
} as const;

export const LEGAL_DOCUMENTS = ['kvkkNotice', 'terms', 'explicitConsent'] as const;
export type LegalDocument = (typeof LEGAL_DOCUMENTS)[number];

export type LegalEventType =
  | 'notice_acknowledged'
  | 'terms_accepted'
  | 'consent_given'
  | 'consent_withdrawn'
  /** Güncel durum değişmeden ÖNCEKİ `consents` kaydının birebir kopyası (geçmiş ezilmez; içerik uydurulmaz). */
  | 'state_snapshot';

export interface LegalEvent {
  type: LegalEventType;
  document: LegalDocument;
  version: string;
  /** Kullanıcıya gösterilen metnin dili; istemci bildirmediyse alan YOK (uydurulmaz). */
  language?: LegalTextLanguage;
  source: 'registration' | 'profile' | 'legal_update';
}

export const legalEventsRef = (uid: string) => userSub(uid, 'legalEvents');

/** Olay belgesi (zaman damgası sunucu saatidir). */
export function legalEventDoc(e: LegalEvent, at: unknown = FieldValue.serverTimestamp()) {
  return {
    type: e.type,
    document: e.document,
    version: e.version,
    ...(e.language ? { language: e.language } : {}),
    source: e.source,
    at,
  };
}

/** Değişiklikten önceki `consents` haritasının birebir kopyası (yoksa null → olay yazılmaz). */
export function stateSnapshotDoc(previous: unknown, reason: string, at: unknown = FieldValue.serverTimestamp()) {
  if (!previous || typeof previous !== 'object') return null;
  return { type: 'state_snapshot' as const, previous, reason, at };
}

/** İstemcinin gönderdiği sürüm (varsa) yürürlükteki ile aynı olmalı; eski istemci göndermezse kabul edilir. */
function checkClientVersion(sent: unknown, active: string) {
  if (sent === undefined || sent === null) return;
  if (sent !== active) throw appError('failed-precondition', 'legalVersionOutdated');
}

export interface RegistrationLegalInput {
  kvkkNoticeAcknowledged?: unknown;
  kvkkNoticeVersion?: unknown;
  kvkkNoticeLanguage?: unknown;
  explicitConsent?: unknown;
  explicitConsentLanguage?: unknown;
  termsAccepted?: unknown;
  termsVersion?: unknown;
  termsLanguage?: unknown;
}

export interface RegistrationLegal {
  /** `users/{uid}.consents` içeriği (zaman alanları `ts` ile). */
  consents: Record<string, unknown>;
  events: LegalEvent[];
  explicitConsent: boolean;
}

/**
 * Kayıt anındaki hukuki kayıtları doğrular ve üretir (saf fonksiyon; registry enjekte edilebilir → yürürlükte bir
 * koşul sürümü varken davranış birim testte doğrulanır, canlıda koşullar ETKİNLEŞMEDEN).
 */
export function registrationLegal(d: RegistrationLegalInput, reg: LegalRegistry, ts: unknown): RegistrationLegal {
  if (d.kvkkNoticeAcknowledged !== true) throw appError('failed-precondition', 'consentRequired');
  checkClientVersion(d.kvkkNoticeVersion, reg.kvkkNotice.version);
  const explicitConsent = bool(d.explicitConsent ?? false, 'Açık rıza');
  const kvkkNoticeLanguage = parseLegalLanguage(d.kvkkNoticeLanguage);
  const explicitConsentLanguage = parseLegalLanguage(d.explicitConsentLanguage);
  const consents: Record<string, unknown> = {
    kvkkNoticeVersion: reg.kvkkNotice.version,
    kvkkNoticeAcknowledgedAt: ts,
    explicitConsent,
    explicitConsentVersion: reg.explicitConsent.version,
    explicitConsentAt: ts,
    ...(kvkkNoticeLanguage ? { kvkkNoticeLanguage } : {}),
    ...(explicitConsentLanguage ? { explicitConsentLanguage } : {}),
  };
  const events: LegalEvent[] = [
    { type: 'notice_acknowledged', document: 'kvkkNotice', version: reg.kvkkNotice.version, language: kvkkNoticeLanguage, source: 'registration' },
  ];
  if (explicitConsent)
    events.push({ type: 'consent_given', document: 'explicitConsent', version: reg.explicitConsent.version, language: explicitConsentLanguage, source: 'registration' });
  if (reg.terms) {
    // Koşullar yürürlükteyse kabul ZORUNLU ve istemcinin gördüğü sürüm yürürlükteki olmalı.
    if (d.termsAccepted !== true) throw appError('failed-precondition', 'termsRequired');
    if (d.termsVersion !== reg.terms.version) throw appError('failed-precondition', 'legalVersionOutdated');
    const termsLanguage = parseLegalLanguage(d.termsLanguage);
    consents.termsVersion = reg.terms.version;
    consents.termsSeq = reg.terms.seq;
    consents.termsAcceptedAt = ts;
    if (termsLanguage) consents.termsLanguage = termsLanguage;
    events.push({ type: 'terms_accepted', document: 'terms', version: reg.terms.version, language: termsLanguage, source: 'registration' });
  }
  // Koşullar yürürlükte DEĞİLSE istemcinin gönderdiği koşul alanları yok sayılır: taslak bir metnin kabulü KAYDEDİLMEZ.
  return { consents, events, explicitConsent };
}

export interface LegalStatus {
  /** Yeniden bilgilendirme gereken belgeler (zorunlu: aydınlatma, koşullar). */
  required: Array<{ document: 'kvkkNotice' | 'terms'; version: string }>;
  /** Açık rıza önceki sürüme verilmişse yeni sürüm için İSTEĞE BAĞLI yeniden rıza sorulabilir (engellemez). */
  consentReview: { version: string } | null;
}

/** Kullanıcının güncel `consents` durumuna göre bekleyen işlemler (saf; istemcideki eşdeğeriyle aynı kural). */
export function legalStatus(consents: Record<string, unknown> | undefined, reg: LegalRegistry): LegalStatus {
  const c = consents ?? {};
  const required: LegalStatus['required'] = [];
  if (c.kvkkNoticeVersion !== reg.kvkkNotice.version) required.push({ document: 'kvkkNotice', version: reg.kvkkNotice.version });
  // Esaslı olmayan sürümde (requiredSeq değişmedi) yeniden kabul İSTENMEZ.
  if (reg.terms && !termsAccepted(c, reg)) required.push({ document: 'terms', version: reg.terms.version });
  const consentReview =
    c.explicitConsent === true && c.explicitConsentVersion !== reg.explicitConsent.version ? { version: reg.explicitConsent.version } : null;
  return { required, consentReview };
}

export interface LegalUpdateInput {
  document?: unknown;
  version?: unknown;
  language?: unknown;
}

/**
 * Yeniden bilgilendirme / yeni koşul kabulü (açık rıza bu yoldan VERİLMEZ; o `updateConsent`). Yalnızca YÜRÜRLÜKTEKİ
 * sürüm kabul edilir (eski/bilinmeyen/taslak sürüm reddedilir); önceki kayıtlar ezilmez, geçmişe olay EKLENİR.
 */
export function legalUpdate(d: LegalUpdateInput, reg: LegalRegistry, ts: unknown): { patch: Record<string, unknown>; event: LegalEvent } {
  // Açık rıza bu yoldan verilemez; yalnızca iki belge.
  if (d.document !== 'kvkkNotice' && d.document !== 'terms') throw appError('invalid-argument', 'invalidRequest');
  const document: 'kvkkNotice' | 'terms' = d.document;
  const language = parseLegalLanguage(d.language);
  const active = document === 'terms' ? reg.terms : reg.kvkkNotice;
  if (!active) throw appError('failed-precondition', 'legalVersionOutdated');
  if (d.version !== active.version) throw appError('failed-precondition', 'legalVersionOutdated');
  if (document === 'terms') {
    return {
      patch: {
        'consents.termsVersion': active.version,
        'consents.termsSeq': (active as TermsVersion).seq,
        'consents.termsAcceptedAt': ts,
        'consents.termsLanguage': language ?? FieldValue.delete(),
      },
      event: { type: 'terms_accepted', document, version: active.version, language, source: 'legal_update' },
    };
  }
  return {
    patch: {
      'consents.kvkkNoticeVersion': active.version,
      'consents.kvkkNoticeReacknowledgedAt': ts,
      'consents.kvkkNoticeLanguage': language ?? FieldValue.delete(),
    },
    event: { type: 'notice_acknowledged', document, version: active.version, language, source: 'legal_update' },
  };
}
