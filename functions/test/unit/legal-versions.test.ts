/** T-1 / T-2 (2026-11-30): hukuki sürüm yönetimi, koşul kabulü (yürürlükte DEĞİL), ekleme-yalnızca geçmiş. */
import { describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import {
  ACTIVE_LEGAL,
  LegalRegistry,
  legalEventDoc,
  legalStatus,
  legalUpdate,
  registrationLegal,
  stateSnapshotDoc,
  TERMS_DRAFT_VERSION,
} from '../../src/lib/legalVersions';

const read = (p: string) => readFileSync(resolve(process.cwd(), p), 'utf8').replace(/\r\n/g, '\n');
const TS = { ts: 'server' };
const reason = (e: unknown) => (e as { details?: { reason?: string } }).details?.reason;
const throwsReason = (fn: () => unknown, r: string) =>
  assert.throws(fn, (e) => {
    assert.equal(reason(e), r);
    return true;
  });

/** Koşulların yürürlükte olduğu VARSAYIMSAL kayıt defteri (yalnızca test; canlıda terms=null). */
const WITH_TERMS: LegalRegistry = { ...ACTIVE_LEGAL, terms: { version: TERMS_DRAFT_VERSION, effectiveDate: '2027-01-01', seq: 1, requiredSeq: 1 } };

describe('T-2 — yürürlükteki sürümler', () => {
  test('aktif sürüm 2026-11-v1; kullanım koşulları YÜRÜRLÜKTE DEĞİL; yürürlük tarihi uydurulmadı', () => {
    assert.equal(ACTIVE_LEGAL.kvkkNotice.version, '2026-11-v1');
    assert.equal(ACTIVE_LEGAL.explicitConsent.version, '2026-11-v1');
    assert.equal(ACTIVE_LEGAL.terms, null);
    assert.equal(ACTIVE_LEGAL.kvkkNotice.effectiveDate, null);
    assert.equal(ACTIVE_LEGAL.explicitConsent.effectiveDate, null);
  });
});

describe('T-1 — kayıtta hukuki kayıtlar', () => {
  test('koşullar yürürlükte değilken: istemci koşul kabulü gönderse bile KAYDEDİLMEZ; aydınlatma zorunlu', () => {
    const r = registrationLegal(
      { kvkkNoticeAcknowledged: true, termsAccepted: true, termsVersion: TERMS_DRAFT_VERSION, termsLanguage: 'tr' },
      ACTIVE_LEGAL,
      TS,
    );
    assert.ok(!('termsVersion' in r.consents) && !('termsAcceptedAt' in r.consents));
    assert.deepEqual(r.events.map((e) => e.type), ['notice_acknowledged']);
    throwsReason(() => registrationLegal({ kvkkNoticeAcknowledged: false }, ACTIVE_LEGAL, TS), 'consentRequired');
    throwsReason(() => registrationLegal({}, ACTIVE_LEGAL, TS), 'consentRequired');
  });

  test('mevcut consents alanları aynen; dil yalnızca bildirildiyse; açık rıza isteğe bağlı ve ayrı olay', () => {
    const r = registrationLegal({ kvkkNoticeAcknowledged: true, kvkkNoticeLanguage: 'en' }, ACTIVE_LEGAL, TS);
    assert.deepEqual(r.consents, {
      kvkkNoticeVersion: '2026-11-v1',
      kvkkNoticeAcknowledgedAt: TS,
      explicitConsent: false,
      explicitConsentVersion: '2026-11-v1',
      explicitConsentAt: TS,
      kvkkNoticeLanguage: 'en',
    });
    assert.equal(r.explicitConsent, false);
    const c = registrationLegal({ kvkkNoticeAcknowledged: true, explicitConsent: true, explicitConsentLanguage: 'tr' }, ACTIVE_LEGAL, TS);
    assert.deepEqual(c.events.map((e) => [e.type, e.document, e.language]), [
      ['notice_acknowledged', 'kvkkNotice', undefined],
      ['consent_given', 'explicitConsent', 'tr'],
    ]);
  });

  test('istemcinin gördüğü aydınlatma sürümü eskiyse reddedilir; göndermeyen eski istemci kabul edilir', () => {
    throwsReason(() => registrationLegal({ kvkkNoticeAcknowledged: true, kvkkNoticeVersion: '2025-01-v0' }, ACTIVE_LEGAL, TS), 'legalVersionOutdated');
    registrationLegal({ kvkkNoticeAcknowledged: true, kvkkNoticeVersion: '2026-11-v1' }, ACTIVE_LEGAL, TS);
  });

  test('koşullar yürürlükteyse: kabul zorunlu, sürüm eşleşmeli, tarih/sürüm/dil yazılır ve olay eklenir', () => {
    throwsReason(() => registrationLegal({ kvkkNoticeAcknowledged: true }, WITH_TERMS, TS), 'termsRequired');
    throwsReason(() => registrationLegal({ kvkkNoticeAcknowledged: true, termsAccepted: 'true' }, WITH_TERMS, TS), 'termsRequired');
    throwsReason(
      () => registrationLegal({ kvkkNoticeAcknowledged: true, termsAccepted: true, termsVersion: 'eski' }, WITH_TERMS, TS),
      'legalVersionOutdated',
    );
    const r = registrationLegal(
      { kvkkNoticeAcknowledged: true, termsAccepted: true, termsVersion: TERMS_DRAFT_VERSION, termsLanguage: 'en' },
      WITH_TERMS,
      TS,
    );
    assert.equal(r.consents.termsVersion, TERMS_DRAFT_VERSION);
    assert.equal(r.consents.termsAcceptedAt, TS);
    assert.equal(r.consents.termsLanguage, 'en');
    assert.deepEqual(r.events.map((e) => e.type), ['notice_acknowledged', 'terms_accepted']);
    // Koşul kabulü açık rızayı DOĞURMAZ (ayrı işlemler).
    assert.equal(r.consents.explicitConsent, false);
    assert.throws(() => registrationLegal({ kvkkNoticeAcknowledged: true, termsAccepted: true, termsVersion: TERMS_DRAFT_VERSION, termsLanguage: 'fr' }, WITH_TERMS, TS));
  });
});

describe('T-2 — yeniden bilgilendirme durumu ve güncelleme', () => {
  const v1 = { kvkkNoticeVersion: '2026-11-v1', explicitConsent: true, explicitConsentVersion: '2026-11-v1' };

  test('bugün tüm mevcut hesaplar güncel: bekleyen işlem yok', () => {
    assert.deepEqual(legalStatus(v1, ACTIVE_LEGAL), { required: [], consentReview: null });
    assert.deepEqual(legalStatus({ ...v1, explicitConsent: false }, ACTIVE_LEGAL), { required: [], consentReview: null });
  });

  test('yeni sürümler: aydınlatma + koşul zorunlu; açık rıza yalnızca İSTEĞE BAĞLI gözden geçirme (rıza vermeyene sorulmaz)', () => {
    const v2: LegalRegistry = {
      kvkkNotice: { version: '2027-01-v2', effectiveDate: '2027-01-15' },
      explicitConsent: { version: '2027-01-v2', effectiveDate: '2027-01-15' },
      terms: { version: '2027-01-t1', effectiveDate: '2027-01-15', seq: 1, requiredSeq: 1 },
    };
    const s = legalStatus(v1, v2);
    assert.deepEqual(s.required.map((r) => r.document), ['kvkkNotice', 'terms']);
    assert.deepEqual(s.consentReview, { version: '2027-01-v2' });
    assert.equal(legalStatus({ ...v1, explicitConsent: false }, v2).consentReview, null);
  });

  test('legalUpdate yalnızca yürürlükteki sürümü kabul eder; taslak/eski sürüm ve açık rıza reddedilir', () => {
    throwsReason(() => legalUpdate({ document: 'terms', version: TERMS_DRAFT_VERSION }, ACTIVE_LEGAL, TS), 'legalVersionOutdated');
    throwsReason(() => legalUpdate({ document: 'kvkkNotice', version: '2025-01-v0' }, ACTIVE_LEGAL, TS), 'legalVersionOutdated');
    assert.throws(() => legalUpdate({ document: 'explicitConsent', version: '2026-11-v1' }, ACTIVE_LEGAL, TS));
    const k = legalUpdate({ document: 'kvkkNotice', version: '2026-11-v1', language: 'tr' }, ACTIVE_LEGAL, TS);
    // İlk bildirim tarihi (kvkkNoticeAcknowledgedAt) EZİLMEZ; yeniden bildirim ayrı alanda.
    assert.ok(!('consents.kvkkNoticeAcknowledgedAt' in k.patch));
    assert.equal(k.patch['consents.kvkkNoticeReacknowledgedAt'], TS);
    assert.equal(k.event.source, 'legal_update');
    const t = legalUpdate({ document: 'terms', version: TERMS_DRAFT_VERSION, language: 'en' }, WITH_TERMS, TS);
    assert.equal(t.patch['consents.termsVersion'], TERMS_DRAFT_VERSION);
  });

  test('olay ve önceki durum kopyası: dil yalnızca bildirildiyse; kopya birebir; boş durum için kopya yok', () => {
    assert.deepEqual(legalEventDoc({ type: 'consent_withdrawn', document: 'explicitConsent', version: 'v', source: 'profile' }, 1), {
      type: 'consent_withdrawn',
      document: 'explicitConsent',
      version: 'v',
      source: 'profile',
      at: 1,
    });
    const prev = { explicitConsent: true, explicitConsentAt: 'x' };
    assert.deepEqual(stateSnapshotDoc(prev, 'r', 2), { type: 'state_snapshot', previous: prev, reason: 'r', at: 2 });
    assert.equal(stateSnapshotDoc(undefined, 'r'), null);
  });
});

describe('T-2 — kaynak denetimi (geçmiş ezilmez, istemci yazamaz)', () => {
  const acc = read('src/callable/account.ts');
  const lv = read('src/lib/legalVersions.ts');

  test('legalEvents yalnızca create ile yazılır; update/delete/set YOK', () => {
    const uses = [...(acc + lv).matchAll(/legalEventsRef\(uid\)\.doc\([^)]*\)/g)].length;
    assert.ok(uses >= 4, `legalEvents kullanımı: ${uses}`);
    assert.ok(!/legalEventsRef\([^)]*\)(\.doc\([^)]*\))?\.(update|delete|set)\(/.test(acc + lv));
    assert.equal([...acc.matchAll(/tx\.create\(\s*legalEventsRef\(uid\)\.doc\(\)/g)].length, 5);
  });

  // K4 (2026-12-03): kayıt ve kabul `effectiveLegalRegistry()` kullanır — normal yapılandırmada ACTIVE_LEGAL'ın AYNISI
  // (ek okuma yok); yalnızca izole test projesinde test geçersiz kılmasını okur (legalVersions.ts, birim test stage25-tech).
  test('kayıt, rıza ve yeniden bilgilendirme yürürlükteki kaydı (ACTIVE_LEGAL / effectiveLegalRegistry) kullanır; idempotent', () => {
    assert.match(acc, /registrationLegal\(d, await effectiveLegalRegistry\(\), FieldValue\.serverTimestamp\(\)\)/);
    const ack = acc.slice(acc.indexOf('export const acknowledgeLegalUpdate'), acc.indexOf('export const dailyCheckIn'));
    assert.match(ack, /alreadyCurrent: true/);
    assert.match(ack, /accountDeletion/);
  });

  test('legalEvents alt koleksiyonu istemciye kapalı (sahip okuma listesinde değil, yazma false) — kural DEĞİŞMEDİ', () => {
    const rules = readFileSync(resolve(process.cwd(), '../firestore.rules'), 'utf8');
    const m = rules.match(/match \/\{sub\}\/\{docId\} \{([\s\S]*?)\}/);
    assert.ok(m);
    assert.ok(!m![1].includes('legalEvents'));
    assert.match(m![1], /allow write: if false;/);
  });
});
