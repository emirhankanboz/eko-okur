/**
 * KAPALI TEST (Aşama 3, 2026-12-04): sunucu kapısı (lib/closedTest.ts) + yayın kontrolünün kapalı test modu
 * (scripts/legal-release-check.js). Gerçek deploy yapılmaz; gerçek projeye bağlanılmaz.
 */
import { describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { cpSync, existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join, resolve } from 'node:path';
import { HttpsError } from 'firebase-functions/v2/https';
import { CLOSED_TEST } from '../../src/config';
import { closedTestActive, currentProjectId, hasTesterAccess, requireClosedTestAccess } from '../../src/lib/closedTest';
import { REASONS } from '../../src/lib/errors';

const root = resolve(process.cwd(), '..');
// eslint-disable-next-line @typescript-eslint/no-require-imports
const guard = require(resolve(root, 'scripts/legal-release-check.js')) as {
  checkClosedTest: (root: string, opts?: { projectId?: string; now?: string }) => { ok: boolean; problems: string[] };
  checkLegalRelease: (root: string, opts?: { projectId?: string }) => { ok: boolean; problems: string[] };
  resolveMode: (args: string[], env: Record<string, string | undefined>) => { mode?: string; error?: string };
};
const LIVE = 'your-firebase-project-id';
const src = (p: string) => readFileSync(resolve(root, p), 'utf8').replace(/\r\n/g, '\n');

const req = (token?: Record<string, unknown>) => ({ auth: token ? { uid: 'u1', token, rawToken: 'x' } : undefined }) as never;
function reason(fn: () => void): string | undefined {
  try {
    fn();
  } catch (e) {
    assert.ok(e instanceof HttpsError);
    return (e.details as { reason: string }).reason;
  }
  return undefined;
}

describe('Kapalı test — sunucu kapısı', () => {
  test('yapılandırma: etkin ve yalnızca gerçek proje', () => {
    assert.deepEqual({ ...CLOSED_TEST }, { enabled: true, projectId: LIVE });
  });

  test('etkin proje: GCLOUD_PROJECT, yoksa FIREBASE_CONFIG; belirsizse boş', () => {
    assert.equal(currentProjectId({ GCLOUD_PROJECT: ' p1 ' }), 'p1');
    assert.equal(currentProjectId({ FIREBASE_CONFIG: JSON.stringify({ projectId: LIVE }) }), LIVE);
    assert.equal(currentProjectId({ FIREBASE_CONFIG: 'bozuk' }), '');
    assert.equal(currentProjectId({}), '');
  });

  test('kapı yalnızca gerçek projede ve belirsiz projede (fail-closed) etkin; emulator etkilenmez', () => {
    assert.equal(closedTestActive(LIVE), true);
    assert.equal(closedTestActive(''), true);
    assert.equal(closedTestActive('demo-eko-okur'), false);
    assert.equal(closedTestActive('demo-eko-okur-itest'), false);
    assert.equal(closedTestActive('baska-proje'), false);
    assert.equal(closedTestActive(LIVE, { enabled: false, projectId: LIVE }), false);
  });

  test('erişim yalnızca tester veya admin talebiyle (tam olarak true)', () => {
    assert.equal(hasTesterAccess({ tester: true }), true);
    assert.equal(hasTesterAccess({ admin: true }), true);
    for (const t of [{}, { tester: 'true' }, { tester: 1 }, { admin: false }, null, undefined]) assert.equal(hasTesterAccess(t as never), false);
  });

  test('gerçek projede: girişsiz → unauthenticated, talepsiz → closedTestOnly, tester/admin → geçer', () => {
    assert.equal(reason(() => requireClosedTestAccess(req(), LIVE)), 'unauthenticated');
    assert.equal(reason(() => requireClosedTestAccess(req({ email: 'x@y.z' }), LIVE)), 'closedTestOnly');
    assert.equal(reason(() => requireClosedTestAccess(req({ tester: false }), LIVE)), 'closedTestOnly');
    assert.equal(reason(() => requireClosedTestAccess(req({ tester: true }), LIVE)), undefined);
    assert.equal(reason(() => requireClosedTestAccess(req({ admin: true }), LIVE)), undefined);
  });

  test('emulator projesinde kapı hiçbir şey yapmaz', () => {
    assert.equal(reason(() => requireClosedTestAccess(req(), 'demo-eko-okur')), undefined);
    assert.equal(reason(() => requireClosedTestAccess(req({}), 'demo-eko-okur')), undefined);
  });

  test('kapı TÜM callable fonksiyonların ortak sarmalayıcısında, diğer denetimlerden ÖNCE çalışır', () => {
    const http = src('functions/src/lib/http.ts');
    assert.match(http, /try \{\n.*\n\s+requireClosedTestAccess\(req\);\n\s+if \(guard\) await guard\(req\);/);
    // onCall yalnızca sarmalayıcıda kullanılır (kapıyı atlayan callable yok)
    const { readdirSync } = require('node:fs') as typeof import('node:fs');
    const files = ['src/callable', 'src/lib'].flatMap((d) => readdirSync(resolve(process.cwd(), d)).map((f) => `${d}/${f}`));
    const offenders = files.filter((f) => f !== 'src/lib/http.ts' && /\bonCall\s*[<(]/.test(readFileSync(resolve(process.cwd(), f), 'utf8')));
    assert.deepEqual(offenders, []);
  });

  test('closedTestOnly sebebinin TR metni var', () => {
    assert.ok(typeof REASONS.closedTestOnly === 'function');
    assert.match(REASONS.closedTestOnly(), /kapalı test/i);
  });
});

/** Kapalı test kontrolünün okuduğu dosyaların geçici kopyası + geçerli onay. */
function fixture(approval: unknown | null = validApproval()): string {
  const dir = mkdtempSync(join(tmpdir(), 'eko-closed-test-'));
  for (const rel of ['functions/src/config.ts', 'functions/src/lib/closedTest.ts', 'functions/src/lib/http.ts', 'firestore.rules', 'storage.rules']) {
    mkdirSync(dirname(join(dir, rel)), { recursive: true });
    cpSync(resolve(root, rel), join(dir, rel));
  }
  if (approval !== null) put(dir, 'docs/legal/closed-test-approval.json', typeof approval === 'string' ? approval : JSON.stringify(approval));
  return dir;
}
function put(dir: string, rel: string, body: string) {
  mkdirSync(dirname(join(dir, rel)), { recursive: true });
  writeFileSync(join(dir, rel), body);
}
function edit(dir: string, rel: string, from: string | RegExp, to: string) {
  const s = readFileSync(join(dir, rel), 'utf8').replace(/\r\n/g, '\n');
  const out = s.replace(from, to);
  assert.notEqual(out, s, `düzenleme uygulanamadı: ${rel}`);
  writeFileSync(join(dir, rel), out);
}
function validApproval(): Record<string, unknown> {
  return {
    scope: 'closed-test',
    projectId: LIVE,
    approvedBy: 'Test Yetkili',
    approvedAt: '2026-12-04',
    acknowledgements: { publicSignupDisabled: true, testersOnly: true, notPublicRelease: true },
  };
}
const NOW = '2026-12-05T00:00:00Z';
function run(dir: string, projectId = LIVE) {
  try {
    return guard.checkClosedTest(dir, { projectId, now: NOW });
  } finally {
    rmSync(dir, { recursive: true, force: true });
  }
}
const blocked = (dir: string, re: RegExp, projectId = LIVE) => {
  const r = run(dir, projectId);
  assert.equal(r.ok, false);
  assert.ok(r.problems.some((p) => re.test(p)), r.problems.join('\n'));
};

/** Kaynaktaki sorunlar: yerelde panel derlemesi varsa eklenen derleme sorunları sayılmaz (sayı her makinede aynı). */
const sourceProblems = () =>
  guard.checkLegalRelease(root, { projectId: LIVE }).problems.filter((p) => !p.includes('admin/build/web') && !p.startsWith('Yönetici paneli derlemesi'));

describe('Kapalı test — yayın kontrolü modu', () => {
  test('normal mod DEĞİŞMEDİ: gerçek depo hâlâ 35 sorunla engelleniyor', () => {
    const r = guard.checkLegalRelease(root, { projectId: LIVE });
    assert.equal(r.ok, false);
    assert.equal(sourceProblems().length, 35);
  });

  test('mod seçimi: varsayılan release; --closed-test veya EKO_DEPLOY_MODE=closed-test; bilinmeyen değer → hata', () => {
    assert.deepEqual(guard.resolveMode([], {}), { mode: 'release' });
    assert.deepEqual(guard.resolveMode(['--closed-test'], {}), { mode: 'closed-test' });
    assert.deepEqual(guard.resolveMode([], { EKO_DEPLOY_MODE: 'closed-test' }), { mode: 'closed-test' });
    assert.ok(guard.resolveMode([], { EKO_DEPLOY_MODE: 'release-skip' }).error);
    assert.ok(guard.resolveMode(['--closed-test'], { EKO_DEPLOY_MODE: 'x' }).error);
  });

  test('geçerli kod + geçerli onay → geçer (gerçek depodaki kod kopyasıyla)', () => {
    const r = run(fixture());
    assert.deepEqual(r.problems, []);
    assert.equal(r.ok, true);
  });

  // 2026-12-05: kullanıcı onay dosyasını 2026-12-04'te açık beyanıyla oluşturdu → "dosya yok" anlık durum testi yerine
  // ortamdan bağımsız kural: gerçek onay dosyası git DIŞINDA; varsa geçerli olmalı, yoksa dağıtım engellenir.
  // (Onaysız engelleme ayrıca depo kopyasıyla `fixture(null)` testinde doğrulanır.)
  test('gerçek depo: onay dosyası git dışında; varsa geçerli, yoksa engellenir', () => {
    assert.ok(src('.gitignore').split('\n').includes('docs/legal/closed-test-approval.json'));
    const approvalProblems = guard
      .checkClosedTest(root, { projectId: LIVE, now: NOW })
      .problems.filter((p) => /Kapalı test onayı|closed-test-approval\.json/.test(p));
    if (existsSync(resolve(root, 'docs/legal/closed-test-approval.json'))) assert.deepEqual(approvalProblems, []);
    else assert.ok(approvalProblems.some((p) => /Kapalı test onayı kaydedilmedi/.test(p)));
  });

  test('yalnızca gerçek proje: emulator, başka proje, belirsiz → engellenir', () => {
    blocked(fixture(), /yalnızca "your-firebase-project-id"/, 'demo-eko-okur');
    blocked(fixture(), /yalnızca "your-firebase-project-id"/, 'eko-okur-staging');
    blocked(fixture(), /Hedef proje belirlenemedi/, '');
  });

  test('kodda kapı kapalı veya proje farklı → engellenir', () => {
    let d = fixture();
    edit(d, 'functions/src/config.ts', 'enabled: true', 'enabled: false');
    blocked(d, /CLOSED_TEST.enabled = false/);
    d = fixture();
    edit(d, 'functions/src/config.ts', "projectId: 'your-firebase-project-id' }", "projectId: 'baska' }");
    blocked(d, /CLOSED_TEST.projectId/);
    d = fixture();
    edit(d, 'functions/src/lib/http.ts', /\n\s+requireClosedTestAccess\(req\);/, '');
    blocked(d, /sarmalayıcısı kapalı test kapısını çağırmıyor/);
  });

  test('Firestore kapısı kaldırılır/gevşetilirse veya Storage açılırsa → engellenir', () => {
    let d = fixture();
    edit(d, 'firestore.rules', 'request.auth != null && closedTestOk();', 'request.auth != null;');
    blocked(d, /signedIn\(\) kapalı test kapısını kullanmıyor/);
    d = fixture();
    edit(d, 'firestore.rules', 'request.auth.token.tester == true ||', 'true ||');
    blocked(d, /closedTestOk kapısı bulunamadı/);
    d = fixture();
    edit(d, 'storage.rules', /allow read, write: if false;\n    \}\n  \}\n\}/, 'allow read: if request.auth != null;\n    }\n  }\n}');
    blocked(d, /storage.rules: istemci erişimi tamamen kapalı değil/);
  });

  test('panel emulator derlemesi → engellenir; release → geçer', () => {
    let d = fixture();
    put(d, 'admin/build/web/eko-admin-build.json', JSON.stringify({ mode: 'emulator' }));
    blocked(d, /Yönetici paneli derlemesi release değil/);
    d = fixture();
    put(d, 'admin/build/web/eko-admin-build.json', '﻿' + JSON.stringify({ mode: 'release' }));
    assert.equal(run(d).ok, true);
  });

  test('onay: eksik/bozuk/yanlış kapsam/proje/kişi/tarih/teyit/süre → her biri ayrı engeller', () => {
    blocked(fixture(null), /onayı kaydedilmedi/);
    blocked(fixture('{bozuk'), /geçersiz JSON/);
    const cases: Array<[(a: Record<string, unknown>) => void, RegExp]> = [
      [(a) => (a.scope = 'release'), /scope "closed-test" değil/],
      [(a) => (a.projectId = 'demo-eko-okur'), /projectId/],
      [(a) => (a.approvedBy = '[Ad Soyad]'), /approvedBy/],
      [(a) => delete a.approvedBy, /approvedBy/],
      [(a) => (a.approvedAt = '2027-01-01'), /approvedAt/],
      [(a) => (a.approvedAt = 'dün'), /approvedAt/],
      [(a) => (a.validUntil = '2026-12-01'), /süresi dolmuş/],
      [(a) => ((a.acknowledgements as Record<string, unknown>).publicSignupDisabled = false), /publicSignupDisabled/],
      [(a) => ((a.acknowledgements as Record<string, unknown>).testersOnly = 'true'), /testersOnly/],
      [(a) => delete (a.acknowledgements as Record<string, unknown>).notPublicRelease, /notPublicRelease/],
      [(a) => delete a.acknowledgements, /publicSignupDisabled/],
    ];
    for (const [mutate, re] of cases) {
      const a = validApproval();
      mutate(a);
      blocked(fixture(a), re);
    }
    const ok = validApproval();
    ok.validUntil = '2027-03-01';
    assert.equal(run(fixture(ok)).ok, true);
  });

  test('örnek onay dosyası kendi başına GEÇMEZ; gerçek onay dosyası git dışında', () => {
    const ex = src('docs/legal/closed-test-approval.example.json');
    blocked(fixture(ex), /approvedBy|approvedAt|publicSignupDisabled/);
    assert.match(src('.gitignore'), /^docs\/legal\/closed-test-approval\.json$/m);
  });
});

describe('Kapalı test — dağıtım betiği (kaynak denetimi; çalıştırılmaz)', () => {
  const ps = src('scripts/deploy-closed-test.ps1');
  test('yalnızca gerçek proje; kapalı test modu; önce kontrol', () => {
    assert.match(ps, /\$Project = 'your-firebase-project-id'/);
    assert.match(ps, /\$env:EKO_DEPLOY_MODE = 'closed-test'/);
    assert.ok(ps.indexOf('legal-release-check.js --closed-test') < ps.indexOf('firebase deploy --project'));
    assert.doesNotMatch(ps, /--force|--except|EKO_DEPLOY_MODE = '(?!closed-test)/);
  });
  test('kurallar, kapı belgesi canlıda doğrulanmadan dağıtılmaz', () => {
    const rules = ps.slice(ps.indexOf("'rules' {"), ps.indexOf("'functions' {"));
    assert.ok(rules.indexOf('--require-enabled') >= 0 && rules.indexOf('--require-enabled') < rules.indexOf('$targets'));
    assert.match(rules, /\$LASTEXITCODE -ne 0\) \{ throw/);
  });
  test('Hosting yalnızca yönetici paneli (uygulama web sürümü yok); emulator değişkenleri reddedilir', () => {
    const fb = JSON.parse(src('firebase.json')) as { hosting: { public: string } | unknown[] };
    assert.ok(!Array.isArray(fb.hosting));
    assert.equal((fb.hosting as { public: string }).public, 'admin/build/web');
    assert.match(ps, /FIRESTORE_EMULATOR_HOST/);
  });
  test('package.json betikleri', () => {
    const pkg = JSON.parse(src('functions/package.json')) as { scripts: Record<string, string> };
    assert.equal(pkg.scripts['closed-test:live'], 'npm run build && node lib/scripts/closed-test.js --live');
    assert.equal(pkg.scripts['closed-test:emulator'], 'npm run build && node lib/scripts/closed-test.js --emulator');
  });
});

// ---------------- Taslak hukuki sayfalar kapalı test Hosting paketine GİRMEZ (2026-12-04) ----------------
// eslint-disable-next-line @typescript-eslint/no-require-imports
const hosting = require(resolve(root, 'scripts/closed-test-hosting.js')) as {
  LEGAL_PAGES: string[];
  findLegalArtifacts: (dir: string) => string[];
  stripLegalPages: (dir: string) => string[];
};
const PAGE = (doc: string) => `<html><head><meta name="eko-legal-status" content="draft"><meta name="eko-legal-document" content="${doc}"></head><body class="draft">TASLAK</body></html>`;

/** Geçici `<tmp>/admin/build/web` (+ istenirse kaynak `<tmp>/admin/web`) — derleme çıktısı benzeri. */
function fakeAdminBuild(opts: { pages?: boolean; mode?: string; extraHtml?: string } = {}): { root: string; web: string } {
  const r = mkdtempSync(join(tmpdir(), 'eko-ct-hosting-'));
  const web = join(r, 'admin', 'build', 'web');
  mkdirSync(web, { recursive: true });
  writeFileSync(join(web, 'index.html'), '<html><body>panel</body></html>');
  writeFileSync(join(web, 'main.dart.js'), 'main(){}');
  writeFileSync(join(web, 'eko-admin-build.json'), JSON.stringify({ mode: opts.mode ?? 'release' }));
  if (opts.pages !== false) {
    for (const p of hosting.LEGAL_PAGES) {
      mkdirSync(join(web, p), { recursive: true });
      writeFileSync(join(web, p, 'index.html'), PAGE(p));
      // kaynak klasör (admin/web) — strip DOKUNMAMALI
      mkdirSync(join(r, 'admin', 'web', p), { recursive: true });
      writeFileSync(join(r, 'admin', 'web', p, 'index.html'), PAGE(p));
    }
  }
  if (opts.extraHtml) {
    mkdirSync(dirname(join(web, opts.extraHtml)), { recursive: true });
    writeFileSync(join(web, opts.extraHtml), '<div data-legal-version="2026-11-v1">TASLAK</div>');
  }
  return { root: r, web };
}
const exists = (p: string) => require('node:fs').existsSync(p) as boolean;

describe('Kapalı test — taslak hukuki sayfalar Hosting paketine girmez', () => {
  test('strip: üç hukuki sayfa YALNIZCA derleme çıktısından silinir; panel dosyaları ve kaynak admin/web korunur', () => {
    const { root: r, web } = fakeAdminBuild();
    try {
      assert.deepEqual(hosting.findLegalArtifacts(web).sort(), ['gizlilik/', 'hesap-silme/', 'kullanim-kosullari/']);
      assert.deepEqual(hosting.stripLegalPages(web).sort(), ['gizlilik/', 'hesap-silme/', 'kullanim-kosullari/']);
      assert.deepEqual(hosting.findLegalArtifacts(web), []);
      for (const p of hosting.LEGAL_PAGES) {
        assert.equal(exists(join(web, p)), false);
        assert.equal(exists(join(r, 'admin', 'web', p, 'index.html')), true, 'kaynak sayfa silinmemeli');
      }
      for (const f of ['index.html', 'main.dart.js', 'eko-admin-build.json']) assert.equal(exists(join(web, f)), true);
      assert.deepEqual(hosting.stripLegalPages(web), []); // tekrar çalıştırma güvenli
    } finally {
      rmSync(r, { recursive: true, force: true });
    }
  });

  test('strip yalnızca admin/build/web kabul eder (kaynak klasöre / başka klasöre uygulanamaz)', () => {
    const { root: r } = fakeAdminBuild();
    try {
      assert.throws(() => hosting.stripLegalPages(join(r, 'admin', 'web')), /Yalnızca admin.build.web/);
      assert.throws(() => hosting.stripLegalPages(r), /Yalnızca admin.build.web/);
      assert.throws(() => hosting.stripLegalPages(resolve(root, 'admin/web')), /Yalnızca admin.build.web/);
      for (const p of hosting.LEGAL_PAGES) assert.equal(exists(join(r, 'admin', 'web', p, 'index.html')), true);
    } finally {
      rmSync(r, { recursive: true, force: true });
    }
  });

  test('başka bir yerde hukuki/taslak işaretli HTML kalırsa strip hata verir (sessizce yayımlanmaz)', () => {
    const { root: r, web } = fakeAdminBuild({ extraHtml: 'eski/gizlilik.html' });
    try {
      assert.throws(() => hosting.stripLegalPages(web), /hukuki.taslak içerik kaldı: eski.gizlilik\.html/);
    } finally {
      rmSync(r, { recursive: true, force: true });
    }
  });

  test('kapalı test kontrolü: derlemede hukuki sayfa varsa ENGELLER; strip sonrası geçer', () => {
    const d = fixture();
    const { root: r, web } = fakeAdminBuild();
    try {
      cpSync(join(r, 'admin'), join(d, 'admin'), { recursive: true });
      const before = guard.checkClosedTest(d, { projectId: LIVE, now: NOW });
      assert.equal(before.ok, false);
      assert.ok(before.problems.some((p) => /Panel derlemesinde hukuki.taslak sayfa var/.test(p)), before.problems.join('\n'));
      hosting.stripLegalPages(join(d, 'admin', 'build', 'web'));
      assert.deepEqual(guard.checkClosedTest(d, { projectId: LIVE, now: NOW }).problems, []);
      void web;
    } finally {
      rmSync(d, { recursive: true, force: true });
      rmSync(r, { recursive: true, force: true });
    }
  });

  test('istisna NORMAL yayında kullanılamaz: sayfası çıkarılmış derleme + kapalı test onayı normal kontrolü GEÇEMEZ', () => {
    const d = fixture(); // geçerli kapalı test onayı içerir
    const { root: r } = fakeAdminBuild({ pages: false });
    try {
      cpSync(join(r, 'admin'), join(d, 'admin'), { recursive: true });
      assert.equal(guard.checkClosedTest(d, { projectId: LIVE, now: NOW }).ok, true);
      const normal = guard.checkLegalRelease(d, { projectId: LIVE });
      assert.equal(normal.ok, false);
      for (const p of hosting.LEGAL_PAGES) {
        assert.ok(normal.problems.some((x) => x.includes(`Gerekli hukuki sayfa eksik: admin/build/web/${p}/index.html`)), p);
      }
      assert.ok(normal.problems.some((x) => /Yayın onayı kaydedilmedi/.test(x)), 'kapalı test onayı yayın onayı yerine geçmemeli');
      // mod seçimi: onay dosyası modu değiştirmez; yalnızca açık bayrak/ortam değişkeni
      assert.deepEqual(guard.resolveMode([], {}), { mode: 'release' });
    } finally {
      rmSync(d, { recursive: true, force: true });
      rmSync(r, { recursive: true, force: true });
    }
  });

  test('gerçek depo: hukuki kaynak sayfalar yerinde ve DEĞİŞMEDİ (hâlâ taslak); normal kontrol 35 sorun', () => {
    for (const p of hosting.LEGAL_PAGES) assert.match(src(`admin/web/${p}/index.html`), /TASLAK|class="draft"/);
    assert.equal(sourceProblems().length, 35);
  });

  test('dağıtım betiği: strip, yayın kontrolünden ÖNCE ve yalnızca release derlemede; Hosting öncesi ayrıca --check', () => {
    const ps = src('scripts/deploy-closed-test.ps1');
    const body = ps.slice(ps.indexOf('try {')); // açıklama satırları hariç, çalışan kod
    assert.ok(body.length > 100);
    const iRelease = body.indexOf('check-admin-web-build.js --expect release');
    const iStrip = body.indexOf('closed-test-hosting.js --strip');
    const iGuard = body.indexOf('legal-release-check.js --closed-test');
    assert.ok(iRelease > 0 && iRelease < iStrip && iStrip < iGuard, 'sıra: release doğrulama → strip → kontrol');
    const h = ps.slice(ps.indexOf("'hosting' {"));
    assert.ok(h.indexOf('closed-test-hosting.js --check') < h.indexOf("$targets = 'hosting'"));
    assert.doesNotMatch(ps, /Remove-Item[^\n]*admin[\/]web/);
    // firebase.json normal yayın akışı DEĞİŞMEDİ (strip yalnızca kapalı test betiğinde)
    assert.doesNotMatch(src('firebase.json'), /closed-test-hosting/);
  });
});
