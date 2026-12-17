// Yönetici kitap silmesinde XP geri alma — saf hesaplar (2026-11-28).
import { describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { bookEarnedXp, planXpRevoke } from '../../src/lib/rules';
import { weekKey, weekKeyOfDay } from '../../src/lib/time';

describe('bookEarnedXp — miktar kalıcı ledger kaydından', () => {
  test('yalnızca bu kitabın book kategorisindeki kayıtları toplanır; ters kayıt sonrası 0; negatif olmaz', () => {
    const entries = [
      { amount: 40, category: 'book', sourceId: 'b1' },
      { amount: 60, category: 'book', sourceId: 'b2' },
      { amount: 30, category: 'quest', sourceId: 'b1' },
      { amount: 10, category: 'eco', sourceId: null },
    ];
    assert.equal(bookEarnedXp(entries, 'b1'), 40);
    assert.equal(bookEarnedXp([...entries, { amount: -40, category: 'book', sourceId: 'b1' }], 'b1'), 0);
    assert.equal(bookEarnedXp([{ amount: -5, category: 'book', sourceId: 'b1' }], 'b1'), 0);
    assert.equal(bookEarnedXp([{ amount: 'x', category: 'book', sourceId: 'b1' }], 'b1'), 0);
    assert.equal(bookEarnedXp([], 'b1'), 0);
  });
});

describe('planXpRevoke — bakiye negatif olmaz, ayrımlar korunur', () => {
  const base = { earned: 40, spendableXp: 100, totalXp: 500, bookWeekXp: 70, profileWeeklyXp: 70 };

  test('yeterli bakiye: tamamı geri alınır', () => {
    assert.deepEqual(planXpRevoke(base), {
      revokedTotal: 40, recovered: 40, unrecovered: 0, spendableXp: 60, totalXp: 460, bookWeekXp: 30, profileWeeklyXp: 30,
    });
  });

  test('yetersiz bakiye: harcanabilir 0\'da durur, kalan geri alınamaz; toplam XP yine tamamen düşer', () => {
    const p = planXpRevoke({ ...base, spendableXp: 15 });
    assert.equal(p.recovered, 15);
    assert.equal(p.unrecovered, 25);
    assert.equal(p.spendableXp, 0);
    assert.equal(p.totalXp, 460);
    assert.equal(planXpRevoke({ ...base, spendableXp: 0 }).unrecovered, 40);
  });

  test('hiçbir değer negatife inmez; farklı hafta (null) dokunulmaz', () => {
    const p = planXpRevoke({ earned: 40, spendableXp: -3, totalXp: 10, bookWeekXp: 5, profileWeeklyXp: null });
    assert.equal(p.spendableXp, 0);
    assert.equal(p.totalXp, 0);
    assert.equal(p.revokedTotal, 10);
    assert.equal(p.bookWeekXp, 0);
    assert.equal(p.profileWeeklyXp, null);
    assert.deepEqual(planXpRevoke({ ...base, earned: 0 }).recovered, 0);
  });
});

test('weekKeyOfDay: gün anahtarının haftası weekKey ile aynı; geçersizde null', () => {
  assert.equal(weekKeyOfDay('2026-11-28'), weekKey(new Date('2026-11-28T12:00:00+03:00')));
  assert.equal(weekKeyOfDay('2026-11-30'), weekKey(new Date('2026-11-30T00:30:00+03:00')));
  assert.equal(weekKeyOfDay('2026-01-04'), '2026-W01');
  assert.equal(weekKeyOfDay(undefined), null);
  assert.equal(weekKeyOfDay('28.11.2026'), null);
});

// 2026-11-28 BİLİNÇLİ DEĞİŞİKLİK: kullanıcı silmesi artık XP'yi geri alır (önceki beklenti "kullanıcı silmesi geri alma
// yapmaz" idi). Yönetici silmesinde geri alma isteğe bağlı ve varsayılan kapalı kalır; XP'siz yönetici silmesi XP'ye dokunmaz.
test('kaynak denetimi: yönetici XP geri alma varsayılan kapalı; kullanıcı silmesi geri alır; miktar istemciden alınmaz', () => {
  const admin = readFileSync(resolve(process.cwd(), 'src/callable/admin.ts'), 'utf8');
  assert.match(admin, /if \(d\.revokeXp === true\)/);
  assert.doesNotMatch(admin, /d\.amount\b|d\.xpAmount\b/);
  const books = readFileSync(resolve(process.cwd(), 'src/callable/books.ts'), 'utf8');
  assert.match(books, /return deleteBookRevokingXp\(uid, id, \{ by: 'user' \}\);/);
  const soft = books.slice(books.indexOf('export async function softDeleteBook'), books.indexOf('// ---------------- Yönetici: kitap silme + XP'));
  assert.doesNotMatch(soft, /spendableXp|totalXp|ledger/, "XP'siz yönetici silmesi XP alanlarına dokunmaz");
  const index = readFileSync(resolve(process.cwd(), 'src/index.ts'), 'utf8');
  assert.match(index, /adminBookXpPreview/);
});
