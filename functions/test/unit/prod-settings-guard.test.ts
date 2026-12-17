/**
 * D2 (2026-11-30): teste özel gevşetmeler (havuz TTL 0, başlatma aralığı 0) YALNIZCA `demo-eko-okur-isolated-test`
 * projesinde etkinleşebilir; geliştirme emulator'ı (demo-eko-okur), üretim eşdeğeri test projesi ve canlı proje
 * (your-firebase-project-id) asla bu kimliği kullanmaz.
 */
import { describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { checkStartRate, START_LIMIT } from '../../src/lib/rules';
import { POOL_TTL_MS } from '../../src/lib/questionPool';

const read = (p: string) => readFileSync(resolve(process.cwd(), p), 'utf8').replace(/\r\n/g, '\n').replace(/^﻿/, '');

describe('D2 — üretim ayarları ve test gevşetmesi koruması', () => {
  test('canlı değerler: havuz 5 dk; başlatma 2 sn aralık, 10 dk\'da 20', () => {
    assert.equal(POOL_TTL_MS, 5 * 60 * 1000);
    assert.deepEqual({ ...START_LIMIT }, { minGapMs: 2_000, windowMs: 600_000, max: 20 });
  });

  test('gevşetme koşulu birebir eşitlik ve yalnızca izole test proje kimliği', () => {
    const pool = read('src/lib/questionPool.ts');
    const rate = read('src/lib/startRate.ts');
    assert.match(pool, /const ISOLATED_TEST = process\.env\.GCLOUD_PROJECT === 'demo-eko-okur-isolated-test';/);
    assert.match(rate, /process\.env\.GCLOUD_PROJECT === 'demo-eko-okur-isolated-test' \? \{ \.\.\.START_LIMIT, minGapMs: 0 \} : START_LIMIT/);
    for (const src of [pool, rate]) {
      // Kimlik kodda tam bir kez geçer (yorumlar hariç): başka bir koşulda gevşetme yok.
      const code = src.split('\n').filter((l) => !/^\s*(\*|\/\/|\/\*)/.test(l)).join('\n');
      assert.equal((code.match(/demo-eko-okur-isolated-test/g) ?? []).length, 1);
      assert.ok(!/startsWith\('demo-'\)|includes\('isolated'\)/.test(src), 'genişletilmiş eşleşme yok');
    }
  });

  test('geliştirme emulator\'ı, varsayılan proje ve canlı proje izole test kimliğini kullanmaz', () => {
    const rc = JSON.parse(read('../.firebaserc')) as { projects: Record<string, string> };
    assert.equal(rc.projects.default, 'demo-eko-okur');
    assert.equal(rc.projects.prod, 'your-firebase-project-id');
    assert.ok(!Object.values(rc.projects).includes('demo-eko-okur-isolated-test'));
    assert.match(read('../scripts/start-emulators.ps1'), /--project demo-eko-okur --import/);
    const sh = read('../scripts/test-functions-isolated.sh');
    assert.match(sh, /--project demo-eko-okur-prodlike-test/, 'üretim eşdeğeri ayrı çalıştırma var');
    assert.match(sh, /TEST_PROJECT_ID=demo-eko-okur-prodlike-test/);
  });

  test('saf kural: 2 sn içinde ikinci başlatma ve pencere dolunca ret; reddedilen kayıt eklemez', () => {
    const t = 10_000_000;
    let h = checkStartRate([], t);
    assert.equal(h.ok, true);
    const r = checkStartRate(h.history, t + 1_999);
    assert.equal(r.ok, false);
    assert.equal(r.history.length, 1);
    h = checkStartRate(h.history, t + 2_000);
    assert.equal(h.ok, true);
    const full = Array.from({ length: 20 }, (_, i) => t + i * 10_000);
    assert.equal(checkStartRate(full, t + 200_000 + 5_000).ok, false);
    assert.equal(checkStartRate(full, t + 600_000 + 1).ok, true, 'en eski kayıt pencereden çıkınca hak açılır');
  });
});
