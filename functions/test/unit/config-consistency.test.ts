import { test } from 'node:test';
import assert from 'node:assert/strict';
import { existsSync, readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { AVATAR_IDS, REGION } from '../../src/config';

// npm script'leri functions/ klasöründen çalışır; depo kökü bir üst klasördür.
const repoRoot = resolve(process.cwd(), '..');
const read = (p: string) => readFileSync(resolve(repoRoot, p), 'utf8');

test('Cloud Functions bölgesi Firestore ile aynı (europe-west3)', () => {
  assert.equal(REGION, 'europe-west3');
});

test('mobil uygulama ve admin paneli sunucuyla aynı Functions bölgesini kullanır', () => {
  const app = read('app/lib/core/env.dart').match(/functionsRegion\s*=\s*'([^']+)'/);
  const admin = read('admin/lib/core.dart').match(/const region\s*=\s*'([^']+)'/);
  assert.ok(app, 'app/lib/core/env.dart içinde functionsRegion bulunamadı');
  assert.ok(admin, 'admin/lib/core.dart içinde region bulunamadı');
  assert.equal(app[1], REGION);
  assert.equal(admin[1], REGION);
});

test('.firebaserc varsayılan projesi demo (emulator) olarak kalır', () => {
  const rc = JSON.parse(read('.firebaserc'));
  assert.equal(rc.projects.default, 'demo-eko-okur');
  assert.equal(rc.projects.prod, 'your-firebase-project-id');
});

test('avatar kimlikleri: sunucu (AVATAR_IDS) = Flutter (kAvatarIds) = gerçek asset dosyaları', () => {
  assert.equal(AVATAR_IDS.length, 25);
  assert.equal(AVATAR_IDS[0], 'avatar_01');
  assert.equal(AVATAR_IDS[24], 'avatar_25');
  assert.equal(new Set(AVATAR_IDS).size, AVATAR_IDS.length);
  const dart = read('app/lib/core/constants.dart').match(/for \(var i = 1; i <= (\d+); i\+\+\) 'avatar_/);
  assert.ok(dart, 'app/lib/core/constants.dart içinde kAvatarIds tanımı bulunamadı');
  assert.equal(Number(dart[1]), AVATAR_IDS.length);
  for (const id of AVATAR_IDS) {
    assert.ok(existsSync(resolve(repoRoot, `app/assets/avatars/${id}.png`)), `${id}.png bulunamadı`);
  }
});
