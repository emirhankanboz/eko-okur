/**
 * T-9 (2026-11-30): üretim dağıtımı öncesi hukuki hazırlık kontrolü. Gerçek depo (bugün: ENGELLER) + geçici klasörde
 * kurulan GEÇERLİ yapılandırma (geçer) + her eksiklik için ayrı ayrı engelleme. Gerçek deploy yapılmaz.
 */
import { describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { cpSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join, resolve } from 'node:path';

const root = resolve(process.cwd(), '..');
// eslint-disable-next-line @typescript-eslint/no-require-imports
const { checkLegalRelease } = require(resolve(root, 'scripts/legal-release-check.js')) as {
  checkLegalRelease: (root: string, opts?: { projectId?: string; now?: string }) => { ok: boolean; problems: string[] };
};
const LIVE = 'your-firebase-project-id';
const read = (p: string) => readFileSync(resolve(root, p), 'utf8').replace(/\r\n/g, '\n');

const CONFIG = {
  dataControllerName: 'Test Veri Sorumlusu A.Ş.',
  dataControllerAddress: 'Test Mah. Test Sk. No:1 Ankara',
  supportEmail: 'destek@ekookur-test.app',
  hostingBaseUrl: 'https://ekookur-test.app',
};

/** Geçici klasörde YAYINA HAZIR bir depo kopyası (yalnızca kontrolün okuduğu dosyalar). */
function validFixture(): string {
  const dir = mkdtempSync(join(tmpdir(), 'eko-legal-release-'));
  const put = (rel: string, body: string) => {
    mkdirSync(dirname(join(dir, rel)), { recursive: true });
    writeFileSync(join(dir, rel), body);
  };
  for (const rel of ['functions/src/config.ts']) {
    mkdirSync(dirname(join(dir, rel)), { recursive: true });
    cpSync(resolve(root, rel), join(dir, rel));
  }
  put(
    'app/lib/core/legal_config.dart',
    read('app/lib/core/legal_config.dart')
      .replace("dataControllerName: null,\n    dataControllerAddress: null,\n    supportEmail: kSupportEmail,\n    hostingBaseUrl: null,\n    legalPagesPublished: false,",
        `dataControllerName: '${CONFIG.dataControllerName}',\n    dataControllerAddress: '${CONFIG.dataControllerAddress}',\n    supportEmail: '${CONFIG.supportEmail}',\n    hostingBaseUrl: '${CONFIG.hostingBaseUrl}',\n    legalPagesPublished: true,`),
  );
  put(
    'functions/src/lib/legalVersions.ts',
    read('functions/src/lib/legalVersions.ts')
      .replace('kvkkNotice: { version: KVKK_NOTICE_VERSION, effectiveDate: null }', "kvkkNotice: { version: KVKK_NOTICE_VERSION, effectiveDate: '2027-01-01' }")
      .replace('explicitConsent: { version: EXPLICIT_CONSENT_VERSION, effectiveDate: null }', "explicitConsent: { version: EXPLICIT_CONSENT_VERSION, effectiveDate: '2027-01-01' }")
      .replace('\n  terms: null,', "\n  terms: { version: '2027-01-t1', effectiveDate: '2027-01-01' },")
      .replace(/: 'draft',\n/g, ": 'active',\n"),
  );
  put('app/lib/features/auth/legal_versions.dart', read('app/lib/features/auth/legal_versions.dart').replace('const String? activeTermsVersion = null;', "const String? activeTermsVersion = '2027-01-t1';"));
  const filled = (s: string) => s.replace(/\[[^\]\n]{2,}\]/g, 'Doldurulmuş bilgi');
  put('app/lib/features/auth/legal_texts.dart', filled(read('app/lib/features/auth/legal_texts.dart')));
  put('app/lib/features/auth/legal_texts_en.dart', filled(read('app/lib/features/auth/legal_texts_en.dart')));
  for (const l of ['tr', 'en']) put(`docs/legal/terms/kullanim-kosullari.${l}.txt`, filled(read(`docs/legal/terms/kullanim-kosullari.${l}.txt`)));
  for (const p of ['gizlilik', 'hesap-silme', 'kullanim-kosullari']) {
    const v = p === 'kullanim-kosullari' ? '2027-01-t1' : '2026-11-v1';
    const doc = p === 'kullanim-kosullari' ? 'terms' : 'kvkkNotice';
    put(
      `admin/web/${p}/index.html`,
      `<!doctype html><html><head><meta name="eko-legal-document" content="${doc}"><meta name="eko-legal-version" content="${v}">` +
        `<meta name="eko-legal-status" content="active"><meta name="eko-legal-effective-date" content="2027-01-01"></head><body>` +
        `<div data-lang="tr" data-legal-version="${v}"><p>Yürürlükteki metin</p></div>` +
        `<div data-lang="en" data-legal-version="${v}" hidden><p>Text in force</p></div></body></html>`,
    );
  }
  put(
    'docs/legal/release-approval.json',
    JSON.stringify({
      approvedBy: 'Yetkili Kişi',
      approverRole: 'Veri sorumlusu temsilcisi',
      approvedAt: '2027-01-01',
      lawyerReviewed: true,
      explicitlyConfirmed: true,
      statement: 'Onaylıyorum.',
      versions: { kvkkNotice: '2026-11-v1', explicitConsent: '2026-11-v1', terms: '2027-01-t1' },
      config: CONFIG,
    }),
  );
  return dir;
}

const NOW = '2027-02-01T00:00:00Z';

describe('T-9 — hukuki yayın kontrolü', () => {
  test('bugünkü depo: üretim dağıtımı ENGELLENİR (eksik bilgiler, taslak sayfalar, onay yok)', () => {
    const r = checkLegalRelease(root, { projectId: LIVE });
    assert.equal(r.ok, false);
    const all = r.problems.join('\n');
    // Üretilen gerçek sayfalar taslak işaretli (sürüm 2026-12-draft, durum draft) → engellenir.
    assert.ok(r.problems.some((p) => p.includes('durumu "active" değil: admin/web/gizlilik/index.html ("draft")')));
    assert.ok(r.problems.some((p) => p.includes('Sayfa kaynağı taslak: kullanim-kosullari')));
    // 2026-12-03: destek e-postası merkezi yapılandırmada (kSupportEmail) → artık sorun değil.
    assert.ok(!r.problems.some((p) => p.includes('Destek e-posta')), r.problems.join(' | '));
    for (const want of ['Veri sorumlusu adı', 'Resmi adres', 'yer tutucu: app/lib/features/auth/legal_texts.dart', 'TASLAK', 'Yayın onayı kaydedilmedi', 'Kullanım koşulları yürürlükte değil'])
      assert.ok(all.includes(want), want);
  });

  test('geçerli yapılandırma GEÇER', () => {
    const dir = validFixture();
    try {
      assert.deepEqual(checkLegalRelease(dir, { projectId: LIVE, now: NOW }), { ok: true, problems: [] });
    } finally {
      rmSync(dir, { recursive: true, force: true });
    }
  });

  test('her eksiklik tek başına engeller', () => {
    const cases: Array<[string, (dir: string) => void, string | null, string]> = [
      ['emulator projesi', () => {}, 'demo-eko-okur', 'Emulator projesi'],
      ['proje belirsiz', () => {}, '', 'Hedef proje belirlenemedi'],
      ['destek e-postası sabiti yer tutucu', (d) => {
        // Yapılandırma merkezi sabiti kullanır, sabit ise yer tutucu → engellenmeli.
        edit(d, 'app/lib/core/legal_config.dart', `supportEmail: '${CONFIG.supportEmail}'`, 'supportEmail: kSupportEmail');
        edit(d, 'app/lib/core/legal_config.dart', "const kSupportEmail = 'support@eko-okur.invalid';", "const kSupportEmail = '[destek e-posta adresi]';");
      }, LIVE, 'Destek e-posta'],
      ['destek e-postası yer tutucu', (d) => edit(d, 'app/lib/core/legal_config.dart', CONFIG.supportEmail, '[destek e-posta adresi]'), LIVE, 'Destek e-posta'],
      ['adres eksik', (d) => edit(d, 'app/lib/core/legal_config.dart', `'${CONFIG.dataControllerAddress}'`, 'null'), LIVE, 'Resmi adres'],
      ['sayfalar yayımlanmadı', (d) => edit(d, 'app/lib/core/legal_config.dart', 'legalPagesPublished: true', 'legalPagesPublished: false'), LIVE, 'yayımlandı olarak işaretlenmedi'],
      ['metinde yer tutucu', (d) => edit(d, 'app/lib/features/auth/legal_texts.dart', 'Doldurulmuş bilgi', '[Veri sorumlusu]'), LIVE, 'Doldurulmamış yer tutucu'],
      ['taslak sayfa', (d) => edit(d, 'admin/web/gizlilik/index.html', '<p>', '<p class="draft">'), LIVE, 'TASLAK'],
      ['sayfa sürümü eski', (d) => edit(d, 'admin/web/hesap-silme/index.html', '2026-11-v1', '2025-01-v0'), LIVE, 'uyumsuz'],
      ['sayfa durumu taslak', (d) => edit(d, 'admin/web/gizlilik/index.html', 'status" content="active"', 'status" content="draft"'), LIVE, 'durumu "active" değil'],
      ['EN bölümü eski sürüm', (d) => edit(d, 'admin/web/hesap-silme/index.html', '<div data-lang="en" data-legal-version="2026-11-v1"', '<div data-lang="en" data-legal-version="2025-01-v0"'), LIVE, 'EN bölümü sürümü uyumsuz'],
      ['sayfa yürürlük tarihi uyumsuz', (d) => edit(d, 'admin/web/kullanim-kosullari/index.html', 'effective-date" content="2027-01-01"', 'effective-date" content=""'), LIVE, 'yürürlük tarihi uyumsuz'],
      ['merkezi sayfa kaynağı taslak', (d) => edit(d, 'functions/src/lib/legalVersions.ts', "gizlilik: 'active'", "gizlilik: 'draft'"), LIVE, 'Sayfa kaynağı taslak'],
      ['sayfa eksik', (d) => rmSync(join(d, 'admin/web/kullanim-kosullari'), { recursive: true }), LIVE, 'Gerekli hukuki sayfa eksik'],
      ['istemci/sunucu sürüm uyumsuz', (d) => edit(d, 'app/lib/features/auth/legal_versions.dart', "'2027-01-t1'", "'2027-02-t2'"), LIVE, 'Sürüm uyumsuz'],
      ['yürürlük tarihi yok', (d) => edit(d, 'functions/src/lib/legalVersions.ts', "KVKK_NOTICE_VERSION, effectiveDate: '2027-01-01'", 'KVKK_NOTICE_VERSION, effectiveDate: null'), LIVE, 'Yürürlük tarihi yok'],
      ['onay yok', (d) => rmSync(join(d, 'docs/legal/release-approval.json')), LIVE, 'Yayın onayı kaydedilmedi'],
      ['hukukçu onayı işaretsiz', (d) => edit(d, 'docs/legal/release-approval.json', '"lawyerReviewed":true', '"lawyerReviewed":false'), LIVE, 'hukukçu'],
      ['açık teyit yok', (d) => edit(d, 'docs/legal/release-approval.json', '"explicitlyConfirmed":true', '"explicitlyConfirmed":"evet"'), LIVE, 'açık teyit'],
      ['onay eski sürüm için', (d) => edit(d, 'docs/legal/release-approval.json', '"terms":"2027-01-t1"', '"terms":"2026-12-draft"'), LIVE, 'sürümlerle eşleşmiyor'],
      ['onay başka yapılandırma için', (d) => edit(d, 'docs/legal/release-approval.json', CONFIG.supportEmail, 'baska@ekookur-test.app'), LIVE, 'yapılandırmayla eşleşmiyor'],
      ['onay tarihi gelecekte', (d) => edit(d, 'docs/legal/release-approval.json', '2027-01-01', '2099-01-01'), LIVE, 'gelecekte'],
      ['emulator panel derlemesi', (d) => writeFileSync(join(mk(d, 'admin/build/web'), 'eko-admin-build.json'), '{"mode":"emulator"}'), LIVE, 'release değil'],
    ];
    for (const [name, mutate, project, expect] of cases) {
      const dir = validFixture();
      try {
        mutate(dir);
        const r = checkLegalRelease(dir, { projectId: project ?? undefined, now: NOW });
        assert.equal(r.ok, false, name);
        assert.ok(r.problems.some((p) => p.includes(expect)), `${name}: ${r.problems.join(' | ')}`);
      } finally {
        rmSync(dir, { recursive: true, force: true });
      }
    }
  });

  test('sayfa üreticisi sürümü MERKEZİ yapılandırmadan okur (sabit sürüm yok); üretilen sayfalar taslak sürüm/durum taşır', () => {
    const py = read('scripts/build_legal_pages.py');
    assert.ok(!/2026-1[12]-(v\d|draft)/.test(py), 'sürüm kimliği üreticide sabit yazılmamalı');
    assert.match(py, /functions\/src\/lib\/legalVersions\.ts/);
    const lv = read('functions/src/lib/legalVersions.ts');
    const draft = (lv.match(/NOTICE_DRAFT_VERSION = '([^']+)'/) || [])[1];
    for (const p of ['gizlilik', 'hesap-silme', 'kullanim-kosullari']) {
      const html = read(`admin/web/${p}/index.html`);
      assert.match(html, new RegExp(`<meta name="eko-legal-version" content="${draft}">`), p);
      assert.match(html, /<meta name="eko-legal-status" content="draft">/, p);
      assert.match(html, /<meta name="eko-legal-effective-date" content="">/, `${p}: yürürlük tarihi uydurulmadı`);
      assert.match(html, /class="draft"/, `${p}: TASLAK uyarısı korunuyor`);
      assert.equal([...html.matchAll(/data-legal-version="([^"]+)"/g)].filter((m) => m[1] === draft).length, 2, `${p}: TR+EN`);
    }
  });

  test('yalnızca üretim deploy hook\'unda çalışır; emulator/izole testler etkilenmez; onay dosyası depoda YOK', () => {
    const fb = JSON.parse(read('firebase.json')) as { functions: Array<{ predeploy: string[] }>; hosting: { predeploy: string[] } };
    assert.equal(fb.functions[0].predeploy[0], 'node "$PROJECT_DIR/scripts/legal-release-check.js"');
    assert.ok(fb.hosting.predeploy.includes('node "$PROJECT_DIR/scripts/legal-release-check.js"'));
    for (const s of ['scripts/test-functions-isolated.sh', 'scripts/start-emulators.ps1', 'scripts/run-app-emulator.ps1'])
      assert.ok(!read(s).includes('legal-release-check'), s);
    assert.throws(() => read('docs/legal/release-approval.json'));
    const ex = JSON.parse(read('docs/legal/release-approval.example.json')) as { lawyerReviewed: boolean; explicitlyConfirmed: boolean };
    assert.equal(ex.lawyerReviewed, false);
    assert.equal(ex.explicitlyConfirmed, false);
  });
});

function edit(dir: string, rel: string, from: string, to: string) {
  const p = join(dir, rel);
  const s = readFileSync(p, 'utf8');
  assert.ok(s.includes(from), `${rel}: "${from}" yok`);
  writeFileSync(p, s.split(from).join(to));
}
function mk(dir: string, rel: string) {
  mkdirSync(join(dir, rel), { recursive: true });
  return join(dir, rel);
}
