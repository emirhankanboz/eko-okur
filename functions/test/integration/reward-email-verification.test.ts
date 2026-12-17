/**
 * Ödül talebi ve e-posta doğrulaması (2026-11-27) — YALNIZCA izole emulator.
 * - XP'si yeterli, hesabı yeterince eski, ödülü aktif/stoklu olan ama e-postası DOĞRULANMAMIŞ kullanıcı talep oluşturamaz:
 *   XP düşmez, stok değişmez, talep ve yönetici bildirimi oluşmaz.
 * - Doğrulama + belirteç yenileme sonrası aynı kullanıcı her ödül türünde talep oluşturabilir; yanıt `claimId` içerir
 *   (uygulamadaki bilgilendirme penceresi yalnızca bu başarılı yanıtta açılır). Fiyat/XP/stok mekanizması değişmedi.
 */
import { after, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { Timestamp } from 'firebase-admin/firestore';
import { adminAuth, adminDb, createTestUser, expectCallError, rid, userDoc } from './helpers';

const REWARDS = {
  itest_ev_bag: { icon: 'bag', priceXp: 100 },
  itest_ev_tree: { icon: 'tree', priceXp: 200 },
  itest_ev_pet: { icon: 'pet', priceXp: 300 },
} as const;

describe('Ödül talebi: e-posta doğrulaması (sunucu)', () => {
  after(async () => {
    for (const id of Object.keys(REWARDS)) await adminDb.doc(`rewards/${id}`).delete();
  });

  test('doğrulanmamış e-posta: talep reddedilir, hiçbir şey değişmez; doğrulama sonrası tüm türlerde talep oluşur', async () => {
    for (const [id, r] of Object.entries(REWARDS))
      await adminDb.doc(`rewards/${id}`).set({
        name: `Test ${r.icon}`, description: 'Test.', name_en: `Test ${r.icon}`, description_en: 'Test.',
        priceXp: r.priceXp, icon: r.icon, active: true, stock: 5,
      });
    const u = await createTestUser();
    await adminDb.doc(`users/${u.uid}`).set(
      { createdAt: Timestamp.fromMillis(Date.now() - 10 * 86_400_000), spendableXp: 5000 },
      { merge: true },
    );
    assert.equal((await adminAuth.getUser(u.uid)).emailVerified, false);

    for (const id of Object.keys(REWARDS)) {
      let details: Record<string, unknown> = {};
      await u.call('redeemReward', { requestId: rid(), rewardId: id }).then(
        () => assert.fail('doğrulanmamış e-postayla talep oluşmamalı'),
        (e) => (details = e.details),
      );
      assert.equal(details.reason, 'emailNotVerified');
      await expectCallError(u.call('redeemReward', { requestId: rid(), rewardId: id }), 'failed-precondition');
    }
    assert.equal((await userDoc(u.uid)).spendableXp, 5000, 'XP düşmemeli');
    for (const id of Object.keys(REWARDS)) assert.equal((await adminDb.doc(`rewards/${id}`).get()).data()!.stock, 5, 'stok değişmemeli');
    assert.equal((await adminDb.collection('rewardClaims').where('uid', '==', u.uid).get()).size, 0, 'talep oluşmamalı');

    // Doğrulama + belirteç yenileme → başarılı talepler (en fazla 2 bekleyen talep kuralı korunur)
    await adminAuth.updateUser(u.uid, { emailVerified: true });
    await u.refreshToken();
    const ids = Object.keys(REWARDS);
    let spent = 0;
    for (const id of ids.slice(0, 2)) {
      const r = await u.call<any>('redeemReward', { requestId: rid(), rewardId: id });
      assert.ok(typeof r.claimId === 'string' && r.claimId.length > 0, 'başarılı yanıt claimId içerir');
      spent += REWARDS[id as keyof typeof REWARDS].priceXp;
      assert.equal(r.spendableXp, 5000 - spent);
      const c = (await adminDb.doc(`rewardClaims/${r.claimId}`).get()).data()!;
      assert.equal(c.status, 'pending');
      assert.equal(c.rewardIcon, REWARDS[id as keyof typeof REWARDS].icon);
      assert.equal((await adminDb.doc(`rewards/${id}`).get()).data()!.stock, 4);
    }
    await expectCallError(u.call('redeemReward', { requestId: rid(), rewardId: ids[2] }), 'resource-exhausted'); // en fazla 2 bekleyen
    // Üçüncü tür (mama) ayrı kullanıcıyla
    const v = await createTestUser();
    await adminDb.doc(`users/${v.uid}`).set({ createdAt: Timestamp.fromMillis(Date.now() - 10 * 86_400_000), spendableXp: 1000 }, { merge: true });
    await adminAuth.updateUser(v.uid, { emailVerified: true });
    await v.refreshToken();
    const r3 = await v.call<any>('redeemReward', { requestId: rid(), rewardId: ids[2] });
    assert.ok(r3.claimId);
    assert.equal(r3.spendableXp, 700);
  });
});
