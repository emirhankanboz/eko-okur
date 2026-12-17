/** Kararlı test kullanıcı adı üretimi (2026-11-30): saatten bağımsız, gerçek ad filtresiyle denetlenmiş, benzersiz. */
import { describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { USERNAME_REGEX } from '../../src/config';
import { isInappropriateName } from '../../src/lib/nameFilter';
import { safeTestUsername } from '../integration/testNames';

describe('Test kullanıcı adları', () => {
  test('20.000 ad: hepsi geçerli, filtreye takılmıyor, benzersiz', () => {
    const seen = new Set<string>();
    for (let i = 0; i < 20_000; i++) {
      const n = safeTestUsername();
      assert.match(n, USERNAME_REGEX);
      assert.equal(isInappropriateName(n), false, n);
      assert.ok(!seen.has(n), n);
      seen.add(n);
    }
  });

  test('filtreye takılan veya geçersiz aday ATLANIR (filtre gevşetilmez); tekrar verilen ad atlanır', () => {
    const queue = ['or0spu12', 'ABC!!', 'a1b2c3d4e5f6', 'a1b2c3d4e5f6', '0f0f0f0f'];
    assert.equal(isInappropriateName('t_or0spu12'), true, 'filtre bu adayı gerçekten reddediyor');
    const next = () => queue.shift()!;
    assert.equal(safeTestUsername('t_', next), 't_a1b2c3d4e5f6');
    assert.equal(safeTestUsername('t_', next), 't_0f0f0f0f', 'aynı aday ikinci kez verilmez');
  });

  test('eski saate bağlı üretim kaldırıldı; yardımcı ve moderasyon testi yeni üreticiyi kullanır', () => {
    const helpers = readFileSync(resolve(process.cwd(), 'test/integration/helpers.ts'), 'utf8');
    assert.ok(!helpers.includes('`t_${id}`'));
    assert.match(helpers, /const username = safeTestUsername\(\);/);
    const mod = readFileSync(resolve(process.cwd(), 'test/integration/moderation.test.ts'), 'utf8');
    assert.ok(!/username: `isik_\$\{Date\.now/.test(mod));
  });
});
