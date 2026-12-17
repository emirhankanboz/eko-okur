/**
 * D2 (2026-11-28): soru havuzu önbelleği (süreç içi, sahte saatle) + başlatma hız sınırı (callable) — YALNIZCA izole emulator.
 */
import { describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { adminDb, createTestUser, expectCallError } from './helpers';
import { playableQuestions, poolStats, POOL_TTL_MS, resetPoolCacheForTests } from '../../src/lib/questionPool';
import { col } from '../../src/lib/firebase';
import { START_LIMIT } from '../../src/lib/rules';

async function seed(category: string, n: number, tag: string) {
  const ids: string[] = [];
  const batch = adminDb.batch();
  for (let i = 0; i < n; i++) {
    const ref = adminDb.collection('quizQuestions').doc(`pool_${tag}_${i}`);
    ids.push(ref.id);
    batch.set(ref, {
      text: `${category} havuz sorusu ${tag} ${i}?`, options: ['a', 'b', 'c', 'd'], correctIndex: 1, category, published: true,
      text_en: `Pool question ${tag} ${i}?`, options_en: ['A', 'B', 'C', 'D'],
    });
  }
  await batch.commit();
  return ids;
}

describe('Soru havuzu önbelleği (süreç içi)', () => {
  test('ilk çağrı yükler, sonrakiler önbellekten; TTL dolunca yeniden; eşzamanlı tek yükleme; pasif soru TTL sonra düşer', async () => {
    let now = 1_000_000;
    resetPoolCacheForTests(() => now);
    const ids = await seed('environment', 12, `c${Date.now().toString(36)}`);
    const first = await playableQuestions('environment', 500, 'test');
    assert.equal(poolStats.loads, 1);
    assert.ok(ids.every((id) => first.some((q) => q.id === id)));
    const q = first.find((x) => x.id === ids[0])!;
    assert.equal(q.data.correctIndex, 1);
    assert.deepEqual(q.data.options_en, ['A', 'B', 'C', 'D'], 'TR/EN içerik ve doğru indeks korunur');
    assert.ok(Object.isFrozen(first) && Object.isFrozen(q.data), 'önbellek değiştirilemez');

    await playableQuestions('environment', 500, 'test');
    assert.deepEqual([poolStats.loads, poolStats.hits], [1, 1]);

    await adminDb.doc(`quizQuestions/${ids[0]}`).update({ published: false }); // yönetici pasifleştirdi
    now += POOL_TTL_MS - 1;
    assert.ok((await playableQuestions('environment', 500, 'test')).some((x) => x.id === ids[0]), 'TTL içinde eski havuz');
    now += 2;
    const fresh = await playableQuestions('environment', 500, 'test');
    assert.equal(poolStats.loads, 2);
    assert.ok(!fresh.some((x) => x.id === ids[0]), 'TTL sonrası pasif soru kullanılmaz');

    now += POOL_TTL_MS;
    await Promise.all([1, 2, 3, 4].map(() => playableQuestions('environment', 500, 'test')));
    assert.equal(poolStats.loads, 3, 'eşzamanlı istekler tek yükleme');
    await assert.rejects(playableQuestions('yok' as string, 500, 'test'));
  });

  test('başarısız sorgu önbelleğe alınmaz; sonraki çağrı yeniden dener', async () => {
    resetPoolCacheForTests(() => 2_000_000);
    const orig = col.quizQuestions;
    let fail = true;
    (col as { quizQuestions: typeof orig }).quizQuestions = () => {
      if (fail) throw new Error('geçici hata');
      return orig();
    };
    try {
      await assert.rejects(playableQuestions('literature', 500, 'test'));
      fail = false;
      await playableQuestions('literature', 500, 'test');
      assert.equal(poolStats.loads, 2);
    } finally {
      (col as { quizQuestions: typeof orig }).quizQuestions = orig;
      resetPoolCacheForTests();
    }
  });
});

describe('Başlatma hız sınırı (callable)', () => {
  const fill = async (uid: string, kind: string, n: number) =>
    adminDb.doc(`users/${uid}/limits/starts`).set({ [kind]: Array.from({ length: n }, (_, i) => Date.now() - 60_000 + i) });

  test('pencere dolunca quiz/oyun/düello başlatma reddedilir; türler bağımsız; normal başlatma serbest', async () => {
    await seed('general', 12, `g${Date.now().toString(36)}`);
    const u = await createTestUser();
    const s = await u.call<any>('startQuiz', { category: 'general' });
    assert.ok(s.sessionId);
    assert.ok(s.questions.every((q: any) => !('correctIndex' in q) && !('explanation' in q)), 'doğru cevap istemciye gitmez');
    assert.ok((await u.call<any>('startGame')).sessionId);
    await fill(u.uid, 'quiz', START_LIMIT.max);
    await expectCallError(u.call('startQuiz', { category: 'general' }), 'resource-exhausted');
    assert.ok((await u.call<any>('startGame')).sessionId, 'oyun sınırı ayrı');
    await fill(u.uid, 'game', START_LIMIT.max);
    await expectCallError(u.call('startGame'), 'resource-exhausted');
    try {
      await u.call('startGame');
    } catch (e: any) {
      assert.equal(e.details.reason, 'tooManyStarts');
    }
    const f = await createTestUser();
    await u.call('sendFriendRequest', { username: f.username });
    const req = await adminDb.collection('friendRequests').where('to', '==', f.uid).get();
    await f.call('respondFriendRequest', { requestId: req.docs[0].id, accept: true });
    await fill(u.uid, 'duel', START_LIMIT.max);
    await expectCallError(u.call('startDuel', { toUid: f.uid, category: 'general' }), 'resource-exhausted');
    assert.equal((await adminDb.collection('duelSessions').where('uidA', '==', u.uid).get()).size, 0, 'reddedilen başlatma yazmaz');
  });

  test('eşzamanlı başlatmalar transaction ile sıralanır: pencerede 1 hak kaldıysa yalnızca biri başarılı', async () => {
    await seed('literature', 12, `l${Date.now().toString(36)}`);
    const u = await createTestUser();
    await fill(u.uid, 'quiz', START_LIMIT.max - 1);
    const r = await Promise.allSettled([1, 2, 3].map(() => u.call<any>('startQuiz', { category: 'literature' })));
    assert.equal(r.filter((x) => x.status === 'fulfilled').length, 1);
    assert.equal((await adminDb.collection('quizSessions').where('uid', '==', u.uid).get()).size, 1);
  });

  test('silinmiş hesap oyun başlatamaz; sınır kaydı istemciye kapalı ve hesapla silinir', async () => {
    const u = await createTestUser();
    await u.call('startGame');
    assert.ok((await adminDb.doc(`users/${u.uid}/limits/starts`).get()).exists);
    await u.call('deleteAccount');
    assert.equal((await adminDb.doc(`users/${u.uid}/limits/starts`).get()).exists, false);
    try {
      await u.call('startGame');
      assert.fail('başlatmamalıydı');
    } catch (e: any) {
      assert.notEqual(e.code, undefined);
      assert.notEqual(e.message, 'başlatmamalıydı');
    }
  });
});
