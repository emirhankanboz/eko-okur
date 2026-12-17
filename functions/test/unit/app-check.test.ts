/**
 * Firebase App Check — sunucu altyapısı (2026-12-05). Zorunluluk VARSAYILAN KAPALI; yalnızca APP_CHECK_ENFORCE=true ile
 * ve emulator DIŞINDA açılır. Tüm callable'lar tek sarmalayıcıdan (callableWithAccess) geçtiği için hepsini kapsar.
 */
import { describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { appCheckEnforced, appCheckStatus } from '../../src/lib/http';

const read = (p: string) => readFileSync(resolve(process.cwd(), p), 'utf8').replace(/\r\n/g, '\n');

describe('App Check (Functions)', () => {
  test('zorunluluk varsayılan kapalı; yalnızca APP_CHECK_ENFORCE=true ve emulator dışında açık', () => {
    assert.equal(appCheckEnforced({}), false);
    assert.equal(appCheckEnforced({ APP_CHECK_ENFORCE: 'false' }), false);
    assert.equal(appCheckEnforced({ APP_CHECK_ENFORCE: '1' }), false);
    assert.equal(appCheckEnforced({ APP_CHECK_ENFORCE: 'TRUE' }), false);
    assert.equal(appCheckEnforced({ APP_CHECK_ENFORCE: 'true' }), true);
    assert.equal(appCheckEnforced({ APP_CHECK_ENFORCE: 'true', FUNCTIONS_EMULATOR: 'true' }), false, 'emulator asla');
  });

  test('izleme durumu yalnızca verified/missing (kişisel veri yok)', () => {
    assert.equal(appCheckStatus({ app: undefined }), 'missing');
    assert.equal(appCheckStatus({ app: { appId: '1:1:android:x', token: {} as never } }), 'verified');
  });

  test('tek callable sarmalayıcısı resmî enforceAppCheck seçeneğini bayraktan alır ve durumu loglar', () => {
    const src = read('src/lib/http.ts');
    assert.match(src, /onCall<T>\(\{ region: REGION, cors: true, maxInstances: 10, enforceAppCheck: appCheckEnforced\(\) \}/);
    assert.match(src, /logger\.info\('appCheck', \{ appCheck: appCheckStatus\(req\) \}\);/);
    assert.equal((src.match(/onCall</g) ?? []).length, 1, 'başka onCall tanımı yok');
    // Kapalı test kapısı ve hata maskeleme aynen.
    assert.match(src, /requireClosedTestAccess\(req\);/);
  });

  test('kaynakta APP_CHECK_ENFORCE=true sabitlenmemiş (zorunluluk yalnızca bilinçli dağıtım ayarıyla)', () => {
    for (const p of ['src/lib/http.ts', 'src/config.ts', 'package.json', '../firebase.json']) {
      const code = read(p).split('\n').filter((l) => !/^\s*(\*|\/\/|\/\*)/.test(l)).join('\n');
      assert.ok(!/APP_CHECK_ENFORCE\s*[=:]\s*['"]?true/.test(code), p);
    }
  });
});
