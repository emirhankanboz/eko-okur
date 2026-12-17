/**
 * Yönetici kitap silmesinde XP geri alma (2026-11-28) — YALNIZCA izole emulator.
 * Yetki, sunucu tarafı miktar, atomiklik, eşzamanlılık, çift düşüm, yetersiz bakiye, bekleyen talep uyarısı,
 * sıralama tutarlılığı, rozet/görev/sayaçların korunması, varsayılan kapalı ve kullanıcı silmesinin değişmemesi.
 */
import { describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { adminDb, addApprovedBook, createTestUser, expectCallError, makeAdmin, rid, TestUser, userDoc } from './helpers';
import { weekKey } from '../../src/lib/time';

const review = 'Bu kitap çevre bilinci ve okuma alışkanlığı hakkında çok şey öğretti, herkese tavsiye ederim.';

async function addBook(u: TestUser, title: string, pages = 120) {
  // 2026-11-28: kitaplar yönetici onayıyla okuma kaydı olur; bu testler ONAYLI kitapla çalışır.
  return addApprovedBook(u, { title, author: 'Yazar XP', pages, review, requestId: rid() });
}

async function setup(pages = 120) {
  const admin = await createTestUser();
  await makeAdmin(admin);
  const u = await createTestUser();
  const book = await addBook(u, `XP Kitabı ${rid()}`, pages);
  return { admin, u, bookId: book.bookId as string, xp: book.xpAwarded as number };
}

const snapshot = async (uid: string) => {
  const user = await userDoc(uid);
  const prof = (await adminDb.doc(`publicProfiles/${uid}`).get()).data()!;
  const wk = weekKey(new Date());
  const week = (await adminDb.doc(`users/${uid}/periods/w_${wk}`).get()).data() ?? null;
  const ledger = (await adminDb.collection(`users/${uid}/ledger`).get()).docs.map((d) => d.data());
  return { user, prof, week, ledger };
};
const revokeEntries = (ledger: Record<string, any>[]) => ledger.filter((e) => e.reason === 'revoke:admin');
const audits = async (uid: string) =>
  (await adminDb.collection('adminAudit').where('action', '==', 'delete_book').where('target', '==', uid).get()).docs.map((d) => d.data());

describe('Yönetici kitap silme + XP geri alma', () => {
  test('yetkisiz erişim: kullanıcı ve yönetici olmayanlar önizleme/geri alma yapamaz; hiçbir şey değişmez', async () => {
    const { u, bookId } = await setup();
    const other = await createTestUser();
    const before = await snapshot(u.uid);
    for (const caller of [u, other]) {
      await expectCallError(caller.call('adminBookXpPreview', { uid: u.uid, bookId }), 'permission-denied');
      await expectCallError(
        caller.call('adminDeleteBook', { uid: u.uid, bookId, reason: 'Sahte kitap', revokeXp: true }),
        'permission-denied',
      );
    }
    const after = await snapshot(u.uid);
    assert.equal(after.user.spendableXp, before.user.spendableXp);
    assert.equal(after.user.totalXp, before.user.totalXp);
    assert.equal((await adminDb.doc(`users/${u.uid}/books/${bookId}`).get()).data()!.deleted, false);
  });

  test('önizleme sunucuda gerçek kazanım kaydından hesaplanır ve hiçbir şey yazmaz', async () => {
    const { admin, u, bookId, xp } = await setup(120);
    assert.equal(xp, 40);
    const before = await snapshot(u.uid);
    const p = await admin.call<any>('adminBookXpPreview', { uid: u.uid, bookId });
    assert.equal(p.earned, 40);
    assert.equal(p.recoverable, 40);
    assert.equal(p.unrecoverable, 0);
    assert.equal(p.pendingClaims, 0);
    assert.equal(p.deleted, false);
    // Kitap belgesindeki gösterim alanı değiştirilse bile miktar kalıcı ledger kaydından gelir.
    await adminDb.doc(`users/${u.uid}/books/${bookId}`).update({ xpAwarded: 9999 });
    assert.equal((await admin.call<any>('adminBookXpPreview', { uid: u.uid, bookId })).earned, 40);
    const after = await snapshot(u.uid);
    assert.deepEqual(after.user.spendableXp, before.user.spendableXp);
    assert.equal(after.ledger.length, before.ledger.length);
    await expectCallError(admin.call('adminBookXpPreview', { uid: u.uid, bookId: 'yokBoyleKitap1' }), 'not-found');
  });

  test('tam geri alma: toplam/harcanabilir/haftalık XP ve sıralama birlikte düşer; rozet/görev/sayaç/günlük kayıt aynı', async () => {
    const { admin, u, bookId } = await setup(120);
    const before = await snapshot(u.uid);
    const day = (await adminDb.collection(`users/${u.uid}/periods`).get()).docs.filter((d) => d.id.startsWith('d_'));
    const r = await admin.call<any>('adminDeleteBook', {
      uid: u.uid, bookId, reason: 'Sahte kitap kaydı', revokeXp: true, amount: 5, // istemci miktarı YOK SAYILIR
    });
    assert.equal(r.alreadyDeleted, false);
    assert.deepEqual(r.xpRevoke, { earned: 40, revokedTotal: 40, recovered: 40, unrecovered: 0, pendingClaims: 0 });

    const after = await snapshot(u.uid);
    assert.equal(after.user.totalXp, before.user.totalXp - 40);
    assert.equal(after.user.spendableXp, before.user.spendableXp - 40);
    assert.equal(after.prof.totalXp, after.user.totalXp, 'genel sıralama = toplam XP');
    assert.equal(after.prof.weeklyXp, before.prof.weeklyXp - 40, 'haftalık sıralama');
    assert.equal(after.week!.xp, before.week!.xp - 40, 'kişisel haftalık kayıt = herkese açık haftalık XP');
    assert.equal(after.prof.weeklyXp, after.week!.xp);
    assert.deepEqual(after.user.badges, before.user.badges);
    assert.deepEqual(after.user.counters, before.user.counters, 'tarihsel sayaçlar (rozet/görev ilerlemesi) aynı');
    assert.deepEqual(after.week!.quests, before.week!.quests, 'tamamlanmış görevler aynı');
    assert.equal(after.week!.eligibleBooks, before.week!.eligibleBooks);
    assert.equal(after.user.bookStats.active, before.user.bookStats.active - 1);
    const dayAfter = (await adminDb.collection(`users/${u.uid}/periods`).get()).docs.filter((d) => d.id.startsWith('d_'));
    assert.deepEqual(dayAfter.map((d) => d.data().xp), day.map((d) => d.data().xp), 'günlük sınır kaydı aynı');

    const rev = revokeEntries(after.ledger);
    assert.equal(rev.length, 1);
    assert.equal(rev[0].amount, -40);
    assert.equal(rev[0].spendableDelta, -40);
    assert.equal(rev[0].sourceId, bookId);
    assert.equal(after.ledger.length, before.ledger.length + 1, 'eski kayıtlar silinmez, yalnızca ters kayıt eklenir');
    const book = (await adminDb.doc(`users/${u.uid}/books/${bookId}`).get()).data()!;
    assert.equal(book.deleted, true);
    assert.equal(book.deletedBy, 'admin');
    assert.equal(book.xpRevoked, true);
    const logs = await audits(u.uid);
    assert.equal(logs.length, 1);
    assert.equal(logs[0].reason, 'Sahte kitap kaydı');
    assert.equal(logs[0].xpRevoke.recovered, 40);
    assert.equal(logs[0].xpRevoke.unrecovered, 0);
    // Önizleme artık silinmiş + geri alınmış gösterir; kazanım net 0.
    const p = await admin.call<any>('adminBookXpPreview', { uid: u.uid, bookId });
    assert.equal(p.deleted, true);
    assert.equal(p.xpRevoked, true);
    assert.equal(p.earned, 0);
  });

  test('yetersiz bakiye: negatife düşmez; karşılanamayan miktar döner ve denetime yazılır; bekleyen talep uyarısı, talep DEĞİŞMEZ', async () => {
    const { admin, u, bookId } = await setup(250); // 60 XP
    // Harcanmış XP benzetimi (izole veri): bakiye 15'e iner; bekleyen bir ödül talebi vardır.
    await adminDb.doc(`users/${u.uid}`).update({ spendableXp: 15 });
    const claimRef = adminDb.collection('rewardClaims').doc();
    const claim = { uid: u.uid, username: u.username, rewardId: 'tree', rewardName: 'Fidan', priceXp: 10000, status: 'pending', refunded: false };
    await claimRef.set(claim);
    const before = await snapshot(u.uid);

    const p = await admin.call<any>('adminBookXpPreview', { uid: u.uid, bookId });
    assert.equal(p.earned, 60);
    assert.equal(p.recoverable, 15);
    assert.equal(p.unrecoverable, 45);
    assert.equal(p.pendingClaims, 1);

    const r = await admin.call<any>('adminDeleteBook', { uid: u.uid, bookId, reason: 'Sahte kitap', revokeXp: true });
    assert.deepEqual(r.xpRevoke, { earned: 60, revokedTotal: 60, recovered: 15, unrecovered: 45, pendingClaims: 1 });
    const after = await snapshot(u.uid);
    assert.equal(after.user.spendableXp, 0, 'bakiye negatif değil');
    assert.equal(after.user.totalXp, before.user.totalXp - 60);
    assert.equal(after.prof.totalXp, after.user.totalXp);
    const rev = revokeEntries(after.ledger)[0];
    assert.equal(rev.spendableDelta, -15);
    assert.equal(rev.unrecovered, 45);
    const log = (await audits(u.uid))[0];
    assert.equal(log.xpRevoke.unrecovered, 45);
    assert.equal(log.xpRevoke.pendingClaims, 1);
    const c = (await claimRef.get()).data()!;
    assert.equal(c.status, 'pending', 'talep otomatik iptal edilmez');
    assert.equal(c.refunded, false, 'iade yapılmaz');
  });

  test('eşzamanlı iki geri alma isteği + kullanıcı silmesi: tek silme, tek XP düşümü, tek denetim kaydı', async () => {
    const { admin, u, bookId } = await setup(120);
    const admin2 = await createTestUser();
    await makeAdmin(admin2);
    const before = await snapshot(u.uid);
    const results = await Promise.all([
      admin.call<any>('adminDeleteBook', { uid: u.uid, bookId, reason: 'Sahte kitap', revokeXp: true }),
      admin2.call<any>('adminDeleteBook', { uid: u.uid, bookId, reason: 'Sahte kitap', revokeXp: true }),
      admin.call<any>('adminDeleteBook', { uid: u.uid, bookId, reason: 'Sahte kitap', revokeXp: true }),
    ]);
    assert.equal(results.filter((x) => !x.alreadyDeleted).length, 1);
    const after = await snapshot(u.uid);
    assert.equal(after.user.totalXp, before.user.totalXp - 40);
    assert.equal(after.user.spendableXp, before.user.spendableXp - 40);
    assert.equal(revokeEntries(after.ledger).length, 1);
    assert.equal((await audits(u.uid)).length, 1);

    // Çift düşüm yok: tekrar çağrı ve kullanıcının kendi silmesi hiçbir şey değiştirmez.
    const again = await admin.call<any>('adminDeleteBook', { uid: u.uid, bookId, reason: 'Sahte kitap', revokeXp: true });
    assert.equal(again.alreadyDeleted, true);
    assert.equal((await u.call<any>('deleteBook', { bookId })).alreadyDeleted, true);
    const final = await snapshot(u.uid);
    assert.equal(final.user.totalXp, after.user.totalXp);
    assert.equal(final.user.spendableXp, after.user.spendableXp);
    assert.equal(revokeEntries(final.ledger).length, 1);
  });

  test('kullanıcı silmesinden sonra yönetici geri alma yapamaz (kitap zaten silinmiş → değişiklik yok)', async () => {
    const { admin, u, bookId } = await setup(120);
    await u.call('deleteBook', { bookId });
    const before = await snapshot(u.uid);
    const r = await admin.call<any>('adminDeleteBook', { uid: u.uid, bookId, reason: 'Sahte kitap', revokeXp: true });
    assert.equal(r.alreadyDeleted, true);
    const after = await snapshot(u.uid);
    assert.equal(after.user.totalXp, before.user.totalXp, "kullanıcı silmesi XP'yi zaten geri aldı (2026-11-28); yönetici çağrısı ikinci düşüm yapmaz");
    assert.equal(revokeEntries(after.ledger).length, 0);
  });

  test('varsayılan KAPALI: revokeXp gönderilmezse veya true değilse XP değişmez', async () => {
    const { admin, u, bookId } = await setup(120);
    const second = (await addBook(u, `XP Kitabı ${rid()}`, 120)).bookId;
    const before = await snapshot(u.uid);
    await admin.call('adminDeleteBook', { uid: u.uid, bookId, reason: 'Sahte kitap' });
    await admin.call('adminDeleteBook', { uid: u.uid, bookId: second, reason: 'Sahte kitap', revokeXp: 'true' });
    const after = await snapshot(u.uid);
    assert.equal(after.user.totalXp, before.user.totalXp);
    assert.equal(after.user.spendableXp, before.user.spendableXp);
    assert.equal(revokeEntries(after.ledger).length, 0);
    assert.equal((await adminDb.doc(`users/${u.uid}/books/${bookId}`).get()).data()!.xpRevoked, undefined);
  });

  test('XP kazandırmamış kitap (< 30 sayfa): silinir, XP ve ledger değişmez', async () => {
    const { admin, u, bookId, xp } = await setup(20);
    assert.equal(xp, 0);
    const before = await snapshot(u.uid);
    const r = await admin.call<any>('adminDeleteBook', { uid: u.uid, bookId, reason: 'Sahte kitap', revokeXp: true });
    assert.equal(r.xpRevoke.earned, 0);
    const after = await snapshot(u.uid);
    assert.equal(after.user.totalXp, before.user.totalXp);
    assert.equal(after.ledger.length, before.ledger.length);
  });

  test('geçmiş haftadaki kitap: o haftanın kaydı düşer; bu haftanın sıralaması DEĞİŞMEZ; genel sıralama düşer', async () => {
    const { admin, u, bookId } = await setup(120);
    // Kitabı (ve XP'sini) geçmiş bir haftaya taşı (izole test verisi).
    const oldDay = '2026-01-05';
    const oldWeek = weekKey(new Date(Date.UTC(2026, 0, 5, 9)));
    await adminDb.doc(`users/${u.uid}/books/${bookId}`).update({ dayKey: oldDay });
    await adminDb.doc(`users/${u.uid}/periods/w_${oldWeek}`).set({ weekKey: oldWeek, xp: 40, quests: {}, eligibleBooks: 1, activeDays: [], ecoCount: 0 });
    const before = await snapshot(u.uid);
    await admin.call('adminDeleteBook', { uid: u.uid, bookId, reason: 'Sahte kitap', revokeXp: true });
    const after = await snapshot(u.uid);
    assert.equal((await adminDb.doc(`users/${u.uid}/periods/w_${oldWeek}`).get()).data()!.xp, 0);
    assert.equal(after.prof.weeklyXp, before.prof.weeklyXp, 'bu haftanın sıralaması değişmez');
    assert.equal(after.week!.xp, before.week!.xp);
    assert.equal(after.prof.totalXp, before.prof.totalXp - 40);
    assert.equal(revokeEntries(after.ledger)[0].weekKey, oldWeek);
  });
});
