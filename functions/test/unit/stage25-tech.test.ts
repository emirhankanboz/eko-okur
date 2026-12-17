/** Aşama 2.5 teknik paketi (2026-12-03) — birim testleri (emulator gerekmez). */
import { describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { readdirSync, readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { FieldValue } from 'firebase-admin/firestore';
import {
  ACTIVE_LEGAL,
  legalStateDoc,
  legalStatus,
  legalTestOverrideAllowed,
  legalUpdate,
  LegalRegistry,
  registrationLegal,
  TERMS_UPCOMING,
  termsAccepted,
  validateTermsVersion,
} from '../../src/lib/legalVersions';
import { ADMIN_REASON_CODES, freeTextRequired, parseReasonCode, planAuditRedaction } from '../../src/lib/auditRedaction';
import { destructionDoc } from '../../src/lib/destruction';
import {
  ACCOUNT_LIFETIME,
  addUtcYears,
  MANUAL_RETENTION,
  RETENTION_RULES,
  RETENTION_WRITE_ENABLED,
  retentionDeleteAtMs,
} from '../../src/lib/retention';
import { purgeAllowed } from '../../src/lib/retentionPurge';
import { bothParticipantsDeleted, deletedOpponentCardPatch, firstDeletedAt } from '../../src/lib/accountDeletion';

const read = (p: string) => readFileSync(resolve(process.cwd(), p), 'utf8').replace(/\r\n/g, '\n');
const reason = (e: unknown) => (e as { details?: { reason?: string } }).details?.reason;
const T = (seq: number, requiredSeq: number): LegalRegistry => ({
  ...ACTIVE_LEGAL,
  terms: { version: `t${seq}`, effectiveDate: '2027-01-01', seq, requiredSeq },
});

describe('K4 — callable erişim sınıfları (yeni fonksiyon denetim dışında kalamaz)', () => {
  const files = readdirSync(resolve(process.cwd(), 'src/callable')).filter((f) => f.endsWith('.ts'));
  const defs = new Map<string, string>();
  for (const f of files) {
    const s = read(`src/callable/${f}`);
    assert.ok(!/\bcallable\(/.test(s.replace(/\w+Callable\(/g, '')), `${f}: düz callable kullanılmamalı`);
    for (const m of s.matchAll(/export const (\w+) = (\w+)\(/g)) if (m[2].endsWith('Callable')) defs.set(m[1], m[2]);
  }
  const exported = [...read('src/index.ts').matchAll(/export \{([^}]*)\} from '\.\/callable\//g)].flatMap((m) =>
    m[1].split(',').map((x) => x.trim()).filter(Boolean),
  );

  test('index.ts\'teki her fonksiyon bir erişim sınıfıyla tanımlı; http.ts düz callable dışa açmaz', () => {
    assert.ok(exported.length >= 52, `bulunan ${exported.length}`);
    for (const n of exported) assert.ok(defs.has(n), `${n} sınıflandırılmamış`);
    assert.ok(!/export function callable\b/.test(read('src/lib/http.ts')));
  });

  test('sınıflar: temel haklar 3, kayıt 2, yönetici admin*, geri kalan normal (koşul denetimli)', () => {
    const by = (w: string) => [...defs].filter(([, c]) => c === w).map(([n]) => n).sort();
    assert.deepEqual(by('rightsCallable'), ['acknowledgeLegalUpdate', 'deleteAccount', 'updateConsent']);
    assert.deepEqual(by('registrationCallable'), ['checkUsername', 'completeRegistration']);
    for (const n of by('adminCallable')) assert.ok(n.startsWith('admin'), n);
    for (const [n, c] of defs) if (n.startsWith('admin')) assert.equal(c, 'adminCallable', n);
    for (const n of ['addBook', 'redeemReward', 'startQuiz', 'submitQuiz', 'startDuel', 'reportUser', 'blockUser', 'updateProfile', 'dailyCheckIn', 'syncMyDuels', 'markBookDecisionsSeen'])
      assert.equal(defs.get(n), 'userCallable', n);
  });

  test('userCallable koşul denetimini işlemden ÖNCE çalıştırır; denetim token/önbellek değil sunucu belgesi okur', () => {
    const a = read('src/lib/access.ts');
    assert.ok(a.includes("callableWithAccess<T, R>('user', handler, (req) => requireCurrentTerms(req.auth?.uid))"));
    assert.ok(a.includes("db.collection('users').doc(uid).get()"));
    assert.ok(!/token\.(terms|consents)/.test(a));
    const h = read('src/lib/http.ts');
    assert.ok(h.indexOf('if (guard) await guard(req);') < h.indexOf('return await handler(req);'));
  });
});

describe('K4 — sürüm modeli (sıra numarası; alfabetik karşılaştırma yok)', () => {
  test('normal yapılandırma: koşullar yürürlükte DEĞİL, duyuru yok; izole test geçersiz kılması yalnızca izole emulator', () => {
    assert.equal(ACTIVE_LEGAL.terms, null);
    assert.equal(TERMS_UPCOMING, null);
    assert.equal(legalTestOverrideAllowed('demo-eko-okur-isolated-test', 'true'), true);
    for (const [p, e] of [['demo-eko-okur', 'true'], ['demo-eko-okur-prodlike-test', 'true'], ['your-firebase-project-id', 'true'], ['demo-eko-okur-isolated-test', undefined]] as const)
      assert.equal(legalTestOverrideAllowed(p, e), false, `${p}/${e}`);
    assert.deepEqual(legalStateDoc(ACTIVE_LEGAL), { termsVersion: null, termsSeq: null, requiredTermsSeq: null });
  });

  test('kabul: termsSeq tam sayı ve ≥ eşik; esaslı olmayan sürüm yeniden kabul istemez; eski/eksik kabul geçersiz', () => {
    assert.equal(termsAccepted({}, ACTIVE_LEGAL), true, 'yürürlükte değilse daima true');
    assert.equal(termsAccepted({}, T(1, 1)), false);
    assert.equal(termsAccepted({ termsVersion: 't1' }, T(1, 1)), false, 'yalnızca sürüm adı yetmez');
    assert.equal(termsAccepted({ termsSeq: '1' }, T(1, 1)), false, 'metin sayı kabul edilmez');
    assert.equal(termsAccepted({ termsSeq: 1 }, T(2, 1)), true, 'esaslı olmayan seq 2');
    assert.equal(termsAccepted({ termsSeq: 1 }, T(3, 3)), false, 'esaslı seq 3');
    assert.equal(termsAccepted({ termsSeq: 10 }, T(10, 3)), true, "'10' < '3' alfabetik hatası yok");
    assert.deepEqual(legalStatus({ kvkkNoticeVersion: ACTIVE_LEGAL.kvkkNotice.version, termsSeq: 1 }, T(2, 1)).required, []);
    assert.deepEqual(legalStatus({ kvkkNoticeVersion: ACTIVE_LEGAL.kvkkNotice.version, termsSeq: 1 }, T(3, 3)).required.map((r) => r.document), ['terms']);
  });

  test('doğrulama: seq ≥1 tam sayı, 1 ≤ requiredSeq ≤ seq', () => {
    assert.deepEqual(validateTermsVersion(null), []);
    assert.deepEqual(validateTermsVersion(T(2, 1).terms), []);
    assert.deepEqual(validateTermsVersion({ version: 'x', effectiveDate: null, seq: 1, requiredSeq: 2 }), ['requiredSeq']);
    assert.deepEqual(validateTermsVersion({ version: 'x', effectiveDate: null, seq: 0.5, requiredSeq: 1 }), ['seq', 'requiredSeq']);
  });

  test('kayıt ve kabul sıra numarasını yazar; yalnızca yürürlükteki sürüm', () => {
    const reg = T(4, 3);
    const r = registrationLegal({ kvkkNoticeAcknowledged: true, termsAccepted: true, termsVersion: 't4' }, reg, 'TS');
    assert.equal(r.consents.termsSeq, 4);
    const u = legalUpdate({ document: 'terms', version: 't4' }, reg, 'TS');
    assert.equal(u.patch['consents.termsSeq'], 4);
    assert.throws(() => legalUpdate({ document: 'terms', version: 't3' }, reg, 'TS'), (e) => reason(e) === 'legalVersionOutdated');
  });

  test('istemci aynası: legal_versions.dart eşik/sıra/duyuru null; uygulama kapısı koşullar yürürlükte değilken etkisiz', () => {
    const c = read('../app/lib/features/auth/legal_versions.dart');
    assert.ok(c.includes('const int? activeTermsSeq = null;'));
    assert.ok(c.includes('const int? requiredTermsSeq = null;'));
    assert.ok(c.includes('const UpcomingTerms? upcomingTerms = null;'));
    assert.ok(read('../app/lib/features/auth/legal_update_screen.dart').includes('const legalUpdatePromptEnabled = false;'));
    assert.ok(read('../app/lib/features/auth/auth_gate.dart').includes('TermsGate('));
  });
});

describe('K10 — yapılandırılmış gerekçe ve redaksiyon planı', () => {
  const opts = (o: Partial<Parameters<typeof planAuditRedaction>[1]> = {}) => ({
    subjectIds: new Set(['U1', 'R1_U1']),
    claimIds: new Set(['C1']),
    pseudonym: 'deleted_abc',
    trigger: 'accountDeletion',
    at: 'AT',
    ...o,
  });

  test('kategori listeleri; geçersiz kategori red; kategori yoksa/other ise açıklama zorunlu', () => {
    assert.deepEqual(Object.keys(ADMIN_REASON_CODES).sort(), ['delete_book', 'delete_user', 'reject_book', 'view_email']);
    for (const k of ['inappropriateName', 'harassment', 'cheating', 'other']) assert.ok((ADMIN_REASON_CODES.delete_user as readonly string[]).includes(k));
    assert.equal(parseReasonCode('delete_user', undefined), null);
    assert.equal(parseReasonCode('delete_user', 'harassment'), 'harassment');
    assert.throws(() => parseReasonCode('delete_user', 'rewardDelivery'));
    assert.equal(freeTextRequired(null), true);
    assert.equal(freeTextRequired('other'), true);
    assert.equal(freeTextRequired('harassment'), false);
  });

  test('kullanıcıyı hedefleyen kayıt: hedef takma kimlik, serbest metin ve bağlantılar kaldırılır, kategori/yönetici/eylem korunur', () => {
    const audit = { adminUid: 'A1', action: 'delete_book', target: 'U1', reason: 'ali@x.com', bookId: 'B1', reasonCode: 'fakeRecord', xpRevoke: { revokedTotal: 5 }, at: 1 };
    const p = planAuditRedaction(audit, opts())!;
    assert.equal(p.patch.target, 'deleted_abc');
    assert.ok(p.patch.reason instanceof FieldValue && p.patch.bookId instanceof FieldValue);
    assert.equal(p.patch.reasonCode, 'fakeRecord');
    assert.ok(!('adminUid' in p.patch) && !('action' in p.patch) && !('at' in p.patch) && !('xpRevoke' in p.patch));
    assert.deepEqual(p.redactedFields.sort(), ['bookId', 'reason', 'target']);
    const rec = JSON.stringify(p.record);
    assert.ok(!rec.includes('ali@x.com') && !rec.includes('U1') && !rec.includes('B1'), 'eski değer kopyalanmaz');
    assert.equal(p.record.reasonCodeRecorded, true);
  });

  test('talep hedefli kayıt: hedef korunur, not kaldırılır; uid içeren şikâyet kimliği takma kimlik olur; kategori yoksa null', () => {
    const c = planAuditRedaction({ adminUid: 'A', action: 'claim_completed', target: 'C1', note: 'adres', at: 1 }, opts())!;
    assert.ok(!('target' in c.patch));
    assert.ok(c.patch.note instanceof FieldValue);
    assert.equal(c.patch.reasonCode, null);
    assert.equal(c.record.reasonCodeRecorded, false, 'kategori uydurulmaz');
    const r = planAuditRedaction({ adminUid: 'A', action: 'resolve_report', target: 'R1_U1', resolution: 'dismissed', at: 1 }, opts())!;
    assert.equal(r.patch.target, 'deleted_abc');
    assert.ok(!('resolution' in r.patch));
    assert.equal(planAuditRedaction({ action: 'x', target: 'BAŞKA' }, opts()), null, 'ilgisiz kayıt');
    assert.equal(planAuditRedaction({ action: 'x', target: 'U1', redacted: true }, opts()), null, 'zaten redakte');
  });

  test('imha kaydı: yalnızca izinli alanlar; bilinmeyen kategori/yöntem ve negatif sayı red', () => {
    const d = destructionDoc({ category: 'accountData', method: 'deletion', count: 1, actor: { type: 'system', process: 'accountDeletion' }, result: 'completed' }, 'AT');
    assert.deepEqual(Object.keys(d).sort(), ['actor', 'at', 'category', 'count', 'method', 'result']);
    assert.throws(() => destructionDoc({ category: 'x' as never, method: 'deletion', count: 1, actor: { type: 'system', process: 'p' }, result: 'completed' }));
    assert.throws(() => destructionDoc({ category: 'accountData', method: 'deletion', count: -1, actor: { type: 'system', process: 'p' }, result: 'completed' }));
  });
});

describe('Saklama kuralları (2026-12-03 kararları)', () => {
  const T0 = Date.UTC(2026, 10, 30);
  test('süre tablosu ve kapalı yazım', () => {
    assert.equal(RETENTION_WRITE_ENABLED, false);
    const y = Object.fromEntries(Object.entries(RETENTION_RULES).map(([k, r]) => [k, r.years ?? `${r.days}g`]));
    assert.deepEqual(y, {
      quizSession: '30g', gameSession: '30g', userReport: 1, adminAudit: 1, deletionRecord: 3, auditRedaction: 3, destructionLog: 3,
      rewardClaim: 2, deletedDuelSession: 1, deletedDuelCard: 1,
    });
    assert.equal(RETENTION_RULES.rewardClaim.startField, 'resolvedAt');
    assert.equal(RETENTION_RULES.rewardClaim.fallbackStartField, 'handledAt');
    assert.equal(RETENTION_RULES.userReport.startField, 'createdAt');
    assert.deepEqual(MANUAL_RETENTION, { supportCorrespondenceYears: 1, deliveryDataDays: 30, periodicReview: 'monthly' });
  });
  test('hesap ömrü: tekrar-istek, ledger, bookKeys vb. süre tablosunda YOK', () => {
    const cols = Object.values(RETENTION_RULES).map((r) => r.collection);
    for (const c of ACCOUNT_LIFETIME) assert.ok(!cols.includes(c), c);
    assert.ok(ACCOUNT_LIFETIME.includes('requests'));
  });
  test('takvim yılı: artık yıl ve 29 Şubat; süre hiçbir zaman 365 günden kısa değil', () => {
    assert.equal(addUtcYears(Date.UTC(2027, 2, 1), 1), Date.UTC(2028, 2, 1));
    assert.equal(addUtcYears(Date.UTC(2028, 1, 29), 1), Date.UTC(2029, 2, 1));
    assert.equal(addUtcYears(Date.UTC(2027, 5, 1), 1) - Date.UTC(2027, 5, 1), 366 * 86_400_000, '2028 artık yılı kapsar');
    assert.equal(retentionDeleteAtMs('rewardClaim', { status: 'completed', startMs: T0 }), addUtcYears(T0, 2));
  });
  test('düello: işaret ve tarih olmadan süre YOK; ödül bekleyen süre almaz; yasal kilit; imha kayıtları genel kuralda değil', () => {
    assert.equal(retentionDeleteAtMs('deletedDuelSession', { startMs: T0 }), null, 'işaret yoksa');
    assert.equal(retentionDeleteAtMs('deletedDuelSession', { startMs: null, flag: true }), null, 'tarih uydurulmaz');
    assert.equal(retentionDeleteAtMs('deletedDuelSession', { startMs: T0, flag: true }), addUtcYears(T0, 1));
    assert.equal(retentionDeleteAtMs('deletedDuelCard', { startMs: T0, flag: true, onHold: true }), null);
    assert.equal(retentionDeleteAtMs('rewardClaim', { status: 'pending', startMs: T0 }), null);
    assert.equal(retentionDeleteAtMs('adminAudit', { startMs: T0, action: 'delete_user' }), null);
    assert.notEqual(RETENTION_RULES.auditRedaction.collection, RETENTION_RULES.adminAudit.collection);
    assert.notEqual(RETENTION_RULES.destructionLog.collection, RETENTION_RULES.adminAudit.collection);
  });
  test('süreli temizlik yalnızca izole projede ve emulator\'da', () => {
    assert.equal(purgeAllowed('demo-eko-okur-isolated-test', '127.0.0.1:18080'), true);
    assert.equal(purgeAllowed('demo-eko-okur-isolated-test', undefined), false);
    for (const p of ['demo-eko-okur', 'demo-eko-okur-prodlike-test', 'your-firebase-project-id']) assert.equal(purgeAllowed(p, '127.0.0.1:18080'), false, p);
  });
});

describe('K11 / K18 — saf yardımcılar ve kaynak denetimleri', () => {
  test('ilk silinme zamanı korunur; iki taraf silinmiş tespiti', () => {
    assert.equal(deletedOpponentCardPatch(500, false, 100).opponentDeletedAtMs, 100);
    assert.equal(deletedOpponentCardPatch(500, false, undefined).opponentDeletedAtMs, 500);
    assert.equal(firstDeletedAt({ participantDeletedAtMs: 7 }), 7);
    assert.equal(firstDeletedAt({}), null);
    assert.equal(bothParticipantsDeleted({ uidA: 'deleted_a', uidB: 'deleted_b' }), true);
    assert.equal(bothParticipantsDeleted({ uidA: 'deleted_a', uidB: 'U2' }), false);
  });
  test('saveRequest yeni kayıtlara expireAt YAZMAZ; TTL kodu istek kayıtlarına uygulanmaz', () => {
    const s = read('src/lib/userTx.ts');
    const fn = s.slice(s.indexOf('export function saveRequest'), s.indexOf('}', s.indexOf('tx.set(requestRef')) + 1);
    assert.ok(!fn.includes('expireAt'));
    assert.ok(!read('src/lib/ttl.ts').includes("'requests'"));
  });
  test('dry-run araçlarında ve imha kayıtlarında yazma/silme yok (yalnızca okuma)', () => {
    for (const f of ['scripts/retention-dry-run.ts', 'scripts/audit-redaction-dry-run.ts']) {
      const s = read(f).replace(/\/\*\*[\s\S]*?\*\//g, '');
      for (const bad of ['.set(', '.update(', '.delete(', '.create(', 'recursiveDelete', 'batch(', 'bulkWriter', 'runTransaction', '--apply'])
        assert.ok(!s.includes(bad), `${f}: ${bad}`);
    }
  });
  test('aktif güvenlik kuralları yeni koleksiyonlara izin vermez; aday kural ayrı dosyada', () => {
    const rules = read('../firestore.rules');
    for (const c of ['legalHolds', 'adminAuditRedactions', 'destructionLog', 'legalState', '__testOverrides']) assert.ok(!rules.includes(c), c);
    assert.ok(read('../firestore.terms-candidate.rules').includes('function termsOk()'));
  });
});
