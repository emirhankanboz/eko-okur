/**
 * T-4 (2026-11-30): yönetici kitap silmesinin kullanıcı bildirimi. YALNIZCA izole emulator (helpers.ts fail-closed).
 * Bildirim kitap belgesinde (`decisionSeen:false` + `adminDeletion`), silmeyle AYNI yazımda: XP geri alınan / alınmayan
 * silme, tekrar ve eşzamanlı istek, başarısız silme, gerekçe arındırma, erişim güvenliği ve "Anladım".
 */
import { describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { connectFirestoreEmulator, doc, getDoc, getFirestore, terminate, updateDoc } from 'firebase/firestore';
import { adminDb, addApprovedBook, createTestUser, expectCallError, makeAdmin, rid, userDoc } from './helpers';
import { userFacingAdminReason } from '../../src/callable/books';

const review = 'Bu kitap çevre bilinci ve okuma alışkanlığı hakkında çok şey öğretti, herkese tavsiye ederim.';

async function setup() {
  const admin = await createTestUser();
  await makeAdmin(admin);
  const u = await createTestUser();
  const b = await addApprovedBook(u, { title: `Bildirim Kitabı ${rid()}`, author: 'Yazar', pages: 120, review, requestId: rid() });
  return { admin, u, bookId: b.bookId as string, xp: b.xpAwarded as number };
}
const book = async (uid: string, id: string) => (await adminDb.doc(`users/${uid}/books/${id}`).get()).data()!;
const revokes = async (uid: string) =>
  (await adminDb.collection(`users/${uid}/ledger`).where('reason', '==', 'revoke:admin').get()).docs.map((d) => d.data());

describe('T-4 — yönetici kitap silme bildirimi', () => {
  test('XP geri alınan silme: bildirim gerçek toplam/harcanabilir düşüşü taşır; ledger ve kullanıcı XP ile tutarlı', async () => {
    const { admin, u, bookId, xp } = await setup();
    assert.ok(xp > 0);
    const before = await userDoc(u.uid);
    const r = await admin.call<any>('adminDeleteBook', { uid: u.uid, bookId, reason: 'Kitap bilgileri gerçek değil', revokeXp: true });
    const b = await book(u.uid, bookId);
    const after = await userDoc(u.uid);
    const [entry] = await revokes(u.uid);
    assert.equal(b.deleted, true);
    assert.equal(b.decisionSeen, false);
    assert.equal(b.adminDeletion.reason, 'Kitap bilgileri gerçek değil');
    assert.equal(b.adminDeletion.xpRevoked, true);
    assert.equal(b.adminDeletion.revokedTotal, r.xpRevoke.revokedTotal);
    assert.equal(b.adminDeletion.recovered, r.xpRevoke.recovered);
    assert.equal(b.adminDeletion.revokedTotal, -entry.amount);
    assert.equal(b.adminDeletion.recovered, -entry.spendableDelta);
    assert.equal(before.totalXp - after.totalXp, b.adminDeletion.revokedTotal);
    assert.equal(before.spendableXp - after.spendableXp, b.adminDeletion.recovered);
    assert.ok(b.adminDeletion.at.isEqual(b.deletedAt), 'işlem tarihi = silme zamanı');
  });

  test('XP geri alınmayan silme: bildirim "XP değişmedi" (0/0, xpRevoked:false); XP ve ledger aynen', async () => {
    const { admin, u, bookId } = await setup();
    const before = await userDoc(u.uid);
    await admin.call('adminDeleteBook', { uid: u.uid, bookId, reason: 'Aynı kitap iki kez eklenmiş' });
    const b = await book(u.uid, bookId);
    const after = await userDoc(u.uid);
    assert.equal(b.decisionSeen, false);
    assert.deepEqual(
      { xpRevoked: b.adminDeletion.xpRevoked, revokedTotal: b.adminDeletion.revokedTotal, recovered: b.adminDeletion.recovered },
      { xpRevoked: false, revokedTotal: 0, recovered: 0 },
    );
    assert.equal(after.totalXp, before.totalXp);
    assert.equal(after.spendableXp, before.spendableXp);
    assert.equal((await revokes(u.uid)).length, 0);
  });

  test('tekrar ve eşzamanlı istek tek bildirim; "Anladım" sonrası tekrar istek bildirimi YENİDEN açmaz', async () => {
    const { admin, u, bookId } = await setup();
    const call = () => admin.call<any>('adminDeleteBook', { uid: u.uid, bookId, reason: 'Kurallara aykırı kayıt', revokeXp: true });
    const rs = await Promise.all([call(), call()]);
    assert.equal(rs.filter((r) => !r.alreadyDeleted).length, 1);
    assert.equal((await revokes(u.uid)).length, 1);
    const first = await book(u.uid, bookId);
    await u.call('markBookDecisionsSeen', { bookIds: [bookId] });
    assert.equal((await book(u.uid, bookId)).decisionSeen, true);
    await call();
    await admin.call('adminDeleteBook', { uid: u.uid, bookId, reason: 'Başka gerekçe' });
    const b = await book(u.uid, bookId);
    assert.equal(b.decisionSeen, true, 'zaten silinmiş kitap yeni bildirim üretmez');
    assert.deepEqual(JSON.stringify(b.adminDeletion), JSON.stringify(first.adminDeletion));
  });

  test('başarısız silme (onaysız kitap, yetkisiz çağıran, eksik gerekçe) bildirim oluşturmaz', async () => {
    const { admin, u, bookId } = await setup();
    const pending = await u.call<any>('addBook', { title: `Bekleyen ${rid()}`, author: 'Y', pages: 90, review, requestId: rid() });
    await expectCallError(admin.call('adminDeleteBook', { uid: u.uid, bookId: pending.bookId, reason: 'Sahte kitap' }), 'failed-precondition');
    assert.ok(!('adminDeletion' in (await book(u.uid, pending.bookId))));
    await expectCallError(u.call('adminDeleteBook', { uid: u.uid, bookId, reason: 'deneme' }), 'permission-denied');
    await expectCallError(admin.call('adminDeleteBook', { uid: u.uid, bookId, reason: 'x' }), 'invalid-argument');
    const b = await book(u.uid, bookId);
    assert.ok(!('adminDeletion' in b) && b.deleted !== true);
  });

  test('gerekçenin kullanıcı kopyası e-posta/web adresi/numara içermez; denetim kaydında asıl gerekçe korunur', async () => {
    const { admin, u, bookId } = await setup();
    const reason = 'Şikâyet: ali@ornek.com 0532 123 45 67 www.ornek.com';
    await admin.call('adminDeleteBook', { uid: u.uid, bookId, reason });
    const b = await book(u.uid, bookId);
    assert.equal(b.adminDeletion.reason, 'Şikâyet: […] […] […]');
    const audit = (await adminDb.collection('adminAudit').where('target', '==', u.uid).where('action', '==', 'delete_book').get()).docs[0].data();
    assert.equal(audit.reason ?? audit.details?.reason, reason);
    assert.equal(userFacingAdminReason('3. bölüm, 2 kez eklendi'), '3. bölüm, 2 kez eklendi');
  });

  test('bildirim başka kullanıcılarca okunamaz; sahibi de değiştiremez (yalnızca markBookDecisionsSeen)', async () => {
    const { admin, u, bookId } = await setup();
    await admin.call('adminDeleteBook', { uid: u.uid, bookId, reason: 'Kurallara aykırı kayıt' });
    const other = await createTestUser();
    const [host, port] = process.env.FIRESTORE_EMULATOR_HOST!.split(':');
    const dbO = getFirestore(other.app);
    connectFirestoreEmulator(dbO, host, Number(port));
    const dbU = getFirestore(u.app);
    connectFirestoreEmulator(dbU, host, Number(port));
    try {
      await assert.rejects(getDoc(doc(dbO, `users/${u.uid}/books/${bookId}`)));
      assert.equal((await getDoc(doc(dbU, `users/${u.uid}/books/${bookId}`))).data()!.adminDeletion.reason, 'Kurallara aykırı kayıt');
      await assert.rejects(updateDoc(doc(dbU, `users/${u.uid}/books/${bookId}`), { decisionSeen: true }));
    } finally {
      await terminate(dbO);
      await terminate(dbU);
    }
    // Başkası "Anladım" diyemez: fonksiyon yalnızca çağıranın kitaplarına bakar.
    await other.call('markBookDecisionsSeen', { bookIds: [bookId] });
    assert.equal((await book(u.uid, bookId)).decisionSeen, false);
  });
});

