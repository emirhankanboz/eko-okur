// Kitap onay sistemi (2026-11-28) — saf mantık: durum, istatistik, yinelenen kitap anahtarı, dönem tarihi, kaynak denetimi.
import { describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { applyBookChange, bookKey, bookKey2, bookMatchKeys, bookStatus, compactText, computeBookStats } from '../../src/lib/rules';
import { dateOfDayKey, periods } from '../../src/lib/time';

const src = (p: string) => readFileSync(resolve(process.cwd(), p), 'utf8');

describe('kitap durumu ve istatistik', () => {
  test('alanı olmayan eski kitap ONAYLI; bilinmeyen değer onaylı sayılmaz değil — yalnızca tanımlı durumlar', () => {
    assert.equal(bookStatus({}), 'approved');
    assert.equal(bookStatus({ status: 'approved' }), 'approved');
    assert.equal(bookStatus({ status: 'pending' }), 'pending');
    assert.equal(bookStatus({ status: 'rejected' }), 'rejected');
    assert.equal(bookStatus({ status: 'cancelled' }), 'cancelled');
    assert.equal(bookStatus(null), 'approved');
  });

  test('bekleyen / reddedilen / iptal edilen kitap güncel istatistiğe sayılmaz; onay +1, onaylı silme -1', () => {
    const books = [
      { pages: 120 }, // eski (onaylı)
      { pages: 300, status: 'approved' },
      { pages: 200, status: 'pending' },
      { pages: 200, status: 'rejected' },
      { pages: 200, status: 'cancelled' },
      { pages: 50, status: 'approved', deleted: true },
    ];
    assert.deepEqual(computeBookStats(books, 30), { active: 2, activeEligible: 2 });
    const s = { active: 2, activeEligible: 2 };
    const pending = { pages: 80, status: 'pending' };
    assert.deepEqual(applyBookChange(s, null, pending, 30), s, 'gönderim istatistiği artırmaz');
    assert.deepEqual(applyBookChange(s, pending, { ...pending, status: 'approved' }, 30), { active: 3, activeEligible: 3 });
    assert.deepEqual(applyBookChange(s, pending, { ...pending, status: 'rejected' }, 30), s);
    assert.deepEqual(applyBookChange(s, { pages: 80 }, { pages: 80, deleted: true }, 30), { active: 1, activeEligible: 1 });
    assert.deepEqual(applyBookChange(s, { pages: 80, status: 'rejected' }, { pages: 80, status: 'rejected', deleted: true }, 30), s);
  });
});

describe('yinelenen kitap anahtarı (v2)', () => {
  const same = (a: [string, string], b: [string, string]) => assert.equal(bookKey2(...a), bookKey2(...b), `${a} ~ ${b}`);
  const diff = (a: [string, string], b: [string, string]) => assert.notEqual(bookKey2(...a), bookKey2(...b), `${a} ≠ ${b}`);

  test('büyük/küçük harf, Türkçe harf, aksan, boşluk, noktalama ve görünmez karakterler aynı kitabı değiştirmez', () => {
    same(['Suç ve Ceza', 'Fyodor Dostoyevski'], ['SUÇ VE CEZA', 'fyodor dostoyevski']);
    same(['Suç ve Ceza', 'Fyodor Dostoyevski'], ['  Suc  ve   Ceza ', 'Fyodor  Dostoyevski']);
    same(['Suç ve Ceza', 'Fyodor Dostoyevski'], ['S.u.ç ve-Ceza!', 'Fyodor-Dostoyevski']);
    same(['Suç ve Ceza', 'Fyodor Dostoyevski'], ['Suç​ve Ceza', 'Fyodor‍Dostoyevski']);
    same(['İnce Memed', 'Yaşar Kemal'], ['ince memed', 'YAŞAR KEMAL']);
    same(['Çalıkuşu', 'Reşat Nuri'], ['CALIKUSU', 'resat nuri']);
    same(['Ｓｕç ve Ｃeza', 'Fyodor Dostoyevski'], ['Suç ve Ceza', 'Fyodor Dostoyevski']); // tam genişlik
    same(['Sеfillеr', 'Victоr Hugо'], ['Sefiller', 'Victor Hugo']); // Kiril benzer harfler (е, о)
  });

  test('farklı kitaplar ayrı kalır (rakam, farklı kelime, farklı yazar)', () => {
    diff(['1984', 'George Orwell'], ['1985', 'George Orwell']);
    diff(['Suç ve Ceza', 'Fyodor Dostoyevski'], ['Suç ve Ceza', 'Başka Yazar']);
    diff(['Sefiller', 'Victor Hugo'], ['Sefiller 2', 'Victor Hugo']);
    diff(['Kürk Mantolu Madonna', 'Sabahattin Ali'], ['İçimizdeki Şeytan', 'Sabahattin Ali']);
  });

  test('v1 anahtarı değişmedi (eski bookKeys kayıtlarıyla uyum); eşleşme anahtarları v1 + v2', () => {
    assert.equal(bookKey('Kitap A', 'Yazar'), bookKey('kitap a', 'YAZAR'));
    const k = bookMatchKeys('Kitap A', 'Yazar');
    assert.deepEqual(k.exact, [bookKey('Kitap A', 'Yazar'), bookKey2('Kitap A', 'Yazar')]);
    assert.deepEqual(k.titleOnly, [bookKey('Kitap A', ''), bookKey2('Kitap A', '')], 'yazarsız eski kayıt: yalnızca uyarı');
    assert.deepEqual(bookMatchKeys('Kitap A', '...').titleOnly, []);
    assert.equal(compactText('  ...  '), '');
    assert.match(bookKey2('a', 'b'), /^k2_[0-9a-f]{16}$/);
  });
});

test('dönem tarihi: gönderim gününün Türkiye günü/haftası korunur (gece yarısı kayması yok)', () => {
  for (const day of ['2026-11-28', '2026-11-30', '2026-12-31', '2027-01-01', '2026-01-04']) {
    assert.equal(periods(dateOfDayKey(day)!).dayKey, day);
  }
  assert.equal(dateOfDayKey('x'), null);
});

test('kaynak denetimi: gönderim XP/istatistik yazmaz; onay sunucuda, gönderim gününe; geçmiş hafta sıralamaya yazılmaz', () => {
  const books = src('src/callable/books.ts');
  const add = books.slice(books.indexOf('export const addBook'), books.indexOf('/** Kitap belge kimliği doğrulaması'));
  assert.doesNotMatch(add, /grant\(|UserTx|bookStats|counters|ledger|settleQuests|refreshBadges|publicProfiles/);
  assert.match(add, /status: 'pending'/);
  assert.match(add, /periods\(new Date\(\)\)/, 'gönderim günü sunucu saatinden');
  assert.doesNotMatch(add, /d\.dayKey|d\.submittedAt|d\.date/, 'istemci tarih gönderemez');
  const review = books.slice(books.indexOf('export async function reviewBookSubmission'));
  assert.match(review, /new UserTx\(tx, uid, new Date\(\), submitted\)/);
  const userTx = src('src/lib/userTx.ts');
  assert.match(userTx, /\.\.\.\(this\.isCurrentWeek \? \{ weekKey: this\.p\.weekKey, weeklyXp: this\.week\.xp \} : \{\}\)/);
  const admin = src('src/callable/admin.ts');
  assert.match(admin, /export const adminReviewBook = adminCallable\(async \(req\) => \{\n  const adminUid = await requireAdmin\(req\);/);
  assert.match(admin, /export const adminListBookSubmissions = adminCallable\(async \(req\) => \{\n  await requireAdmin\(req\);/);
  assert.match(admin, /export const adminBookSubmissionCount = adminCallable\(async \(req\) => \{\n  await requireAdmin\(req\);/);
  const rules = src('../firestore.rules');
  assert.match(rules, /sub in \['books', 'activities', 'periods', 'ledger', 'friends', 'bookKeys', 'duels'\]/, 'aktif kurallar DEĞİŞMEDİ');
  assert.doesNotMatch(rules, /bookPending/, 'rezervasyonlar istemciye kapalı (kural yok → ret)');
});
