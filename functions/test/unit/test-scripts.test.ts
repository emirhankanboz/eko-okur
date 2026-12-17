/**
 * Test çalıştırma komutlarının güvenliği (2026-11-28). `npm run test:emulator` artık canlı proje/varsayılan portlar ve
 * ortak TEMP ile emulator AÇMAZ; izole betiğe (`scripts/test-functions-isolated.ps1` → `.sh`) yönlendirilir.
 * Kök neden: Storage emulator'ı blob'larını `<TEMP>/firebase/storage/blobs` altında tutar ve kapanışta siler; ortak
 * TEMP canlı emulator'ın dosyalarını silmişti (PROJECT_HANDOFF.md §0.3.13).
 */
import { describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { readdirSync, readFileSync } from 'node:fs';
import { resolve } from 'node:path';

const read = (p: string) => readFileSync(resolve(process.cwd(), p), 'utf8').replace(/\r\n/g, '\n');

describe('Test çalıştırma komutları', () => {
  test('npm run test:emulator izole başlatıcıya yönlendirilir; canlı proje ile emulator açmaz', () => {
    const pkg = JSON.parse(read('package.json')) as { scripts: Record<string, string> };
    const cmd = pkg.scripts['test:emulator'];
    assert.equal(cmd, 'powershell -NoProfile -ExecutionPolicy Bypass -File ../scripts/test-functions-isolated.ps1');
    assert.ok(!/emulators:(exec|start)/.test(cmd));
    assert.ok(!/demo-eko-okur(?!-isolated)/.test(cmd));
    assert.ok(!/npm run build/.test(cmd), 'functions/lib (canlı emulator kodu) derlenmez');
  });

  test('Windows başlatıcısı yalnızca Git Bash kullanır (WSL bash reddedilir) ve emulator başlatmaz', () => {
    const ps = read('../scripts/test-functions-isolated.ps1');
    assert.match(ps, /Git\\bin\\bash\.exe/);
    assert.match(ps, /\\\\Windows\\\\System32\\\\/);
    assert.match(ps, /\\\\WindowsApps\\\\/);
    assert.match(ps, /test-functions-isolated\.sh/);
    assert.ok(!/emulators:|start-emulators|Stop-Process|Remove-Item/.test(ps));
    assert.match(ps, /exit \$LASTEXITCODE/);
  });

  test('izole betik: ayrı proje + ayrı portlar + ayrı TEMP + canlı Storage klasörü denetimi', () => {
    const sh = read('../scripts/test-functions-isolated.sh');
    assert.match(sh, /--project demo-eko-okur-isolated-test/);
    assert.match(sh, /TEMP="\$ISO_TMP_W" TMP="\$ISO_TMP_W" TMPDIR="\$ISO_TMP_W"/);
    assert.match(sh, /LIVE_BLOBS="\$REAL_TEMP\/firebase\/storage\/blobs"/);
    assert.match(sh, /İZOLASYON HATASI: canlı Storage geçici klasörü değişti/);
    assert.match(sh, /İZOLASYON HATASI: izole TEMP canlı TEMP ile aynı/);
    for (const live of ['"port":8080', '"port":9099', '"port":5001', '"port":9199', '"port":4400'])
      assert.ok(!sh.includes(live), `canlı port kullanılmamalı: ${live}`);
    assert.ok(!/--import|--export-on-exit|emulator-data/.test(sh.replace(/^#.*$/gm, '')), 'kalıcı veriye dokunmaz');
    assert.match(sh, /case "\$S" in "\$REAL_TEMP"\/eko-okur-itest-\*\) rm -rf/);
  });

  test('izole betik TÜM entegrasyon test dosyalarını çalıştırır (yeni dosya sessizce atlanamaz)', () => {
    const sh = read('../scripts/test-functions-isolated.sh');
    // 2026-11-30: prod-settings hem ana listede (kendini atlar) hem üretim eşdeğeri ikinci çalıştırmada geçer → tekilleştirilir.
    const listed = [...new Set([...sh.matchAll(/fn\/lib\/test\/integration\/([\w-]+)\.test\.js/g)].map((m) => m[1]))].sort();
    const onDisk = readdirSync(resolve(process.cwd(), 'test/integration'))
      .filter((f) => f.endsWith('.test.ts'))
      .map((f) => f.replace(/\.test\.ts$/, ''))
      .sort();
    assert.deepEqual(listed, onDisk);
  });
});
