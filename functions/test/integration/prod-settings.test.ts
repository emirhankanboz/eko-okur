/**
 * D2 (2026-11-30): ÜRETİMLE EŞDEĞER ayarlar — soru havuzu önbelleği (5 dk) + başlatma hız sınırı (2 sn aralık, 10 dk'da 20).
 *
 * Bu dosya YALNIZCA ayrı izole proje `demo-eko-okur-prodlike-test` ile çalışır (scripts/test-functions-isolated.sh ikinci
 * çalıştırması; ayrı portlar/TEMP aynı). O projede `questionPool.ts` / `startRate.ts` içindeki test gevşetmeleri
 * (`GCLOUD_PROJECT === 'demo-eko-okur-isolated-test'`) GEÇERLİ DEĞİLDİR → canlıdaki değerler kullanılır.
 * Ana izole çalıştırmada (demo-eko-okur-isolated-test) dosya kendini atlar.
 * Saat: Functions emulator gerçek saati kullanır; 10 dakikalık pencere, sınır kaydı (users/{uid}/limits/starts) Admin SDK
 * ile geçmiş zaman damgalarıyla hazırlanarak beklemeden sınanır. 5 dakikalık havuz yenilemesi süreç içi sahte saatle
 * start-limits.test.ts'te sınanır; burada önbelleğin GERÇEK fonksiyon örneğinde etkin olduğu gözlenir.
 */
import { describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { adminDb, createTestUser, expectCallError, PROJECT_ID } from './helpers';
import { START_LIMIT } from '../../src/lib/rules';
import { REASONS } from '../../src/lib/errors';

const PRODLIKE = PROJECT_ID === 'demo-eko-okur-prodlike-test';
const opts = { skip: PRODLIKE ? false : 'yalnızca demo-eko-okur-prodlike-test projesinde (üretim eşdeğeri ayarlar)' };
const sleep = (ms: number) => new Promise((r) => setTimeout(r, ms));

async function seed(category: string, n: number, tag: string, published = true) {
  const batch = adminDb.batch();
  const ids: string[] = [];
  for (let i = 0; i < n; i++) {
    const ref = adminDb.collection('quizQuestions').doc(`prod_${tag}_${i}`);
    ids.push(ref.id);
    batch.set(ref, {
      text: `${category} üretim sorusu ${tag} ${i}?`, options: ['a', 'b', 'c', 'd'], correctIndex: 2, category, published,
      text_en: `Prodlike question ${tag} ${i}?`, options_en: ['A', 'B', 'C', 'D'],
    });
  }
  await batch.commit();
  return ids;
}
const history = async (uid: string, kind: string): Promise<number[]> =>
  ((await adminDb.doc(`users/${uid}/limits/starts`).get()).data()?.[kind] as number[] | undefined) ?? [];
async function reason(p: Promise<unknown>) {
  try {
    await p;
    return 'ok';
  } catch (e: any) {
    return `${e.code}:${e.details?.reason}:${e.message}`;
  }
}

describe('D2 — üretim eşdeğeri ayarlar (demo-eko-okur-prodlike-test)', opts, () => {
  test('ayar: 2 sn aralık GERÇEKTEN etkin (test gevşetmesi bu projede yok)', async () => {
    const u = await createTestUser();
    assert.ok((await u.call<any>('startGame')).sessionId);
    const r = await reason(u.call('startGame'));
    assert.equal(r, `functions/resource-exhausted:tooManyStarts:${REASONS.tooManyStarts()}`, 'Türkçe mesaj + kalıcı sebep kodu');
  });

  test('2 sn altı reddedilir, 2 sn sonrası kabul; reddedilen başlatma hak TÜKETMEZ ve oturum yazmaz', async () => {
    await seed('general', 12, `g${Date.now().toString(36)}`);
    const u = await createTestUser();
    assert.ok((await u.call<any>('startQuiz', { category: 'general' })).sessionId);
    await expectCallError(u.call('startQuiz', { category: 'general' }), 'resource-exhausted');
    await expectCallError(u.call('startQuiz', { category: 'general' }), 'resource-exhausted');
    assert.equal((await history(u.uid, 'quiz')).length, 1, 'reddedilenler geçmişe eklenmez');
    assert.equal((await adminDb.collection('quizSessions').where('uid', '==', u.uid).get()).size, 1);
    await sleep(START_LIMIT.minGapMs + 300);
    assert.ok((await u.call<any>('startQuiz', { category: 'general' })).sessionId);
    assert.equal((await history(u.uid, 'quiz')).length, 2);
    // Türler bağımsız: quiz'in hemen ardından oyun başlatılabilir.
    assert.ok((await u.call<any>('startGame')).sessionId);
  });

  test('farklı kullanıcılar birbirini etkilemez', async () => {
    const a = await createTestUser();
    const b = await createTestUser();
    assert.ok((await a.call<any>('startGame')).sessionId);
    assert.ok((await b.call<any>('startGame')).sessionId, 'a\'nın aralığı b\'yi etkilemez');
    await expectCallError(a.call('startGame'), 'resource-exhausted');
  });

  test('eşzamanlı 5 başlatma: aynı 2 sn içinde ikinci başlatma yok; başarılı = kayıt = oturum', async () => {
    const u = await createTestUser();
    const r = await Promise.allSettled([1, 2, 3, 4, 5].map(() => u.call<any>('startGame')));
    const ok = r.filter((x) => x.status === 'fulfilled').length;
    const h = await history(u.uid, 'game');
    console.log(`D2 eşzamanlı: başarılı=${ok} geçmiş=${JSON.stringify(h.map((t) => t - h[0]))}`);
    // Transaction çakışmasında yeniden denenen bir istek 2 sn'den SONRA işlenirse meşru olarak kabul edilir (emulator
    // gözlemi: ikinci kayıt +3,6 sn). Güvenlik değişmezi: aynı 2 sn içinde iki başlatma YOK; reddedilenler kayıt/oturum
    // oluşturmaz; başarılı sayısı = kayıt = oturum.
    assert.ok(ok >= 1 && ok < 5, `başarılı=${ok}`);
    assert.equal(h.length, ok, 'yalnızca başarılı başlatmalar kaydedilir');
    for (let i = 1; i < h.length; i++) assert.ok(h[i] - h[i - 1] >= START_LIMIT.minGapMs, `aralık ${h[i] - h[i - 1]} ms`);
    assert.equal((await adminDb.collection('gameSessions').where('uid', '==', u.uid).get()).size, ok);
  });

  test('10 dakikada 20 sınırı ve pencerenin yenilenmesi (geçmiş zaman damgalarıyla, beklemeden)', async () => {
    const u = await createTestUser();
    const now = Date.now();
    // 20 başlatma son 10 dk içinde (en yenisi 5 sn önce → aralık sorun değil) → 21. reddedilir
    await adminDb.doc(`users/${u.uid}/limits/starts`).set({
      game: Array.from({ length: START_LIMIT.max }, (_, i) => now - 9 * 60_000 + i * 20_000).map((t) => Math.min(t, now - 5_000)),
    });
    await expectCallError(u.call('startGame'), 'resource-exhausted');
    // Pencere kayınca (hepsi 10 dk'dan eski) yeniden başlatılabilir; eskiler geçmişten düşer.
    await adminDb.doc(`users/${u.uid}/limits/starts`).set({
      game: Array.from({ length: START_LIMIT.max }, (_, i) => now - START_LIMIT.windowMs - 60_000 - i),
    });
    assert.ok((await u.call<any>('startGame')).sessionId);
    assert.equal((await history(u.uid, 'game')).length, 1, 'pencere dışı kayıtlar temizlendi');
    // 19 kayıt + 1 hak: biri geçer, sonraki (aralık dolsa bile) pencere sınırına takılır
    await adminDb.doc(`users/${u.uid}/limits/starts`).set({
      game: Array.from({ length: START_LIMIT.max - 1 }, (_, i) => now - 5 * 60_000 + i),
    });
    assert.ok((await u.call<any>('startGame')).sessionId);
    await sleep(START_LIMIT.minGapMs + 300);
    await expectCallError(u.call('startGame'), 'resource-exhausted');
  });

  test('soru havuzu önbelleği gerçek fonksiyon örneğinde etkin: TTL içinde pasifleştirilen sorular başlamış oturumu bozmaz', async () => {
    const tag = `p${Date.now().toString(36)}`;
    const ids = await seed('environment', 12, tag);
    const u1 = await createTestUser();
    const s1 = await u1.call<any>('startQuiz', { category: 'environment' });
    assert.ok(s1.questions.every((q: any) => !('correctIndex' in q)), 'doğru cevap istemciye gitmez');
    // Yönetici tüm soruları pasifleştirir; önbellek (5 dk) içinde yeni başlatma yine çalışır (havuz yeniden OKUNMAZ).
    const batch = adminDb.batch();
    for (const id of ids) batch.update(adminDb.doc(`quizQuestions/${id}`), { published: false });
    const other = await adminDb.collection('quizQuestions').where('category', '==', 'environment').where('published', '==', true).get();
    for (const d of other.docs) batch.update(d.ref, { published: false });
    await batch.commit();
    const u2 = await createTestUser();
    const s2 = await u2.call<any>('startQuiz', { category: 'environment' });
    assert.ok(s2.sessionId && s2.questions.length > 0, 'yayında soru kalmadığı hâlde önbellekteki havuzdan başladı → önbellek etkin');
    // Başlamış oturumun cevap bütünlüğü: oturumdaki doğru cevaplar kopyadır; soruların sonradan değişmesi etkilemez.
    const sess = (await adminDb.doc(`quizSessions/${s1.sessionId}`).get()).data()!;
    assert.ok(Array.isArray(sess.correct) && sess.correct.every((c: number) => c === 2));
  });

  test('silinmiş hesap başlatamaz', async () => {
    const u = await createTestUser();
    await u.call('deleteAccount');
    assert.notEqual(await reason(u.call('startGame')), 'ok');
  });
});
