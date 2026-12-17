import { test } from 'node:test';
import assert from 'node:assert/strict';
import { matchCachedRequest } from '../../src/lib/rules';

test('idempotency: aynı requestId + aynı işlem türü önceki sonucu döndürür', () => {
  const result = { bookId: 'b1', xpGranted: 50 };
  assert.deepEqual(matchCachedRequest({ kind: 'addBook', result }, 'addBook'), { ok: true, result });
  // Sonuç falsy/null olsa bile önbellek isabeti sayılır
  assert.deepEqual(matchCachedRequest({ kind: 'eco', result: null }, 'eco'), { ok: true, result: null });
});

test('idempotency: aynı requestId + farklı işlem türü reddedilir, alakasız sonuç sızmaz', () => {
  const pairs: [string, string][] = [
    ['addBook', 'redeem'],
    ['addBook', 'eco'],
    ['eco', 'addBook'],
    ['eco', 'redeem'],
    ['redeem', 'addBook'],
    ['redeem', 'eco'],
  ];
  for (const [stored, expected] of pairs) {
    const m = matchCachedRequest({ kind: stored, result: { secret: stored } }, expected);
    assert.equal(m.ok, false, `${stored} → ${expected}`);
    assert.ok(!('result' in m), 'uyumsuz kayıtta sonuç döndürülmemeli');
    if (!m.ok) assert.equal(m.storedKind, stored);
  }
});

test('idempotency: kind alanı eksik/geçersiz kayıt güvenli tarafta kalır (fail-closed)', () => {
  assert.deepEqual(matchCachedRequest({ result: { x: 1 } }, 'addBook'), { ok: false, storedKind: null });
  assert.deepEqual(matchCachedRequest({ kind: 42, result: 1 }, 'eco'), { ok: false, storedKind: null });
  assert.deepEqual(matchCachedRequest({}, 'redeem'), { ok: false, storedKind: null });
  // Büyük/küçük harf farkı da farklı işlem sayılır
  assert.equal(matchCachedRequest({ kind: 'AddBook', result: 1 }, 'addBook').ok, false);
});
