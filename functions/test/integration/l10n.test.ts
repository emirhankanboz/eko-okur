/**
 * L-Aşama 4 — İZOLE emulator entegrasyon testleri (helpers.ts fail-closed korumasıyla):
 * hata sebep kodları, içerik güncelleme scripti (dry-run/uygulama/idempotans/hedef dışı alan yok),
 * iki dilli yarışma, dil karışık düellolar ve eski (İngilizcesiz) düello uyumluluğu.
 */
import { before, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { createHash } from 'crypto';
import { SEED_QUESTIONS, SeedQuestion } from '../../scripts/seed-questions';
import { applyContentUpdates, planContentUpdates, seedQuestionId, summarize } from '../../scripts/l10n-content';
import { DEFAULT_REWARDS } from '../../src/config';
import { adminDb, createTestUser, makeMarketEligible, rid, TestUser } from './helpers';

async function makeFriends(a: TestUser, b: TestUser) {
  await a.call('sendFriendRequest', { username: b.username });
  const incoming = await adminDb.collection('friendRequests').where('to', '==', b.uid).where('from', '==', a.uid).get();
  await b.call('respondFriendRequest', { requestId: incoming.docs[0].id, accept: true });
}

async function callError(p: Promise<unknown>): Promise<{ code: string; message: string; details: any }> {
  try {
    await p;
  } catch (e) {
    return e as never;
  }
  throw new Error('Hata bekleniyordu');
}

/** Bir koleksiyonun tüm belgelerinin (yol → veri) haritası. */
async function dump(collection: string): Promise<Map<string, Record<string, unknown>>> {
  const snap = await adminDb.collection(collection).get();
  return new Map(snap.docs.map((d) => [d.ref.path, d.data()]));
}
const hash = (m: Map<string, unknown>) =>
  createHash('sha256').update(JSON.stringify([...m.entries()].sort(([a], [b]) => a.localeCompare(b)))).digest('hex');

const byTrText = new Map(SEED_QUESTIONS.map((q) => [q.text, q]));
const seedOf = (q: { text: string }): SeedQuestion => {
  const s = byTrText.get(q.text);
  assert.ok(s, `tohumda yok: ${q.text}`);
  return s!;
};

describe('Sunucu hata sebepleri (istemci SDK üzerinden)', () => {
  test('iş kuralı hatası: kod + Türkçe mesaj aynı, details.reason eklendi', async () => {
    const u = await createTestUser();
    const e = await callError(u.call('sendFriendRequest', { username: u.username }));
    assert.equal(e.code, 'functions/invalid-argument');
    assert.equal(e.message, 'Kendine arkadaşlık isteği gönderemezsin.');
    assert.deepEqual(e.details, { reason: 'friendSelf' });
  });
  test('alan doğrulama: kararlı alan anahtarı', async () => {
    const u = await createTestUser();
    const e = await callError(u.call('startQuiz', { category: 'xx' }));
    assert.equal(e.message, 'Kategori geçersiz.');
    assert.deepEqual(e.details, { reason: 'fieldInvalid', params: { field: 'category' } });
  });
  test('var olan detay anahtarı (emailNotVerified) korunur', async () => {
    const u = await createTestUser();
    const e = await callError(u.call('redeemReward', { requestId: rid(), rewardId: 'nope' }));
    assert.equal(e.code, 'functions/failed-precondition');
    assert.equal(e.details.emailNotVerified, true);
    assert.equal(e.details.reason, 'emailNotVerified');
  });
});

describe('İçerik güncelleme scripti + iki dilli yarışma/düello', () => {
  let oldDuel: { a: TestUser; b: TestUser; duelId: string };
  let claimId: string;
  let baseline: { questions: Map<string, Record<string, unknown>>; rewards: Map<string, Record<string, unknown>> };
  let otherHashes: Record<string, string>;

  before(async () => {
    // Yalnızca İZOLE ortam (helpers.ts canlı port/projeyi reddeder): soru havuzunu belirleyici yap.
    const all = await adminDb.collection('quizQuestions').get();
    await Promise.all(all.docs.map((d) => d.ref.delete()));
    // ESKİ biçim (İngilizcesiz) tohum — seed.ts'nin önceki sürümüyle aynı alanlar
    const batch = adminDb.batch();
    for (const q of SEED_QUESTIONS) {
      const { text_en: _t, options_en: _o, ...tr } = q;
      batch.set(adminDb.doc(`quizQuestions/${seedQuestionId(q.category, q.text)}`), {
        ...tr, explanation: q.explanation ?? null, published: true, createdAt: new Date(0),
      });
    }
    // Yönetici düzenlemiş soru (mismatch) ve önceden elle çevrilmiş soru (conflict)
    const env0 = SEED_QUESTIONS[0];
    const env1 = SEED_QUESTIONS[1];
    batch.update(adminDb.doc(`quizQuestions/${seedQuestionId(env0.category, env0.text)}`), { text: env0.text + ' (düzenlendi)' });
    batch.update(adminDb.doc(`quizQuestions/${seedQuestionId(env1.category, env1.text)}`), { text_en: 'Custom', options_en: ['1', '2', '3', '4'] });
    // Ödüller: cloth_bag eski biçim, tree zaten çevrilmiş, pet_food YOK (script oluşturmamalı)
    const [bag, tree] = DEFAULT_REWARDS;
    batch.set(adminDb.doc('rewards/cloth_bag'), { name: bag.name, description: bag.description, priceXp: bag.priceXp, icon: bag.icon, stock: 7, order: 1, active: true });
    batch.set(adminDb.doc('rewards/tree'), { name: tree.name, description: tree.description, name_en: tree.name_en, description_en: tree.description_en, priceXp: tree.priceXp, icon: tree.icon, stock: 50, order: 2, active: true });
    await batch.commit();
    await adminDb.doc('rewards/pet_food').delete();

    // Güncellemeden ÖNCE: gerçek bir talep ve İngilizcesiz bir düello (geçmiş korunmalı)
    const buyer = await createTestUser();
    await makeMarketEligible(buyer, 6000);
    claimId = (await buyer.call<any>('redeemReward', { requestId: rid(), rewardId: 'cloth_bag' })).claimId;
    const a = await createTestUser();
    const b = await createTestUser();
    await makeFriends(a, b);
    const { duelId } = await a.call<any>('startDuel', { toUid: b.uid, category: 'general' });
    oldDuel = { a, b, duelId };

    baseline = { questions: await dump('quizQuestions'), rewards: await dump('rewards') };
    otherHashes = {};
    for (const c of ['users', 'rewardClaims', 'duelSessions', 'publicProfiles', 'friends']) otherHashes[c] = hash(await dump(c));
  });

  test('dry-run hiçbir şey yazmaz ve doğru planı üretir', async () => {
    const plan = await planContentUpdates(adminDb);
    assert.deepEqual(summarize(plan), { update: 35, unchanged: 1, missing: 1, mismatch: 1, conflict: 1 });
    assert.equal(plan.find((p) => p.path === 'rewards/pet_food')!.status, 'missing');
    assert.equal(plan.find((p) => p.path === 'rewards/tree')!.status, 'unchanged');
    assert.equal(plan.find((p) => p.path === 'rewards/cloth_bag')!.status, 'update');
    assert.equal(hash(await dump('quizQuestions')), hash(baseline.questions));
    assert.equal(hash(await dump('rewards')), hash(baseline.rewards));
  });

  test('uygulama YALNIZCA hedef alanları ekler; diğer her şey aynen kalır', async () => {
    const plan = await planContentUpdates(adminDb);
    assert.equal(await applyContentUpdates(adminDb, plan), 35);

    const qAfter = await dump('quizQuestions');
    assert.equal(qAfter.size, baseline.questions.size);
    let translated = 0;
    for (const [path, old] of baseline.questions) {
      const now = { ...qAfter.get(path)! };
      if (old.text_en === undefined && now.text_en !== undefined) {
        const s = SEED_QUESTIONS.find((q) => `quizQuestions/${seedQuestionId(q.category, q.text)}` === path)!;
        assert.equal(now.text_en, s.text_en);
        assert.deepEqual(now.options_en, s.options_en);
        delete now.text_en;
        delete now.options_en;
        translated++;
      }
      assert.deepEqual(now, old, `hedef dışı değişiklik: ${path}`);
    }
    assert.equal(translated, 34);
    // mismatch ve conflict belgelerine dokunulmadı
    const c = qAfter.get(`quizQuestions/${seedQuestionId(SEED_QUESTIONS[1].category, SEED_QUESTIONS[1].text)}`)!;
    assert.equal(c.text_en, 'Custom');

    const rAfter = await dump('rewards');
    assert.equal(rAfter.size, baseline.rewards.size);
    assert.equal(rAfter.has('rewards/pet_food'), false);
    const bag = { ...rAfter.get('rewards/cloth_bag')! };
    assert.equal(bag.name_en, DEFAULT_REWARDS[0].name_en);
    assert.equal(bag.description_en, DEFAULT_REWARDS[0].description_en);
    delete bag.name_en;
    delete bag.description_en;
    assert.deepEqual(bag, baseline.rewards.get('rewards/cloth_bag')); // stok (6), fiyat, ad aynen
    assert.equal(bag.stock, 6);

    for (const [col, h] of Object.entries(otherHashes)) assert.equal(hash(await dump(col)), h, `${col} değişti`);
    const claim = (await adminDb.doc(`rewardClaims/${claimId}`).get()).data()!;
    assert.equal(claim.rewardName, 'Bez Çanta'); // geçmiş talep özgün haliyle
    assert.equal(claim.status, 'pending');
  });

  test('ikinci çalıştırma idempotent: yazılacak bir şey kalmaz', async () => {
    const snapQ = hash(await dump('quizQuestions'));
    const plan = await planContentUpdates(adminDb);
    assert.deepEqual(summarize(plan), { update: 0, unchanged: 36, missing: 1, mismatch: 1, conflict: 1 });
    assert.equal(await applyContentUpdates(adminDb, plan), 0);
    assert.equal(hash(await dump('quizQuestions')), snapQ);
  });

  test('yarışma iki dilli soru döner; doğru cevap sızmaz; indeksler iki dilde aynı', async () => {
    const u = await createTestUser();
    const s = await u.call<any>('startQuiz', { category: 'general' });
    assert.equal(s.questions.length, 10);
    const answers: number[] = [];
    for (const q of s.questions) {
      assert.deepEqual(Object.keys(q).sort(), ['id', 'options', 'options_en', 'text', 'text_en']);
      const seed = seedOf(q);
      assert.deepEqual(q.options, seed.options);
      assert.equal(q.text_en, seed.text_en);
      assert.deepEqual(q.options_en, seed.options_en);
      // İngilizce oyuncu doğru seçeneği İngilizce metinden seçer → aynı indeks
      answers.push(q.options_en.indexOf(seed.options_en[seed.correctIndex]));
      assert.equal(answers.at(-1), q.options.indexOf(seed.options[seed.correctIndex]));
    }
    const r = await u.call<any>('submitQuiz', { sessionId: s.sessionId, answers });
    assert.equal(r.correctCount, 10);
    assert.deepEqual(r.correctIndexes, s.questions.map((q: any) => seedOf(q).correctIndex));
  });

  for (const [la, lb] of [['tr', 'tr'], ['en', 'en'], ['tr', 'en']] as const) {
    test(`düello ${la.toUpperCase()}-${lb.toUpperCase()}: aynı sorular, dil bağımsız puanlama`, async () => {
      const a = await createTestUser();
      const b = await createTestUser();
      await makeFriends(a, b);
      const { duelId } = await a.call<any>('startDuel', { toUid: b.uid, category: 'general' });
      const legA = await a.call<any>('startDuelLeg', { duelId });
      const legB = await b.call<any>('startDuelLeg', { duelId });
      assert.deepEqual(legA.questions, legB.questions);
      const pick = (q: any, lang: 'tr' | 'en', right: boolean) => {
        const s = seedOf(q);
        const idx = lang === 'en' ? q.options_en.indexOf(s.options_en[s.correctIndex]) : q.options.indexOf(s.options[s.correctIndex]);
        assert.ok(idx >= 0);
        return right ? idx : (idx + 1) % 4;
      };
      for (const q of legA.questions) {
        assert.equal(q.correctIndex, undefined);
        assert.equal(q.explanation, undefined);
        assert.ok(q.text_en && q.options_en.length === 4);
      }
      for (let i = 0; i < 10; i++) {
        const r = await a.call<any>('submitDuelAnswer', { duelId, questionIndex: i, answerIndex: pick(legA.questions[i], la, true) });
        assert.equal(r.correct, true);
      }
      for (let i = 0; i < 10; i++) {
        const r = await b.call<any>('submitDuelAnswer', { duelId, questionIndex: i, answerIndex: pick(legB.questions[i], lb, i < 5) });
        assert.equal(r.correct, i < 5);
      }
      const d = (await adminDb.doc(`duelSessions/${duelId}`).get()).data()!;
      assert.equal(d.status, 'completed');
      assert.equal(d.result.winnerUid, a.uid);
      assert.equal(d.legs[a.uid].score, 10);
      assert.equal(d.legs[b.uid].score, 5);
      assert.equal((await adminDb.doc(`users/${a.uid}/duels/${duelId}`).get()).data()!.outcome, 'win');
      assert.equal((await adminDb.doc(`users/${b.uid}/duels/${duelId}`).get()).data()!.outcome, 'loss');
      // Snapshot iki dili de saklar; doğru cevap yalnızca sunucuda
      assert.ok(d.questions.every((q: any) => typeof q.text_en === 'string' && typeof q.correctIndex === 'number'));
    });
  }

  test('güncellemeden ÖNCE başlamış (İngilizcesiz) düello aynen oynanır — Türkçe geri dönüş', async () => {
    const { a, b, duelId } = oldDuel;
    const legA = await a.call<any>('startDuelLeg', { duelId });
    assert.equal(legA.questions.length, 10);
    for (const q of legA.questions) assert.deepEqual(Object.keys(q).sort(), ['options', 'text']);
    await b.call('startDuelLeg', { duelId });
    for (let i = 0; i < 10; i++) {
      const s = seedOf(legA.questions[i]);
      await a.call('submitDuelAnswer', { duelId, questionIndex: i, answerIndex: s.correctIndex });
      await b.call('submitDuelAnswer', { duelId, questionIndex: i, answerIndex: (s.correctIndex + 1) % 4 });
    }
    const d = (await adminDb.doc(`duelSessions/${duelId}`).get()).data()!;
    assert.equal(d.status, 'completed');
    assert.equal(d.result.winnerUid, a.uid);
    assert.equal(d.legs[a.uid].score, 10);
    assert.equal(d.legs[b.uid].score, 0);
    assert.ok(d.questions.every((q: any) => q.text_en === undefined));
  });
});
