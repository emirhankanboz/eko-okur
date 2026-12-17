/**
 * N-1 / N-2 (2026-11-28): yönetici paneli web derlemesi.
 * - Hosting deploy'u yalnızca `-Mode release` işaretli ve sonradan değişmemiş derlemeyi kabul eder (emulator test derlemesi
 *   canlıya yüklenemez) → firebase.json hosting.predeploy + scripts/check-admin-web-build.js.
 * - Derleme betiği iki modda da --release + yerel CanvasKit kullanır; --profile KULLANMAZ (FlutterFire profile hatası).
 */
import { describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, resolve } from 'node:path';

const root = resolve(process.cwd(), '..');
const read = (p: string) => readFileSync(resolve(root, p), 'utf8').replace(/\r\n/g, '\n').replace(/^﻿/, '');
// eslint-disable-next-line @typescript-eslint/no-require-imports
const { checkAdminWebBuild } = require(resolve(root, 'scripts/check-admin-web-build.js')) as {
  checkAdminWebBuild: (dir: string, expect: string) => { ok: boolean; message: string };
};

function fakeBuild(mode: string, opts: { tamper?: boolean; noMarker?: boolean; badJson?: boolean } = {}) {
  const dir = mkdtempSync(join(tmpdir(), 'eko-admin-build-'));
  const js = 'main(){}';
  writeFileSync(join(dir, 'main.dart.js'), js);
  if (!opts.noMarker) {
    const sha = createHash('sha256').update(js).digest('hex');
    writeFileSync(join(dir, 'eko-admin-build.json'), opts.badJson ? '{' : '﻿' + JSON.stringify({ mode, mainDartJsSha256: sha }));
  }
  if (opts.tamper) writeFileSync(join(dir, 'main.dart.js'), js + '//değişti');
  return dir;
}

describe('Yönetici web derlemesi işaret denetimi (Hosting predeploy)', () => {
  test('release derlemesi release beklentisini geçer; emulator derlemesi reddedilir', () => {
    const rel = fakeBuild('release');
    const emu = fakeBuild('emulator');
    try {
      assert.equal(checkAdminWebBuild(rel, 'release').ok, true);
      const r = checkAdminWebBuild(emu, 'release');
      assert.equal(r.ok, false);
      assert.match(r.message, /canlıya yüklenemez/);
      assert.equal(checkAdminWebBuild(emu, 'emulator').ok, true);
    } finally {
      rmSync(rel, { recursive: true, force: true });
      rmSync(emu, { recursive: true, force: true });
    }
  });

  test('işaret dosyası yok / bozuk / derleme sonradan değişmiş / geçersiz beklenti → reddedilir', () => {
    const dirs = [fakeBuild('release', { noMarker: true }), fakeBuild('release', { badJson: true }), fakeBuild('release', { tamper: true })];
    try {
      for (const d of dirs) assert.equal(checkAdminWebBuild(d, 'release').ok, false, d);
      assert.equal(checkAdminWebBuild(dirs[0], 'canli').ok, false);
    } finally {
      for (const d of dirs) rmSync(d, { recursive: true, force: true });
    }
  });

  test('firebase.json: Hosting predeploy denetimi release bekler; panel kökü ve SPA yönlendirmesi aynı', () => {
    const fb = JSON.parse(read('firebase.json')) as { hosting: { public: string; predeploy: string[]; rewrites: unknown[] } };
    assert.equal(fb.hosting.public, 'admin/build/web');
    // T-9 (2026-11-30): derleme denetimine ek olarak hukuki yayın kontrolü (ikisi de zorunlu, sıra sabit).
    assert.deepEqual(fb.hosting.predeploy, [
      'node "$PROJECT_DIR/scripts/check-admin-web-build.js" --expect release',
      'node "$PROJECT_DIR/scripts/legal-release-check.js"',
    ]);
    assert.deepEqual(fb.hosting.rewrites, [{ source: '**', destination: '/index.html' }]);
  });

  test('derleme betiği: iki mod --release + --no-web-resources-cdn; --profile yok; emulator modu yerel bayrak verir', () => {
    const ps = read('scripts/build-admin-web.ps1');
    assert.match(ps, /\$common = @\('build', 'web', '--release', '--no-web-resources-cdn'\)/);
    assert.match(ps, /--dart-define=USE_EMULATOR=true --dart-define=LOCAL_EMULATOR_RELEASE=true/);
    assert.ok(!/flutter build web --profile/.test(ps) && !/'--profile'/.test(ps), 'profile derleme kullanılmamalı');
    assert.match(ps, /useLocalCanvasKit/);
    assert.match(ps, /family -eq 'Roboto'/);
    assert.match(ps, /node scripts\/check-admin-web-build\.js --expect \$Mode/);
    assert.ok(!/firebase deploy/.test(ps), 'betik deploy yapmaz');
  });

  test('panel: Roboto gömülü (lisansıyla); yerel emulator derlemesi oturumu saklamaz', () => {
    const pub = read('admin/pubspec.yaml');
    assert.match(pub, /family: Roboto\n\s+fonts:\n\s+- asset: assets\/fonts\/roboto\/Roboto-Regular\.ttf/);
    assert.match(pub, /assets\/fonts\/roboto\/LICENSE\.txt/);
    assert.match(read('admin/assets/fonts/roboto/LICENSE.txt'), /Apache License/);
    const core = read('admin/lib/core.dart');
    assert.match(core, /final localRelease = kReleaseMode && localEmulatorRelease;/);
    assert.match(core, /if \(localRelease\) await clearPersistedAuthSession\(\);\n\s+await Firebase\.initializeApp/);
    assert.match(core, /if \(localRelease\) await FirebaseAuth\.instance\.setPersistence\(Persistence\.NONE\);/);
    assert.match(core, /pageHost: Uri\.base\.host/);
  });
});
