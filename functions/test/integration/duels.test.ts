import { describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { pairKey } from '../../src/lib/rules';
import { adminDb, createTestUser, expectCallError, TestUser, userDoc } from './helpers';

/** İki kullanıcıyı arkadaş yapar (gerçek sendFriendRequest/respondFriendRequest akışıyla). */
async function makeFriends(a: TestUser, b: TestUser) {
  await a.call('sendFriendRequest', { username: b.username });
  const incoming = await adminDb.collection('friendRequests').where('to', '==', b.uid).where('from', '==', a.uid).get();
  await b.call('respondFriendRequest', { requestId: incoming.docs[0].id, accept: true });
}

/** Yönetici yetkisiyle belirli bir kategoride n yayınlanmış soru tohumlar (duel'in soru havuzu için). */
async function seedQuestions(n = 10, category: 'general' | 'environment' | 'literature' = 'general') {
  const batch = adminDb.batch();
  const ids: string[] = [];
  for (let i = 0; i < n; i++) {
    const ref = adminDb.collection('quizQuestions').doc();
    ids.push(ref.id);
    batch.set(ref, {
      text: `${category} Soru ${i}?`,
      options: ['a', 'b', 'c', 'd'],
      correctIndex: 0,
      category,
      published: true,
    });
  }
  await batch.commit();
  return ids;
}

describe('Düello: oluşturma ve kilit', () => {
  test('sadece arkadaşlar düello başlatabilir; başarısız istek için yanlışlıkla kart/bildirim üretilmez', async () => {
    await seedQuestions();
    const a = await createTestUser();
    const b = await createTestUser();
    await expectCallError(a.call('startDuel', { toUid: b.uid, category: 'general' }), 'failed-precondition');
    // Kart = bildirim kaynağı (NotificationDot bu koleksiyonu dinler): başarısız oluşturma
    // işleminde HİÇBİR tarafa yanlışlıkla kart/bildirim yazılmamalı.
    const cardsA = await adminDb.collection(`users/${a.uid}/duels`).get();
    const cardsB = await adminDb.collection(`users/${b.uid}/duels`).get();
    assert.equal(cardsA.size, 0);
    assert.equal(cardsB.size, 0);
  });

  test('yetersiz soru nedeniyle başarısız oluşturma da kart/bildirim üretmez', async () => {
    await seedQuestions(3, 'literature');
    const a = await createTestUser();
    const b = await createTestUser();
    await makeFriends(a, b);
    await expectCallError(a.call('startDuel', { toUid: b.uid, category: 'literature' }), 'failed-precondition');
    const cardsB = await adminDb.collection(`users/${b.uid}/duels`).get();
    assert.equal(cardsB.size, 0);
  });

  test('arkadaşlar arasında düello oluşur; her ikisinin de kartı yazılır', async () => {
    await seedQuestions();
    const a = await createTestUser();
    const b = await createTestUser();
    await makeFriends(a, b);
    const res = await a.call<any>('startDuel', { toUid: b.uid, category: 'general' });
    assert.ok(res.duelId);
    const cardA = await adminDb.doc(`users/${a.uid}/duels/${res.duelId}`).get();
    const cardB = await adminDb.doc(`users/${b.uid}/duels/${res.duelId}`).get();
    assert.equal(cardA.data()!.overallStatus, 'open');
    assert.equal(cardB.data()!.opponentUid, a.uid);
    const duel = await adminDb.doc(`duelSessions/${res.duelId}`).get();
    assert.equal(duel.data()!.questions.length, 10);
    // Doğru cevap anahtarı sunucu belgesinde var ama hiçbir callable bunu istemciye döndürmez.
    assert.ok(typeof duel.data()!.questions[0].correctIndex === 'number');
  });

  test('aynı çift arasında ikinci açık düello reddedilir (race-condition-safe kilit)', async () => {
    await seedQuestions();
    const a = await createTestUser();
    const b = await createTestUser();
    await makeFriends(a, b);
    await a.call('startDuel', { toUid: b.uid, category: 'general' });
    await expectCallError(a.call('startDuel', { toUid: b.uid, category: 'general' }), 'already-exists');
    await expectCallError(b.call('startDuel', { toUid: a.uid, category: 'general' }), 'already-exists');
  });

  test('eşzamanlı startDuel çağrılarından sadece biri başarılı olur', async () => {
    await seedQuestions();
    const a = await createTestUser();
    const b = await createTestUser();
    await makeFriends(a, b);
    const results = await Promise.allSettled([a.call('startDuel', { toUid: b.uid, category: 'general' }), a.call('startDuel', { toUid: b.uid, category: 'general' })]);
    const fulfilled = results.filter((r) => r.status === 'fulfilled');
    const rejected = results.filter((r) => r.status === 'rejected');
    assert.equal(fulfilled.length, 1);
    assert.equal(rejected.length, 1);
  });

  test('kategori zorunludur ve geçersiz kategori reddedilir', async () => {
    await seedQuestions();
    const a = await createTestUser();
    const b = await createTestUser();
    await makeFriends(a, b);
    await expectCallError(a.call('startDuel', { toUid: b.uid }), 'invalid-argument');
    await expectCallError(a.call('startDuel', { toUid: b.uid, category: 'nope' }), 'invalid-argument');
  });

  // NOT: Bu test, 'literature' kategorisinde SONRADAN soru eklenmeden önce çalışmalıdır —
  // aksi halde havuz 10'u geçer ve reddetme beklentisi geçersiz olur (quizQuestions testler
  // arasında temizlenmiyor; kategori havuzları dosya boyunca birikir).
  test('seçilen kategoride 10\'dan az soru varsa düello oluşturulmaz', async () => {
    await seedQuestions(5, 'literature');
    const a = await createTestUser();
    const b = await createTestUser();
    await makeFriends(a, b);
    await expectCallError(a.call('startDuel', { toUid: b.uid, category: 'literature' }), 'failed-precondition');
  });

  test('yalnızca seçilen kategoriden sorular kullanılır; diğer kategorilerin soruları hiç karışmaz', async () => {
    await seedQuestions(10, 'environment');
    await seedQuestions(10, 'literature'); // literature havuzu artık 5+10=15, ama bu test onu test etmiyor
    const a = await createTestUser();
    const b = await createTestUser();
    await makeFriends(a, b);
    const { duelId } = await a.call<any>('startDuel', { toUid: b.uid, category: 'environment' });
    const duel = await adminDb.doc(`duelSessions/${duelId}`).get();
    assert.equal(duel.data()!.category, 'environment');
    assert.equal(duel.data()!.questions.length, 10);
    assert.ok(duel.data()!.questions.every((q: any) => (q.text as string).startsWith('environment Soru')));
  });

  test('iki oyuncu da aynı 10 soruyu aynı sırayla görür', async () => {
    await seedQuestions(10, 'general');
    const a = await createTestUser();
    const b = await createTestUser();
    await makeFriends(a, b);
    const { duelId } = await a.call<any>('startDuel', { toUid: b.uid, category: 'general' });
    const startA = await a.call<any>('startDuelLeg', { duelId });
    const startB = await b.call<any>('startDuelLeg', { duelId });
    assert.deepEqual(startA.questions, startB.questions);
  });
});

describe('Düello: iptal', () => {
  test('her iki bölüm de başlamadan iptal edilebilir; kilit serbest kalır', async () => {
    await seedQuestions();
    const a = await createTestUser();
    const b = await createTestUser();
    await makeFriends(a, b);
    const { duelId } = await a.call<any>('startDuel', { toUid: b.uid, category: 'general' });
    const r = await a.call<any>('cancelDuel', { duelId });
    assert.equal(r.ok, true);
    const card = await adminDb.doc(`users/${a.uid}/duels/${duelId}`).get();
    assert.equal(card.data()!.overallStatus, 'cancelled');
    const lock = await adminDb.doc(`duelLocks/${pairKey(a.uid, b.uid)}`).get();
    assert.equal(lock.data()!.activeDuelId, null); // kilit doğrudan serbest bırakıldı
    // Kilit serbest kaldığı için yeni bir düello başlatılabilir.
    const second = await a.call<any>('startDuel', { toUid: b.uid, category: 'general' });
    assert.ok(second.duelId);
  });

  test('bir taraf bölümüne başladıktan sonra iptal edilemez', async () => {
    await seedQuestions();
    const a = await createTestUser();
    const b = await createTestUser();
    await makeFriends(a, b);
    const { duelId } = await a.call<any>('startDuel', { toUid: b.uid, category: 'general' });
    await a.call('startDuelLeg', { duelId });
    const r = await b.call<any>('cancelDuel', { duelId });
    assert.equal(r.ok, false);
    assert.equal(r.reason, 'already_started');
  });
});

describe('Düello: oyun akışı ve puanlama', () => {
  test('bir oyuncu 10 soruyu doğru cevaplar, diğeri 10 soruyu yanlış cevaplar — skorlar sunucuda hesaplanır', async () => {
    await seedQuestions();
    const a = await createTestUser();
    const b = await createTestUser();
    await makeFriends(a, b);
    const { duelId } = await a.call<any>('startDuel', { toUid: b.uid, category: 'general' });

    const startA = await a.call<any>('startDuelLeg', { duelId });
    assert.equal(startA.started, true);
    assert.equal(startA.questions.length, 10);
    assert.equal(startA.questions[0].correctIndex, undefined); // doğru cevap asla dönmez
    assert.ok(startA.remainingMs > 0 && startA.remainingMs <= 150_000);

    for (let i = 0; i < 10; i++) {
      const r = await a.call<any>('submitDuelAnswer', { duelId, questionIndex: i, answerIndex: 0 }); // hepsi doğru (correctIndex=0)
      assert.equal(r.accepted, true);
      assert.equal(r.correct, true);
    }

    await b.call('startDuelLeg', { duelId });
    for (let i = 0; i < 10; i++) {
      const r = await b.call<any>('submitDuelAnswer', { duelId, questionIndex: i, answerIndex: 1 }); // hepsi yanlış
      assert.equal(r.accepted, true);
      assert.equal(r.correct, false);
    }

    const duel = await adminDb.doc(`duelSessions/${duelId}`).get();
    assert.equal(duel.data()!.status, 'completed');
    assert.equal(duel.data()!.result.winnerUid, a.uid);

    const cardA = await adminDb.doc(`users/${a.uid}/duels/${duelId}`).get();
    const cardB = await adminDb.doc(`users/${b.uid}/duels/${duelId}`).get();
    assert.equal(cardA.data()!.outcome, 'win');
    assert.equal(cardA.data()!.myScore, 10);
    assert.equal(cardB.data()!.outcome, 'loss');
    assert.equal(cardB.data()!.oppScore, 10); // artık sonuç kesinleşti, karşı skor görünür
  });

  test('kendi bölümünü tamamlayan oyuncu rakibi bitirmeden kendi skorunu görür, rakibinkini göremez', async () => {
    await seedQuestions();
    const a = await createTestUser();
    const b = await createTestUser();
    await makeFriends(a, b);
    const { duelId } = await a.call<any>('startDuel', { toUid: b.uid, category: 'general' });
    await a.call('startDuelLeg', { duelId });
    for (let i = 0; i < 10; i++) {
      await a.call('submitDuelAnswer', { duelId, questionIndex: i, answerIndex: 0 }); // hepsi doğru
    }
    // b henüz başlamadı: düello bütünüyle hâlâ açık.
    const duel = await adminDb.doc(`duelSessions/${duelId}`).get();
    assert.equal(duel.data()!.status, 'open');

    const cardA = await adminDb.doc(`users/${a.uid}/duels/${duelId}`).get();
    assert.equal(cardA.data()!.overallStatus, 'open');
    assert.equal(cardA.data()!.myLegStatus, 'done');
    assert.equal(cardA.data()!.myScore, 10); // kendi skorunu görebilir
    assert.equal(cardA.data()!.outcome, null); // sonuç henüz yok
    assert.equal(cardA.data()!.oppScore, undefined); // rakibin skoru asla sızmaz

    const cardB = await adminDb.doc(`users/${b.uid}/duels/${duelId}`).get();
    assert.equal(cardB.data()!.myScore, undefined); // b henüz bitirmedi
    assert.equal(cardB.data()!.oppScore, undefined); // a'nın skoru da b'ye sızmaz
  });

  test('cevap sırası atlanamaz; aynı cevabın tekrar gönderimi güvenli, farklı değer reddedilir', async () => {
    await seedQuestions();
    const a = await createTestUser();
    const b = await createTestUser();
    await makeFriends(a, b);
    const { duelId } = await a.call<any>('startDuel', { toUid: b.uid, category: 'general' });
    await a.call('startDuelLeg', { duelId });

    // Sıra atlama reddedilir (0 cevaplanmadan 1'e geçilemez).
    const skip = await a.call<any>('submitDuelAnswer', { duelId, questionIndex: 1, answerIndex: 0 });
    assert.equal(skip.accepted, false);
    assert.equal(skip.reason, 'skip_rejected');

    const first = await a.call<any>('submitDuelAnswer', { duelId, questionIndex: 0, answerIndex: 0 });
    assert.equal(first.accepted, true);

    // Ağ hatası sonrası aynı isteğin tekrarı: güvenli, skoru ikinci kez artırmaz.
    const retrySame = await a.call<any>('submitDuelAnswer', { duelId, questionIndex: 0, answerIndex: 0 });
    assert.equal(retrySame.accepted, true);
    assert.equal(retrySame.reason, 'duplicate_same');

    // Aynı indekse farklı bir değer: reddedilir, durum değişmez.
    const retryDiff = await a.call<any>('submitDuelAnswer', { duelId, questionIndex: 0, answerIndex: 2 });
    assert.equal(retryDiff.accepted, false);
    assert.equal(retryDiff.reason, 'duplicate_mismatch');

    const duel = await adminDb.doc(`duelSessions/${duelId}`).get();
    assert.equal(duel.data()!.legs[a.uid].score, 1); // yalnızca bir kez sayıldı
    assert.equal(duel.data()!.legs[a.uid].answeredCount, 1);
  });

  test('uygulama kapanıp açılırsa startDuelLeg idempotent devam eder (cevaplar kaybolmaz)', async () => {
    await seedQuestions();
    const a = await createTestUser();
    const b = await createTestUser();
    await makeFriends(a, b);
    const { duelId } = await a.call<any>('startDuel', { toUid: b.uid, category: 'general' });
    await a.call('startDuelLeg', { duelId });
    await a.call('submitDuelAnswer', { duelId, questionIndex: 0, answerIndex: 0 });
    await a.call('submitDuelAnswer', { duelId, questionIndex: 1, answerIndex: 0 });

    // "Uygulama yeniden açıldı": startDuelLeg tekrar çağrılır.
    const resumed = await a.call<any>('startDuelLeg', { duelId });
    assert.equal(resumed.started, true);
    assert.equal(resumed.resumed, true);
    assert.equal(resumed.answeredCount, 2);
    // Kalan süre, TOPLAM bütçe değil — geçen süre kadar azalmış olmalı (süre istemcide
    // "sıfırlanmamalı"). Gerçek zaman geçmeden de olsa üst sınır 150sn'yi aşmamalı.
    assert.ok(resumed.remainingMs <= 150_000);

    const cont = await a.call<any>('submitDuelAnswer', { duelId, questionIndex: 2, answerIndex: 0 });
    assert.equal(cont.accepted, true);
    assert.equal(cont.answeredCount, 3);
  });

  test('startDuelLeg devam ederken KALAN süreyi döner, toplam bütçeyi değil (süre istemcide sıfırlanmamalı)', async () => {
    await seedQuestions();
    const a = await createTestUser();
    const b = await createTestUser();
    await makeFriends(a, b);
    const { duelId } = await a.call<any>('startDuel', { toUid: b.uid, category: 'general' });
    await a.call('startDuelLeg', { duelId });

    // "60 saniye geçti" simülasyonu: a'nın başlangıç zamanını geçmişe al.
    await adminDb.doc(`duelSessions/${duelId}`).update({ [`legs.${a.uid}.startedAtMs`]: Date.now() - 60_000 });

    const resumed = await a.call<any>('startDuelLeg', { duelId });
    assert.equal(resumed.resumed, true);
    // 150sn bütçeden ~60sn düşmüş olmalı: toplam bütçe (150000) değil, kalan (~90000) dönmeli.
    assert.ok(resumed.remainingMs > 80_000 && resumed.remainingMs < 95_000, `remainingMs=${resumed.remainingMs}`);
  });

  test('startDuel kartlarında daveti gönderen taraf invitedByMe=true, alan taraf false görür', async () => {
    await seedQuestions();
    const a = await createTestUser();
    const b = await createTestUser();
    await makeFriends(a, b);
    const { duelId } = await a.call<any>('startDuel', { toUid: b.uid, category: 'general' });
    const cardA = await adminDb.doc(`users/${a.uid}/duels/${duelId}`).get();
    const cardB = await adminDb.doc(`users/${b.uid}/duels/${duelId}`).get();
    assert.equal(cardA.data()!.invitedByMe, true);
    assert.equal(cardB.data()!.invitedByMe, false);
  });
});

describe('Düello: 24 saat ve kişisel süre zaman aşımı (lazy reconcile)', () => {
  test('24 saat dolunca, devam eden bir bölüm olsa bile düello bütünüyle geçersiz sayılır ve istatistiklere girmez', async () => {
    await seedQuestions();
    const a = await createTestUser();
    const b = await createTestUser();
    await makeFriends(a, b);
    const { duelId } = await a.call<any>('startDuel', { toUid: b.uid, category: 'general' });
    await a.call('startDuelLeg', { duelId }); // a bölümünü başlattı ama bitirmedi

    // 24 saatlik süreyi geçmişe al (sunucu saatini değiştiremeyiz; belgeyi doğrudan güncelliyoruz).
    await adminDb.doc(`duelSessions/${duelId}`).update({ expiresAtMs: Date.now() - 1000 });

    const sync = await a.call<any>('syncMyDuels');
    assert.equal(sync.reconciled, 1);

    const duel = await adminDb.doc(`duelSessions/${duelId}`).get();
    assert.equal(duel.data()!.status, 'voided');
    assert.equal(duel.data()!.result, null);

    const cardA = await adminDb.doc(`users/${a.uid}/duels/${duelId}`).get();
    assert.equal(cardA.data()!.overallStatus, 'voided');
    assert.equal(cardA.data()!.outcome, null); // sonuç yok, istatistiklere girmez

    const lock = await adminDb.doc(`duelLocks/${pairKey(a.uid, b.uid)}`).get();
    assert.equal(lock.data()!.activeDuelId, null); // kilit doğrudan serbest bırakıldı

    // Kilit serbest kaldı: aynı çift tekrar düello başlatabilir.
    const again = await a.call<any>('startDuel', { toUid: b.uid, category: 'general' });
    assert.ok(again.duelId);
  });

  test('kişisel 150 saniye dolduğunda yalnızca o bölüm zaman aşımına uğrar (24h henüz dolmadıysa)', async () => {
    await seedQuestions();
    const a = await createTestUser();
    const b = await createTestUser();
    await makeFriends(a, b);
    const { duelId } = await a.call<any>('startDuel', { toUid: b.uid, category: 'general' });
    await a.call('startDuelLeg', { duelId });

    // a'nın başlangıç zamanını 150sn+ öncesine al; 24h sınırı hâlâ çok uzakta.
    await adminDb.doc(`duelSessions/${duelId}`).update({ [`legs.${a.uid}.startedAtMs`]: Date.now() - 151_000 });

    const r = await a.call<any>('submitDuelAnswer', { duelId, questionIndex: 0, answerIndex: 0 });
    assert.equal(r.accepted, false);
    assert.equal(r.reason, 'leg_done');

    const duel = await adminDb.doc(`duelSessions/${duelId}`).get();
    assert.equal(duel.data()!.legs[a.uid].status, 'done');
    assert.equal(duel.data()!.legs[a.uid].finishReason, 'timeout');
    assert.equal(duel.data()!.status, 'open'); // b henüz bitirmedi, bütün düello açık kalır
  });

  test('zaman aşımından sonra gelen gecikmiş istek durumu değiştirmez (stale request)', async () => {
    await seedQuestions();
    const a = await createTestUser();
    const b = await createTestUser();
    await makeFriends(a, b);
    const { duelId } = await a.call<any>('startDuel', { toUid: b.uid, category: 'general' });
    await a.call('startDuelLeg', { duelId });
    await a.call('submitDuelAnswer', { duelId, questionIndex: 0, answerIndex: 0 });

    await adminDb.doc(`duelSessions/${duelId}`).update({ [`legs.${a.uid}.startedAtMs`]: Date.now() - 151_000 });

    // Zaman aşımına uğratan ilk istek.
    await a.call('submitDuelAnswer', { duelId, questionIndex: 1, answerIndex: 0 });
    const afterTimeout = await adminDb.doc(`duelSessions/${duelId}`).get();
    assert.equal(afterTimeout.data()!.legs[a.uid].status, 'done');
    assert.equal(afterTimeout.data()!.legs[a.uid].answeredCount, 1); // yalnızca ilk cevap sayıldı

    // Gecikmiş/tekrarlanan bir istek daha sonra ulaşır: farklı bir indekse farklı bir cevap.
    const late = await a.call<any>('submitDuelAnswer', { duelId, questionIndex: 1, answerIndex: 2 });
    assert.equal(late.accepted, false);
    assert.equal(late.reason, 'leg_done');
    const unchanged = await adminDb.doc(`duelSessions/${duelId}`).get();
    assert.deepEqual(unchanged.data()!.legs[a.uid], afterTimeout.data()!.legs[a.uid]); // hiçbir şey değişmedi
  });
});

describe('Düello: genel istatistikler (users/{uid}.duelStats, tüm zamanlar)', () => {
  test('tamamlanan düello kazananın wins, kaybedenin losses sayacını tam bir kez artırır', async () => {
    await seedQuestions();
    const a = await createTestUser();
    const b = await createTestUser();
    await makeFriends(a, b);
    const before = await userDoc(a.uid);
    assert.equal(before.duelStats, undefined);

    const { duelId } = await a.call<any>('startDuel', { toUid: b.uid, category: 'general' });
    await a.call('startDuelLeg', { duelId });
    for (let i = 0; i < 10; i++) await a.call('submitDuelAnswer', { duelId, questionIndex: i, answerIndex: 0 });
    await b.call('startDuelLeg', { duelId });
    for (let i = 0; i < 10; i++) await b.call('submitDuelAnswer', { duelId, questionIndex: i, answerIndex: 1 });

    const ua = await userDoc(a.uid);
    const ub = await userDoc(b.uid);
    assert.equal(ua.duelStats.wins, 1);
    assert.equal(ua.duelStats.losses ?? 0, 0);
    assert.equal(ub.duelStats.losses, 1);
    assert.equal(ub.duelStats.wins ?? 0, 0);
  });

  test('berabere biten düello her iki tarafın draws sayacını artırır', async () => {
    await seedQuestions();
    const a = await createTestUser();
    const b = await createTestUser();
    await makeFriends(a, b);
    const { duelId } = await a.call<any>('startDuel', { toUid: b.uid, category: 'general' });
    // İkisi de aynı skoru alır; eşitlikte süre karşılaştırılır ama ikisi de gerçek zamanlı
    // çözdüğünden kesin eşitlik garanti edilemez — bu yüzden berabereyi doğrudan reconcile
    // zaman aşımıyla üretiyoruz: ikisi de hiç cevap vermeden (skor 0, süre eşit) zaman aşımına uğrasın.
    await a.call('startDuelLeg', { duelId });
    await b.call('startDuelLeg', { duelId });
    await adminDb.doc(`duelSessions/${duelId}`).update({
      [`legs.${a.uid}.startedAtMs`]: Date.now() - 151_000,
      [`legs.${b.uid}.startedAtMs`]: Date.now() - 151_000,
    });
    await a.call('syncMyDuels');

    const duel = await adminDb.doc(`duelSessions/${duelId}`).get();
    assert.equal(duel.data()!.status, 'completed');
    assert.equal(duel.data()!.result.winnerUid, null);

    const ua = await userDoc(a.uid);
    const ub = await userDoc(b.uid);
    assert.equal(ua.duelStats.draws, 1);
    assert.equal(ub.duelStats.draws, 1);
  });

  test('iptal edilen düello hiçbir duelStats sayacını değiştirmez', async () => {
    await seedQuestions();
    const a = await createTestUser();
    const b = await createTestUser();
    await makeFriends(a, b);
    const { duelId } = await a.call<any>('startDuel', { toUid: b.uid, category: 'general' });
    await a.call('cancelDuel', { duelId });
    const ua = await userDoc(a.uid);
    const ub = await userDoc(b.uid);
    assert.equal(ua.duelStats, undefined);
    assert.equal(ub.duelStats, undefined);
  });

  test('24 saat sonunda süresi dolan (voided) düello hiçbir duelStats sayacını değiştirmez', async () => {
    await seedQuestions();
    const a = await createTestUser();
    const b = await createTestUser();
    await makeFriends(a, b);
    const { duelId } = await a.call<any>('startDuel', { toUid: b.uid, category: 'general' });
    await a.call('startDuelLeg', { duelId });
    await adminDb.doc(`duelSessions/${duelId}`).update({ expiresAtMs: Date.now() - 1000 });
    await a.call('syncMyDuels');
    const duel = await adminDb.doc(`duelSessions/${duelId}`).get();
    assert.equal(duel.data()!.status, 'voided');
    const ua = await userDoc(a.uid);
    const ub = await userDoc(b.uid);
    assert.equal(ua.duelStats, undefined);
    assert.equal(ub.duelStats, undefined);
  });

  test('her iki oyuncunun son cevabı eşzamanlı gelse de istatistik iki kez artmaz', async () => {
    await seedQuestions();
    const a = await createTestUser();
    const b = await createTestUser();
    await makeFriends(a, b);
    const { duelId } = await a.call<any>('startDuel', { toUid: b.uid, category: 'general' });
    await a.call('startDuelLeg', { duelId });
    await b.call('startDuelLeg', { duelId });
    // İlk 9 soruyu sırayla cevapla (a kazanacak şekilde skor farkı oluştur).
    for (let i = 0; i < 9; i++) {
      await a.call('submitDuelAnswer', { duelId, questionIndex: i, answerIndex: 0 }); // doğru
      await b.call('submitDuelAnswer', { duelId, questionIndex: i, answerIndex: 1 }); // yanlış
    }
    // Finalizasyonu tetikleyen 10. cevapları GERÇEKTEN eşzamanlı gönder.
    await Promise.all([
      a.call('submitDuelAnswer', { duelId, questionIndex: 9, answerIndex: 0 }),
      b.call('submitDuelAnswer', { duelId, questionIndex: 9, answerIndex: 1 }),
    ]);

    const duel = await adminDb.doc(`duelSessions/${duelId}`).get();
    assert.equal(duel.data()!.status, 'completed');

    const ua = await userDoc(a.uid);
    const ub = await userDoc(b.uid);
    assert.equal(ua.duelStats.wins, 1); // tam bir kez, 2 değil
    assert.equal(ub.duelStats.losses, 1);
  });
});
