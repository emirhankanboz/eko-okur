// D2 (2026-11-28): başlatma hız sınırı — saf kural.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { checkStartRate, START_LIMIT } from '../../src/lib/rules';

test('ilk başlatma serbest; 2 sn içinde ikinci başlatma reddedilir; sonra serbest', () => {
  const t = 1_000_000;
  const a = checkStartRate(undefined, t);
  assert.equal(a.ok, true);
  assert.deepEqual(a.history, [t]);
  assert.equal(checkStartRate(a.history, t + 1_999).ok, false);
  assert.equal(checkStartRate(a.history, t + 2_000).ok, true);
});

test('10 dakikalık pencerede en çok 20 başlatma; pencere kayınca yeniden serbest', () => {
  const t0 = 5_000_000;
  let h: number[] = [];
  for (let i = 0; i < START_LIMIT.max; i++) {
    const r = checkStartRate(h, t0 + i * 3_000);
    assert.equal(r.ok, true, `başlatma ${i + 1}`);
    h = r.history;
  }
  assert.equal(checkStartRate(h, t0 + 20 * 3_000).ok, false, '21. başlatma');
  assert.equal(checkStartRate(h, t0 + START_LIMIT.windowMs + 1).ok, true, 'ilk kayıt pencereden çıkınca');
});

test('normal oyuncu (her oyun ≥ 30 sn) hiçbir zaman engellenmez', () => {
  let h: number[] = [];
  for (let i = 0; i < 200; i++) {
    const r = checkStartRate(h, 10_000_000 + i * 30_000);
    assert.equal(r.ok, true, `oyun ${i + 1}`);
    h = r.history;
  }
  assert.ok(h.length <= START_LIMIT.max);
});

test('bozuk/aşırı veri güvenli: geçersiz değerler ve gelecekteki zamanlar atılır, dizi sınırlı kalır', () => {
  const now = 50_000_000;
  const r = checkStartRate(['x', null, NaN, now + 10 * 60_000, ...Array(100).fill(now - 1_000_000)], now);
  assert.equal(r.ok, true);
  assert.deepEqual(r.history, [now]);
  assert.equal(checkStartRate('bozuk', now).ok, true);
});

// D4 (2026-11-28): beklenmeyen hata logu kişisel veri/token/bağlantı içermez.
import { safeErrorSummary } from '../../src/lib/http';
test('safeErrorSummary: e-posta, Bearer/JWT, URL ve uzun kimlikler maskelenir; tür/kod korunur', () => {
  const e = Object.assign(new Error('ali.veli@example.com için Bearer abc.def hata https://x.test/a?token=1 eyJhbGciOi.eyJzdWIi.c2ln users/AbCdEfGhIjKlMnOpQrStUv'), { code: 'permission-denied' });
  const s = safeErrorSummary(e);
  const text = JSON.stringify(s);
  for (const leak of ['ali.veli@example.com', 'abc.def', 'https://x.test', 'eyJhbGciOi', 'AbCdEfGhIjKlMnOpQrStUv']) assert.ok(!text.includes(leak), leak);
  assert.equal(s.name, 'Error');
  assert.equal(s.code, 'permission-denied');
  assert.ok(String(s.message).length <= 200);
  assert.equal(safeErrorSummary('düz metin').name, 'string');
});
