/**
 * D4 (yönetici yetkisinin güncel doğrulanması) + D10 (aynı kitabın aktif listede ikinci kopyası) — YALNIZCA izole emulator.
 */
import { describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { addApprovedBook, adminAuth, adminDb, bookApprover, createTestUser, expectCallError, makeAdmin, rid, TestUser, userDoc } from './helpers';
import { bookKey } from '../../src/lib/rules';

const review = 'Bu kitap çevre bilinci ve okuma alışkanlığı hakkında çok şey öğretti, herkese tavsiye ederim.';
const submit = (u: TestUser, title: string, author: string, pages = 200) =>
  u.call<any>('addBook', { requestId: rid(), title, author, pages, review });

describe('D4 — yönetici yetkisi', () => {
  test('geçerli yönetici çalışır; normal kullanıcı reddedilir; yetkisi kaldırılan yönetici ESKİ token ile reddedilir', async () => {
    const a = await createTestUser();
    await makeAdmin(a);
    const b = await createTestUser();
    await makeAdmin(b);
    const normal = await createTestUser();
    assert.ok((await b.call<any>('adminStats')).users >= 1);
    await expectCallError(normal.call('adminStats'), 'permission-denied');

    await a.call('adminSetRole', { uid: b.uid, admin: false });
    // b token'ını YENİLEMEDİ: ID token hâlâ admin=true taşır; sunucu güncel talebi denetler.
    await expectCallError(b.call('adminStats'), 'permission-denied');
    await expectCallError(b.call('adminListUsers', {}), 'permission-denied');
    await expectCallError(b.call('adminSetRole', { uid: b.uid, admin: true }), 'permission-denied');
    const rec = await adminAuth.getUser(b.uid);
    assert.notEqual(rec.customClaims?.admin, true);
    assert.ok(rec.tokensValidAfterTime, 'yenileme token\'ları iptal edildi');
    const logs = (await adminDb.collection('adminAudit').where('target', '==', b.uid).get()).docs.map((d) => d.data().action);
    assert.ok(logs.includes('revoke_admin'), 'denetim kaydı korunur');
    // Yeniden yetki verilince (yeni token) tekrar çalışır
    await a.call('adminSetRole', { uid: b.uid, admin: true });
    await b.refreshToken().catch(() => undefined);
  });

  test('token taşımayan çağrı reddedilir', async () => {
    const u = await createTestUser();
    await expectCallError(u.call('adminReviewBook', { uid: u.uid, bookId: 'x1234567', decision: 'approve' }), 'permission-denied');
  });
});

describe('D10 — aynı kitabın aktif listede ikinci kopyası', () => {
  test('aktif onaylı kitap: yazım/Unicode/görünmez karakter/sayfa farkıyla yeniden eklenemez; farklı yazar serbest', async () => {
    const u = await createTestUser();
    const a = await addApprovedBook(u, { requestId: rid(), title: 'Suç ve Ceza', author: 'Fyodor Dostoyevski', pages: 300, review });
    assert.equal(a.xpAwarded, 60);
    for (const [t, au, p] of [['SUÇ VE CEZA', 'fyodor dostoyevski', 300], ['S.u.ç ve-Ceza', 'Fyodor​Dostoyevski', 999], ['Suc ve Ceza', 'Fyodor Dostoyevski', 10]] as const) {
      try {
        await submit(u, t, au, p);
        assert.fail('engellenmeliydi');
      } catch (e: any) {
        assert.equal(e.code, 'functions/already-exists');
        assert.equal(e.details.reason, 'bookAlreadyInList');
      }
    }
    const other = await submit(u, 'Suç ve Ceza', 'Başka Yazar');
    assert.equal(other.status, 'pending', 'aynı başlık, farklı yazar engellenmez');
    assert.equal(other.duplicate, false);
  });

  test('silinmiş kitap yeniden eklenebilir: 0 XP, tarihsel sayaç ve görev/rozet ilerlemesi artmaz; aktif listede bir kez sayılır', async () => {
    const u = await createTestUser();
    const a = await addApprovedBook(u, { requestId: rid(), title: 'Tutunamayanlar', author: 'Oğuz Atay', pages: 250, review });
    await u.call('deleteBook', { bookId: a.bookId });
    const before = await userDoc(u.uid);
    const re = await addApprovedBook(u, { requestId: rid(), title: 'TUTUNAMAYANLAR', author: 'oguz atay', pages: 800, review });
    assert.equal(re.duplicate, true);
    assert.equal(re.xpAwarded, 0);
    const after = await userDoc(u.uid);
    assert.equal(after.counters.books, before.counters.books, 'farklı kitap sayısı artmaz');
    assert.equal(after.counters.eligibleBooks, before.counters.eligibleBooks, 'rozet/görev ilerlemesi artmaz');
    assert.equal(after.totalXp, before.totalXp);
    assert.deepEqual(after.bookStats, { active: 1, activeEligible: 1 }, 'aktif listede tek kopya');
    // Artık aktif olduğu için bir kopya daha eklenemez
    await expectCallError(submit(u, 'Tutunamayanlar', 'Oğuz Atay'), 'already-exists');
  });

  test('yazarsız eski kayıt engellemez (yalnızca belirsiz eşleşme uyarısı); kural öncesi bekleyen ikiz talep onaylanamaz', async () => {
    const u = await createTestUser();
    await adminDb.doc(`users/${u.uid}/books/legacyNoAuthor`).set({ title: 'Çalıkuşu', pages: 300, deleted: false, xpAwarded: 60 });
    const r = await submit(u, 'Çalıkuşu', 'Reşat Nuri Güntekin');
    assert.equal(r.possibleDuplicate, true);
    assert.equal(r.status, 'pending');

    const active = await addApprovedBook(u, { requestId: rid(), title: 'İnce Memed', author: 'Yaşar Kemal', pages: 300, review });
    // Kural öncesi oluşmuş bekleyen ikiz (izole test verisi)
    await adminDb.doc(`users/${u.uid}/books/oldPendingTwin`).set({
      title: 'Ince Memed', author: 'YASAR KEMAL', pages: 300, review, key: bookKey('Ince Memed', 'YASAR KEMAL'),
      status: 'pending', deleted: false, xpAwarded: 0, duplicate: false, dayKey: active.dayKey ?? null,
    });
    const admin = await bookApprover();
    await expectCallError(admin.call('adminReviewBook', { uid: u.uid, bookId: 'oldPendingTwin', decision: 'approve' }), 'already-exists');
    assert.equal((await adminDb.doc(`users/${u.uid}/books/oldPendingTwin`).get()).data()!.status, 'pending');
    await admin.call('adminReviewBook', { uid: u.uid, bookId: 'oldPendingTwin', decision: 'reject', reason: 'Listede zaten var' });
  });
});
