/**
 * D9 (2026-11-28) — yönetici XP kaynak analizi (adminXpBreakdown). YALNIZCA izole emulator.
 * Gerçek akışlarla oluşan ledger kayıtları (kitap onayı, çevre faaliyeti, günlük görev, market harcama + ret iadesi,
 * kitap XP geri alma) doğru kaynağa ayrılır; yetki zorunlu; normal kullanıcı başkasının XP hareketlerini göremez;
 * analiz veri değiştirmez (yalnızca denetim kaydı yazar).
 */
import { describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { addApprovedBook, adminDb, createTestUser, expectCallError, makeAdmin, makeMarketEligible, rid } from './helpers';

const review = 'Bu kitap çevre bilinci ve okuma alışkanlığı hakkında çok şey öğretti, herkese tavsiye ederim.';

describe('D9 — adminXpBreakdown', () => {
  test('kaynaklar ayrı; harcama/iade/geri alma; talep maliyeti; profil uyumu; veri değişmez; denetim kaydı', async () => {
    const u = await createTestUser();
    const admin = await createTestUser();
    await makeAdmin(admin);
    const book = await addApprovedBook(u, { requestId: rid(), title: 'Analiz Kitabı', author: 'Yazar', pages: 120, review });
    assert.equal(book.xpAwarded, 40);
    await u.call('logEcoActivity', { requestId: rid(), type: 'walk', distanceKm: 3 });

    // Tam geçmiş, profil ile birebir uyumlu (tüm XP ledger üzerinden geldi).
    const r1 = await admin.call<any>('adminXpBreakdown', { uid: u.uid });
    assert.equal(r1.coverage.complete, true);
    assert.equal(r1.earned.book, 40);
    assert.equal(r1.earned.eco, 10);
    assert.ok(r1.earned.questDaily >= 10, 'günlük çevre görevi');
    assert.equal(r1.earned.quiz + r1.earned.game + r1.earned.other, 0);
    assert.equal(r1.reconciliation.totalDiff, 0);
    assert.equal(r1.reconciliation.spendableDiff, 0);
    assert.equal(r1.totalXp, r1.earnedTotal);
    assert.equal(r1.windows.last7.complete, true);
    assert.ok(r1.windows.last7.earnedTotal >= 60);

    // Admin kitap silmesi + XP geri alma → "geri alınan".
    await admin.call('adminDeleteBook', { uid: u.uid, bookId: book.bookId, reason: 'test geri alma', revokeXp: true });
    const r2 = await admin.call<any>('adminXpBreakdown', { uid: u.uid });
    assert.equal(r2.revoked, 40);
    assert.equal(r2.earned.book, 40, 'kazanç geçmişi silinmez; geri alma ayrı gösterilir');
    assert.equal(r2.reconciliation.totalDiff, 0);

    // Market: bakiye ledger DIŞINDA ayarlanır (test yardımcısı) → tarafsız fark; harcama + ret iadesi.
    await adminDb.doc('rewards/itest_d9').set({ name: 'D9 Ödül', priceXp: 5000, active: true, stock: 5 });
    await makeMarketEligible(u, 6000);
    const claim = await u.call<any>('redeemReward', { requestId: rid(), rewardId: 'itest_d9' });
    const before = JSON.stringify((await adminDb.doc(`users/${u.uid}`).get()).data());
    const ledgerBefore = (await adminDb.collection(`users/${u.uid}/ledger`).count().get()).data().count;
    const r3 = await admin.call<any>('adminXpBreakdown', { claimId: claim.claimId });
    assert.equal(r3.uid, u.uid);
    assert.equal(r3.claim.priceXp, 5000);
    assert.equal(r3.claim.status, 'pending');
    assert.equal(r3.spent, 5000);
    assert.equal(r3.refunded, 0);
    assert.notEqual(r3.reconciliation.spendableDiff, 0, 'ledger dışı bakiye değişikliği fark olarak raporlanır');
    assert.equal(JSON.stringify((await adminDb.doc(`users/${u.uid}`).get()).data()), before, 'analiz profili değiştirmez');
    assert.equal((await adminDb.collection(`users/${u.uid}/ledger`).count().get()).data().count, ledgerBefore);
    await admin.call('adminUpdateClaim', { claimId: claim.claimId, status: 'rejected', adminNote: 'Test' });
    const r4 = await admin.call<any>('adminXpBreakdown', { claimId: claim.claimId });
    assert.equal(r4.refunded, 5000);
    assert.equal(r4.claim.status, 'rejected');

    const audits = (await adminDb.collection('adminAudit').where('target', '==', u.uid).get()).docs.map((d) => d.data());
    assert.equal(audits.filter((a) => a.action === 'view_xp_breakdown').length, 4);
    assert.ok(audits.some((a) => a.action === 'view_xp_breakdown' && a.claimId === claim.claimId));
  });

  test('yetki: normal kullanıcı (kendisi dahil) ve yetkisi kaldırılmış yönetici çağıramaz; geçersiz girdi reddedilir', async () => {
    const u = await createTestUser();
    const other = await createTestUser();
    await expectCallError(u.call('adminXpBreakdown', { uid: other.uid }), 'permission-denied');
    await expectCallError(u.call('adminXpBreakdown', { uid: u.uid }), 'permission-denied');
    const a = await createTestUser();
    await makeAdmin(a);
    const b = await createTestUser();
    await makeAdmin(b);
    await a.call('adminSetRole', { uid: b.uid, admin: false });
    await expectCallError(b.call('adminXpBreakdown', { uid: u.uid }), 'permission-denied');
    await expectCallError(a.call('adminXpBreakdown', { uid: 'yok_boyle_bir_kullanici' }), 'not-found');
    await expectCallError(a.call('adminXpBreakdown', { claimId: 'yokboyletalep' }), 'not-found');
    await expectCallError(a.call('adminXpBreakdown', {}), 'invalid-argument');
  });

  test('hesabı silinmiş kullanıcının talebi: kimlik yok → analiz yapılmaz', async () => {
    const a = await createTestUser();
    await makeAdmin(a);
    await adminDb.doc('rewardClaims/d9deletedclaim').set({ uid: null, userDeleted: true, status: 'cancelled', priceXp: 5000 });
    await expectCallError(a.call('adminXpBreakdown', { claimId: 'd9deletedclaim' }), 'not-found');
  });
});
