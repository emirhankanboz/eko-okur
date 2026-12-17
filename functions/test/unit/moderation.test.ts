/** Yayın öncesi moderasyon (2026-11-28) — saf kurallar ve kaynak denetimleri. */
import { describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { isInappropriateName, normalizeName } from '../../src/lib/nameFilter';
import { REASONS } from '../../src/lib/errors';

const src = (p: string) => readFileSync(resolve(process.cwd(), p), 'utf8').replace(/\r\n/g, '\n');

describe('Uygunsuz ad filtresi', () => {
  test('açık ifadeler engellenir (büyük/küçük harf, Türkçe harf, karakter oyunları, ayraçlar, tekrar)', () => {
    for (const bad of [
      'orospu', 'OROSPU_cocugu', 'or0spu', 'Orrrospu', 'Siktir Git', 's1kt1r', 'ali_sik', 'Ali Sik', 'yarrak42', 'amk',
      'fuck', 'F.U.C.K', 'fuuuck_you', 'b1tch', 'Shit', 'mr_dick', 'nazi', 'kahpe_ali', 'ser3fs1z',
      'Gerizekalı', 'Pezevenk', 'şerefsiz', 'Ş€REFSİZ'.replace('€', 'E'), 'pi$lik_pic',
    ])
      assert.equal(isInappropriateName(bad), true, bad);
  });

  test('normal adlar yanlışlıkla engellenmez (alt dize tuzakları)', () => {
    for (const ok of [
      'Işık', 'isik_kaya', 'Kamil', 'Hasan', 'Ayşe Yılmaz', 'Hancock', 'Dickens', 'badminton', 'Yoshitaka', 'sıkışık',
      'Sıkı Dostlar', 'Essex', 'Scunthorpe', 'Mehmet35', 'Çağrı', 'Gökçe', 'Ümit', 'Shitake', 'Kitapsever', 'cocktail',
      'Amelia', 'Adam Smith', 'Sena', 'Göktuğ', 'Picasso', 'Ahmet_1907', 'supporter_tr', 'Analiz', 'eko_okur1', 'admin_ali',
    ])
      assert.equal(isInappropriateName(ok), false, ok);
  });

  test('normalleştirme', () => {
    assert.equal(normalizeName('IŞIK İpek'), 'isik ipek');
    assert.equal(normalizeName('0r0$pu!'), 'orospui');
  });
});

describe('Kaynak denetimi', () => {
  test('hesap silme: TEK ortak altyapı (kullanıcı + yönetici); yönetici/kendini silme engeli; onay adı; denetim', () => {
    const account = src('src/callable/account.ts');
    const admin = src('src/callable/admin.ts');
    assert.equal((account.match(/recursiveDelete\(/g) ?? []).length, 1);
    assert.ok(!/recursiveDelete\(|auth\.deleteUser\(/.test(admin), 'yönetici kendi silme kodunu içermez');
    assert.match(account, /await deleteUserData\(uid, 'user'\);/);
    const del = admin.slice(admin.indexOf('export const adminDeleteUser'), admin.indexOf('const REPORT_RESOLUTIONS'));
    assert.match(del, /requireAdmin\(req\)/);
    assert.match(del, /adminCannotDeleteSelf/);
    assert.match(del, /customClaims\?\.admin === true\) throw appError\('failed-precondition', 'adminCannotDeleteAdmin'\)/);
    assert.match(del, /confirmUsername !== String\(u\.username/);
    // K10 (2026-12-03): yönetici uid'si imha kaydı için iletilir (deleteUserData(uid, 'admin', adminUid)).
    const delAt = del.indexOf("deleteUserData(uid, 'admin'");
    assert.ok(delAt > 0 && del.indexOf("audit(adminUid, 'delete_user'") < delAt, 'denetim silmeden önce');
  });

  // 2026-11-28 BİLİNÇLİ DEĞİŞİKLİK: kullanıcı silmesi artık XP geri alan ortak `deleteBookRevokingXp` işlemini kullanır;
  // yöneticinin XP'siz silmesi `softDeleteBook` ile XP/ledger'a dokunmadan kalır.
  test("kitap silme: yöneticinin XP'siz silmesi XP/ledger yazmaz; kullanıcı silmesi ortak geri alma işlemini kullanır", () => {
    const books = src('src/callable/books.ts');
    const admin = src('src/callable/admin.ts');
    const soft = books.slice(books.indexOf('export async function softDeleteBook'));
    assert.ok(!/ledger|grant\(|refund\(|spend\(|totalXp|spendableXp|bookKeys/.test(soft.slice(0, soft.indexOf('\n}\n'))));
    assert.match(books, /return deleteBookRevokingXp\(uid, id, \{ by: 'user' \}\);/);
    // T-4 (2026-11-30): aynı yazıma kullanıcı bildirimi eklendi; XP planı null → "XP değişmedi" (XP'ye yine dokunulmaz).
    assert.match(admin, /softDeleteBook\(uid, id, \{ deletedBy: 'admin', \.\.\.adminDeletionNotice\(reason, null, FieldValue\.serverTimestamp\(\)\) \}\)/);
    assert.match(admin, /if \(!r\.alreadyDeleted\) await audit\(adminUid, 'delete_book'/);
  });

  test('engelleme: arkadaşlık isteği, kabul ve düello başlatma sunucuda denetlenir', () => {
    assert.equal((src('src/callable/friends.ts').match(/isBlockedEitherWay\(tx/g) ?? []).length, 2);
    assert.equal((src('src/callable/duels.ts').match(/isBlockedEitherWay\(tx, uid, toUid\)/g) ?? []).length, 1);
  });

  test('aktif Firestore kuralları DEĞİŞMEDİ: yeni kayıtlar istemciye kapalı (kural eklenmedi)', () => {
    const rules = src('../firestore.rules');
    assert.ok(!/userReports|reportLimits|blockedBy|'blocks'/.test(rules));
    assert.match(rules, /sub in \['books', 'activities', 'periods', 'ledger', 'friends', 'bookKeys', 'duels'\]/);
  });

  test('yeni sunucu gerekçeleri tanımlı', () => {
    for (const r of ['usernameInappropriate', 'displayNameInappropriate', 'socialBlocked', 'blockSelf', 'reportSelf', 'reportLimit',
      'adminCannotDeleteAdmin', 'adminCannotDeleteSelf', 'adminReportNotFound'])
      assert.ok(r in REASONS, r);
  });

  test('ad filtresi listeleri uygulamadaki kopyayla birebir aynı', () => {
    const ts = src('src/lib/nameFilter.ts');
    const dart = src('../app/lib/core/name_filter.dart');
    const list = (s: string, name: string) => {
      const i = s.indexOf(name);
      const body = s.slice(s.indexOf('= [', i) + 3, s.indexOf('];', i));
      return [...body.matchAll(/'([^']+)'/g)].map((m) => m[1]);
    };
    assert.deepEqual(list(dart, 'const List<String> nameFilterSubstringTerms'), list(ts, 'export const SUBSTRING_TERMS'));
    assert.deepEqual(list(dart, 'const List<String> nameFilterTokenTerms'), list(ts, 'export const TOKEN_TERMS'));
    assert.ok(list(ts, 'export const SUBSTRING_TERMS').length > 20 && list(ts, 'export const TOKEN_TERMS').length > 20);
  });
});
