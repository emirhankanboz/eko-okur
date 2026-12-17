/**
 * 2026-11-27 — admin paneli iki dilli içerik yönetimi: İZOLE emulator entegrasyon testleri
 * (helpers.ts fail-closed korumasıyla).
 *
 * Panel Firestore'a doğrudan yazar; buradaki yazma verileri admin/lib/content_rules.dart
 * (questionPayload, rewardCreatePayload, planRewardUpdate) ile BİREBİR aynı biçimdedir. Stok planı
 * mantığı Dart birim testlerinde ayrıca doğrulanır; burada gerçek `redeemReward` transaction'ı ile
 * birlikte Firestore davranışı sınanır.
 */
import { after, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { FieldValue } from 'firebase-admin/firestore';
import { adminDb, createTestUser, makeMarketEligible, rid } from './helpers';

/** admin/lib/content_rules.dart planRewardUpdate'in birebir karşılığı (yalnızca test amaçlı). */
function planRewardUpdate(form: { stock: number | null; [k: string]: unknown }, loadedStock: number | null, currentStock: number | null) {
  const { stock, ...rest } = form;
  if (stock !== loadedStock) {
    if (currentStock !== loadedStock) return { patch: null, conflict: true };
    return { patch: { ...rest, stock }, conflict: false };
  }
  return { patch: rest, conflict: false };
}

/** Panelin transaction'ı: güncel stoku okur, plana göre yazar ya da çakışmada hiçbir şey yazmaz. */
async function panelSave(id: string, form: { stock: number | null; [k: string]: unknown }, loadedStock: number | null) {
  const ref = adminDb.doc(`rewards/${id}`);
  return adminDb.runTransaction(async (tx) => {
    const cur = (await tx.get(ref)).data()!;
    const currentStock = typeof cur.stock === 'number' ? cur.stock : null;
    const plan = planRewardUpdate(form, loadedStock, currentStock);
    if (plan.conflict) return 'conflict';
    tx.update(ref, { ...plan.patch, updatedAt: FieldValue.serverTimestamp() });
    return 'saved';
  });
}

const reward = {
  name: 'Panel Çanta', description: 'Panelden eklenen ödül.', name_en: 'Panel Bag', description_en: 'Reward added from the panel.',
  priceXp: 100, stock: 5, icon: 'bag', active: true, order: 9,
};

describe('Admin paneli: ödül stok güvenliği (gerçek redeemReward ile)', () => {
  test('yönetici içerik düzenlerken kullanıcı talep ederse stok düşüşü KAYBOLMAZ', async () => {
    await adminDb.doc('rewards/panel_bag').set(reward);
    const loadedStock = 5; // yönetici formu açtı
    const u = await createTestUser();
    await makeMarketEligible(u, 1000);
    const r = await u.call<any>('redeemReward', { requestId: rid(), rewardId: 'panel_bag' });
    assert.equal(r.spendableXp, 900);
    assert.equal((await adminDb.doc('rewards/panel_bag').get()).data()!.stock, 4);

    // Yönetici yalnızca İngilizce açıklamayı değiştirip kaydeder (stok alanı formda 5 olarak duruyor)
    const res = await panelSave('panel_bag', { ...reward, description_en: 'Updated description.', stock: 5 }, loadedStock);
    assert.equal(res, 'saved');
    const after = (await adminDb.doc('rewards/panel_bag').get()).data()!;
    assert.equal(after.stock, 4, 'eş zamanlı talep düşüşü korunmalı');
    assert.equal(after.priceXp, 100);
    assert.equal(after.description_en, 'Updated description.');
    assert.equal(after.name_en, 'Panel Bag');
    const claim = (await adminDb.doc(`rewardClaims/${r.claimId}`).get()).data()!;
    assert.equal(claim.status, 'pending');
    assert.equal(claim.rewardName, 'Panel Çanta');
  });

  test('yönetici stoku değiştirirken arada talep olursa kayıt durur (çakışma); bilinçli ikinci kayıt geçer', async () => {
    await adminDb.doc('rewards/panel_bag2').set({ ...reward, stock: 5 });
    const u = await createTestUser();
    await makeMarketEligible(u, 1000);
    await u.call('redeemReward', { requestId: rid(), rewardId: 'panel_bag2' });
    const res = await panelSave('panel_bag2', { ...reward, stock: 50 }, 5);
    assert.equal(res, 'conflict');
    const mid = (await adminDb.doc('rewards/panel_bag2').get()).data()!;
    assert.equal(mid.stock, 4); // hiçbir şey yazılmadı
    // yönetici güncel stoku (4) görüp tekrar kaydeder
    assert.equal(await panelSave('panel_bag2', { ...reward, stock: 50 }, 4), 'saved');
    assert.equal((await adminDb.doc('rewards/panel_bag2').get()).data()!.stock, 50);
  });
});

describe('Admin paneli: oluşturulan içerik mobil uygulamada seçili dile göre', () => {
  const created: string[] = [];
  // Test dosyaları alfabetik sırayla çalışır: eklenen sorular diğer dosyaların kategori varsayımlarını
  // (ör. düello "10'dan az soru") bozmasın diye sonradan silinir.
  after(async () => {
    await Promise.all(created.map((id) => adminDb.doc(`quizQuestions/${id}`).delete()));
  });
  test('panelden eklenen iki dilli sorular yarışmada her iki dili taşır; doğru cevap sızmaz', async () => {
    // Yalnızca İZOLE ortam: 'literature' havuzunu panel sorularıyla belirleyici yap
    const old = await adminDb.collection('quizQuestions').where('category', '==', 'literature').get();
    await Promise.all(old.docs.map((d) => d.ref.delete()));
    for (let i = 0; i < 10; i++) {
      const ref = await adminDb.collection('quizQuestions').add({
        category: 'literature', text: `Panel sorusu ${i}?`, options: [`A${i}`, `B${i}`, `C${i}`, `D${i}`],
        text_en: `Panel question ${i}?`, options_en: [`EA${i}`, `EB${i}`, `EC${i}`, `ED${i}`],
        correctIndex: i % 4, explanation: null, published: true,
        createdAt: FieldValue.serverTimestamp(), updatedAt: FieldValue.serverTimestamp(),
      });
      created.push(ref.id);
    }
    const u = await createTestUser();
    const s = await u.call<any>('startQuiz', { category: 'literature' });
    assert.equal(s.questions.length, 10);
    for (const q of s.questions) {
      assert.deepEqual(Object.keys(q).sort(), ['id', 'options', 'options_en', 'text', 'text_en']);
      const n = /Panel sorusu (\d+)\?/.exec(q.text)![1];
      assert.equal(q.text_en, `Panel question ${n}?`);
      assert.deepEqual(q.options_en, [`EA${n}`, `EB${n}`, `EC${n}`, `ED${n}`]);
    }
    const answers = s.questions.map((q: any) => Number(/(\d+)\?/.exec(q.text)![1]) % 4);
    const r = await u.call<any>('submitQuiz', { sessionId: s.sessionId, answers });
    assert.equal(r.correctCount, 10);
  });
});
