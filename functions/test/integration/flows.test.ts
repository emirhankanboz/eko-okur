import { before, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { FieldValue } from 'firebase-admin/firestore';
import { WASTE_ITEMS } from '../../src/config';
import { addApprovedBook, adminDb, createTestUser, expectCallError, makeAdmin, makeMarketEligible, rid, userDoc } from './helpers';

const review = 'Bu kitap çevre bilinci ve okuma alışkanlığı hakkında çok şey öğretti, herkese tavsiye ederim.';

describe('Kayıt ve kullanıcı adı', () => {
  test('aynı kullanıcı adı ikinci kez alınamaz', async () => {
    const a = await createTestUser();
    const b = await createTestUser({ register: false });
    await expectCallError(
      b.call('completeRegistration', { username: a.username, displayName: 'Bb', kvkkNoticeAcknowledged: true }),
      'already-exists',
    );
  });
  test('KVKK aydınlatması onaylanmadan kayıt tamamlanmaz', async () => {
    const b = await createTestUser({ register: false });
    await expectCallError(
      b.call('completeRegistration', { username: b.username, displayName: 'Bb', kvkkNoticeAcknowledged: false }),
      'failed-precondition',
    );
  });
});

// 2026-11-28 (kitap onay sistemi): kitap XP'si artık yönetici onayında verilir. Bu bölümdeki kurallar (tablo, günlük
// sınır, yinelenen kitap, çift istek, rozet) DEĞİŞMEDİ; testler gönderim + onay (`addApprovedBook`) ile aynı sonucu sınar.
describe('Kitap XP', () => {
  test('tablo, günlük sınır, tekrar kitap ve çift istek', async () => {
    const u = await createTestUser();
    const r1 = await addApprovedBook(u, { requestId: rid(), title: 'Kitap A', author: 'Yazar', pages: 250, review });
    assert.equal(r1.xpAwarded, 60);
    const req = rid();
    const r2 = await addApprovedBook(u, { requestId: req, title: 'Kitap B', author: 'Yazar', pages: 300, review });
    assert.equal(r2.xpAwarded, 40); // 100 sınırı
    assert.equal(r2.capReached, true);
    // Aynı istek tekrar gönderilirse aynı sonuç döner, XP artmaz
    const r2b = await addApprovedBook(u, { requestId: req, title: 'Kitap B', author: 'Yazar', pages: 300, review });
    assert.equal(r2b.alreadyDecided, true); // aynı gönderim ikinci kez onaylanmaz
    assert.equal(r2b.bookId, r2.bookId);
    const r3 = await addApprovedBook(u, { requestId: rid(), title: 'Kitap C', author: 'Yazar', pages: 120, review });
    assert.equal(r3.xpAwarded, 0); // sınır doldu ama kitap eklendi
    assert.ok(r3.bookId);
    // 2026-11-28 D10 (BİLİNÇLİ DEĞİŞİKLİK): aynı kitap onaylı ve aktifken yeni kopya oluşturulamaz (önceden
    // "yinelenen, 0 XP" olarak ekleniyordu). XP/görev/rozet sonuçları aynı kalır.
    await expectCallError(u.call('addBook', { requestId: rid(), title: 'kitap a', author: 'YAZAR', pages: 250, review }), 'already-exists');
    const d = await userDoc(u.uid);
    // 100 kitap XP + 5 açılış görevi yok (checkIn çağrılmadı) + haftalık 2 kitap görevi 30
    assert.equal(d.totalXp, 130);
    assert.equal(d.counters.eligibleBooks, 3);
  });
  test('rozet kazanılınca kazanılma tarihi kaydedilir (paylaşım kartı için)', async () => {
    const u = await createTestUser();
    for (let i = 0; i < 10; i++) {
      await addApprovedBook(u, { requestId: rid(), title: `Rozet Kitabı ${i}`, author: 'Yazar', pages: 40, review });
    }
    const d = await userDoc(u.uid);
    assert.ok(d.badges.includes('bookworm'));
    assert.ok(d.badgeEarnedAt?.bookworm, 'badgeEarnedAt.bookworm yazılmalı');
  });
  test('kısa değerlendirme reddedilir', async () => {
    const u = await createTestUser();
    await expectCallError(u.call('addBook', { requestId: rid(), title: 'X', author: 'Y', pages: 50, review: 'kısa' }), 'invalid-argument');
  });
});

describe('Kitap düzenleme ve silme', () => {
  const add = (u: Awaited<ReturnType<typeof createTestUser>>, title: string, author: string, pages: number) =>
    addApprovedBook(u, { requestId: rid(), title, author, pages, review });

  test('düzenleme XP, sayaç ve görevleri değiştirmez; sayfa artırmak ek XP vermez', async () => {
    const u = await createTestUser();
    const a = await add(u, 'Kürk Mantolu Madonna', 'Sabahattin Ali', 40);
    assert.equal(a.xpAwarded, 20);
    const before = await userDoc(u.uid);
    const r = await u.call<any>('updateBook', {
      bookId: a.bookId, title: 'Kürk Mantolu Madonna (Yeni Baskı)', author: 'Sabahattin Ali', pages: 900, review: review + ' Güncel.',
    });
    assert.equal(r.xpAwarded, 0);
    const after = await userDoc(u.uid);
    assert.equal(after.totalXp, before.totalXp);
    assert.equal(after.spendableXp, before.spendableXp);
    assert.deepEqual(after.counters, before.counters);
    assert.deepEqual(after.badges, before.badges);
    const book = (await adminDb.doc(`users/${u.uid}/books/${a.bookId}`).get()).data()!;
    assert.equal(book.pages, 900);
    assert.equal(book.xpAwarded, 20); // ilk eklemedeki değer korunur
    assert.equal(book.eligible, true);
    const ledger = await adminDb.collection(`users/${u.uid}/ledger`).get();
    assert.equal(ledger.size, 1); // yalnızca ilk ekleme
    // Kısa değerlendirme düzenlemede de reddedilir
    await expectCallError(
      u.call('updateBook', { bookId: a.bookId, title: 'X', author: 'Y', pages: 50, review: 'kısa' }),
      'invalid-argument',
    );
    // Düzenlenmiş adla yeniden eklemek XP vermez
    // 2026-11-28 D10: düzenlenmiş kitap aktif listede olduğundan aynı adla yeni kopya oluşturulamaz (önceden 0 XP'li kopya).
    await expectCallError(
      u.call('addBook', { requestId: rid(), title: 'KÜRK MANTOLU MADONNA (yeni baskı)', author: 'SABAHATTİN ALİ', pages: 900, review }),
      'already-exists',
    );
    // Silinince aynı ad yeniden eklenebilir ama XP vermez (bookKeys korunur).
    await adminDb.doc(`users/${u.uid}`).update({ spendableXp: 1000 });
    await u.call('deleteBook', { bookId: a.bookId });
    const again = await add(u, 'KÜRK MANTOLU MADONNA (yeni baskı)', 'SABAHATTİN ALİ', 900);
    assert.equal(again.duplicate, true);
    assert.equal(again.xpAwarded, 0);
  });

  // 2026-11-28 BİLİNÇLİ DEĞİŞİKLİK (kullanıcı kararı): kullanıcı silmesi artık kitaptan kazanılan XP'yi geri alır.
  // Önceki beklenti "XP korunur" idi. Rozetler, tamamlanmış görevler, tarihsel sayaçlar ve günlük sınır kaydı KORUNUR.
  test('silme kazanılan XP\'yi geri alır; rozet/görev/sayaç korunur, listeden kaldırır; yeniden ekleme XP vermez', async () => {
    const u = await createTestUser();
    const a = await add(u, 'Kitap Bir', 'Yazar', 250);
    const b = await add(u, 'Kitap İki', 'Yazar', 150);
    assert.equal(a.xpAwarded, 60);
    assert.equal(b.xpAwarded, 40);
    const before = await userDoc(u.uid);
    assert.equal(before.counters.books, 2);
    assert.deepEqual(before.bookStats, { active: 2, activeEligible: 2 });
    const weekBefore = (await adminDb.collection(`users/${u.uid}/periods`).get()).docs.map((d) => d.data());

    const del = await u.call<any>('deleteBook', { bookId: a.bookId });
    assert.equal(del.deleted, true);
    // İkinci silme idempotent: sayaç tekrar azalmaz
    const del2 = await u.call<any>('deleteBook', { bookId: a.bookId });
    assert.equal(del2.alreadyDeleted, true);

    assert.equal(del.xpRevoke.revokedTotal, 60);
    const after = await userDoc(u.uid);
    assert.equal(after.totalXp, before.totalXp - 60);
    assert.equal(after.spendableXp, before.spendableXp - 60);
    assert.equal(after.counters.books, 2); // tarihsel sayaç azalmaz
    assert.deepEqual(after.bookStats, { active: 1, activeEligible: 1 }); // güncel kitaplık
    assert.equal(after.counters.eligibleBooks, before.counters.eligibleBooks); // rozet ilerlemesi korunur
    assert.deepEqual(after.badges, before.badges);
    const weekAfter = (await adminDb.collection(`users/${u.uid}/periods`).get()).docs.map((d) => d.data());
    // Görevler, uygun kitap sayısı, gönderim sayısı ve GÜNLÜK sınır kaydı (gün belgesinin xp haritası) aynı; yalnızca
    // haftalık XP (sıralama) geri alınan miktar kadar düşer.
    assert.deepEqual(
      weekAfter.map((p) => [p.quests, p.eligibleBooks ?? null, p.bookCount ?? null, typeof p.xp === 'object' ? p.xp : null]),
      weekBefore.map((p) => [p.quests, p.eligibleBooks ?? null, p.bookCount ?? null, typeof p.xp === 'object' ? p.xp : null]),
    );
    const wk = (arr: any[]) => arr.filter((p) => typeof p.xp === 'number').reduce((t, p) => t + p.xp, 0);
    assert.equal(wk(weekAfter), wk(weekBefore) - 60);
    const book = (await adminDb.doc(`users/${u.uid}/books/${a.bookId}`).get()).data()!;
    assert.equal(book.deleted, true);
    assert.equal(book.xpAwarded, 60);
    const keys = await adminDb.collection(`users/${u.uid}/bookKeys`).get();
    // Kalıcı XP geçmişi silinmez. 2026-11-28: her kitap için v1 + güçlendirilmiş v2 anahtarı yazılır (2 kitap → 4 kayıt).
    assert.equal(keys.size, 4);

    // Silinen kitap düzenlenemez
    await expectCallError(
      u.call('updateBook', { bookId: a.bookId, title: 'Kitap Bir', author: 'Yazar', pages: 250, review }),
      'not-found',
    );
    // Aynı kitap farklı yazımla yeniden eklenirse XP yok, görev/rozete sayılmaz
    const re = await add(u, 'KİTAP BİR', 'yazar', 250);
    assert.equal(re.duplicate, true);
    assert.equal(re.xpAwarded, 0);
    assert.equal(re.eligible, false);
    const final = await userDoc(u.uid);
    assert.equal(final.totalXp, before.totalXp - 60);
    assert.equal(final.counters.eligibleBooks, before.counters.eligibleBooks);
  });

  test('silme ve iptal günlük kitap gönderim sınırını sıfırlamaz', async () => {
    const u = await createTestUser();
    for (let i = 0; i < 10; i++) {
      if (i < 3) {
        const r = await add(u, `Limit Kitap ${i}`, 'Yazar', 10);
        await u.call('deleteBook', { bookId: r.bookId });
      } else if (i < 6) {
        const r = await u.call<any>('addBook', { requestId: rid(), title: `Limit Kitap ${i}`, author: 'Yazar', pages: 10, review });
        await u.call('cancelBookSubmission', { bookId: r.bookId });
      } else {
        await u.call('addBook', { requestId: rid(), title: `Limit Kitap ${i}`, author: 'Yazar', pages: 10, review });
      }
    }
    await expectCallError(
      u.call('addBook', { requestId: rid(), title: 'Limit Kitap 11', author: 'Yazar', pages: 10, review }),
      'resource-exhausted',
    );
  });

  test('başka kullanıcının kitabı düzenlenemez ve silinemez', async () => {
    const owner = await createTestUser();
    const other = await createTestUser();
    const a = await add(owner, 'Sahibinin Kitabı', 'Yazar', 120);
    await expectCallError(
      other.call('updateBook', { bookId: a.bookId, title: 'Ele geçirildi', author: 'X', pages: 999, review }),
      'not-found',
    );
    await expectCallError(other.call('deleteBook', { bookId: a.bookId }), 'not-found');
    await expectCallError(other.call('deleteBook', { bookId: '../x' }), 'invalid-argument');
    const book = (await adminDb.doc(`users/${owner.uid}/books/${a.bookId}`).get()).data()!;
    assert.equal(book.title, 'Sahibinin Kitabı');
    assert.notEqual(book.deleted, true);
  });
});

describe('Kitap istatistikleri (aktif / tarihsel ayrımı)', () => {
  const add = (u: Awaited<ReturnType<typeof createTestUser>>, title: string, pages: number) =>
    addApprovedBook(u, { requestId: rid(), title, author: 'İstatistik Yazar', pages, review });
  const edit = (u: Awaited<ReturnType<typeof createTestUser>>, id: string, title: string, pages: number) =>
    u.call<any>('updateBook', { bookId: id, title, author: 'İstatistik Yazar', pages, review });

  // 2026-11-28 BİLİNÇLİ DEĞİŞİKLİK: kullanıcı silmesi kazanılan XP'yi geri alır (önceden "XP korunur").
  test('silme toplam ve uygun kitabı birlikte azaltır; XP geri alınır, rozet ilerlemesi ve görevler korunur', async () => {
    const u = await createTestUser();
    const a = await add(u, 'Uzun Kitap', 150);
    const b = await add(u, 'Kısa Kitap', 20);
    let doc = await userDoc(u.uid);
    assert.deepEqual(doc.bookStats, { active: 2, activeEligible: 1 });
    const xp = doc.totalXp;
    const periodsBefore = (await adminDb.collection(`users/${u.uid}/periods`).get()).docs.map((d) => d.data().quests);
    await u.call('deleteBook', { bookId: a.bookId });
    doc = await userDoc(u.uid);
    assert.deepEqual(doc.bookStats, { active: 1, activeEligible: 0 });
    assert.equal(doc.totalXp, xp - 40); // 150 sayfa = 40 XP geri alındı
    assert.equal(doc.counters.eligibleBooks, 1); // tarihsel rozet ilerlemesi korunur
    assert.equal(doc.counters.books, 2);
    await u.call('deleteBook', { bookId: b.bookId });
    doc = await userDoc(u.uid);
    assert.deepEqual(doc.bookStats, { active: 0, activeEligible: 0 });
    const periodsAfter = (await adminDb.collection(`users/${u.uid}/periods`).get()).docs.map((d) => d.data().quests);
    assert.deepEqual(periodsAfter, periodsBefore); // tamamlanmış görev geçmişi değişmez
    // Silinen kitap yeniden eklenirse XP yok ama güncel kitaplığa yeniden sayılır
    const re = await add(u, 'UZUN KİTAP', 150);
    assert.equal(re.xpAwarded, 0);
    doc = await userDoc(u.uid);
    assert.deepEqual(doc.bookStats, { active: 1, activeEligible: 1 });
    assert.equal(doc.totalXp, xp - 40); // silip yeniden ekleyerek XP kazanılamaz
    assert.equal(doc.counters.eligibleBooks, 1);
  });

  test('düzenlemede sayfa 30 eşiğini geçince uygun kitap yeniden hesaplanır, XP değişmez', async () => {
    const u = await createTestUser();
    const a = await add(u, 'Eşik Kitabı', 20);
    assert.equal(a.xpAwarded, 0);
    let doc = await userDoc(u.uid);
    assert.deepEqual(doc.bookStats, { active: 1, activeEligible: 0 });
    const xp = doc.totalXp;
    await edit(u, a.bookId, 'Eşik Kitabı', 300);
    doc = await userDoc(u.uid);
    assert.deepEqual(doc.bookStats, { active: 1, activeEligible: 1 });
    assert.equal(doc.totalXp, xp); // sayfa artırmak XP vermez
    assert.equal(doc.counters.eligibleBooks, 0); // görev/rozet ilerlemesi de artmaz
    await edit(u, a.bookId, 'Eşik Kitabı', 10);
    doc = await userDoc(u.uid);
    assert.deepEqual(doc.bookStats, { active: 1, activeEligible: 0 });
    assert.equal(doc.totalXp, xp);
  });

  test('eski hesaplarda istatistik kitaplardan bir kez yeniden hesaplanır', async () => {
    const u = await createTestUser();
    const a = await add(u, 'Göç Kitabı 1', 120);
    await add(u, 'Göç Kitabı 2', 10);
    await u.call('deleteBook', { bookId: a.bookId });
    // Eski veri modelini taklit et: bookStats yok, counters.books eski sürümde azaltılmış
    await adminDb.doc(`users/${u.uid}`).update({ bookStats: FieldValue.delete(), 'counters.books': 1 });
    await add(u, 'Göç Kitabı 3', 60);
    const doc = await userDoc(u.uid);
    assert.deepEqual(doc.bookStats, { active: 2, activeEligible: 1 });
    assert.equal(doc.counters.books, 3);
  });
});

describe('Günlük giriş ve görevler', () => {
  test('ilk açılış +5, ikinci açılış 0', async () => {
    const u = await createTestUser();
    const a = await u.call<any>('dailyCheckIn');
    assert.equal(a.firstOpenToday, true);
    assert.equal(a.totalXp, 5);
    assert.equal(a.streak, 1);
    const b = await u.call<any>('dailyCheckIn');
    assert.equal(b.firstOpenToday, false);
    assert.equal(b.totalXp, 5);
  });
});

describe('Çevre faaliyetleri', () => {
  test('tür başına günde bir kez, ulaşımda karbon tahmini', async () => {
    const u = await createTestUser();
    const r = await u.call<any>('logEcoActivity', { requestId: rid(), type: 'transit', transitMode: 'metro', distanceKm: 10 });
    assert.equal(r.xpAwarded, 10);
    assert.ok(r.co2eKgEstimate > 0);
    assert.ok(r.questRewards.some((q: any) => q.id === 'eco' && q.scope === 'daily'));
    await expectCallError(u.call('logEcoActivity', { requestId: rid(), type: 'transit', transitMode: 'bus', distanceKm: 5 }), 'already-exists');
    await expectCallError(u.call('logEcoActivity', { requestId: rid(), type: 'walk', distanceKm: 31 }), 'invalid-argument');
  });
});

describe('Bilgi yarışması', () => {
  before(async () => {
    const batch = adminDb.batch();
    for (let i = 0; i < 12; i++) {
      batch.set(adminDb.doc(`quizQuestions/itest_${i}`), {
        category: 'general',
        text: `Soru ${i}`,
        options: ['A', 'B', 'C', 'D'],
        correctIndex: i % 4,
        published: true,
      });
    }
    await batch.commit();
  });
  test('cevaplar istemciye gitmez, sunucuda puanlanır, tekrar gönderim ek XP vermez', async () => {
    const u = await createTestUser();
    const s = await u.call<any>('startQuiz', { category: 'general' });
    assert.equal(s.questions.length, 10);
    for (const q of s.questions) assert.equal(q.correctIndex, undefined);
    const correct = await Promise.all(
      s.questions.map(async (q: any) => (await adminDb.doc(`quizQuestions/${q.id}`).get()).data()!.correctIndex),
    );
    const answers = correct.map((c: number, i: number) => (i < 7 ? c : (c + 1) % 4));
    const r = await u.call<any>('submitQuiz', { sessionId: s.sessionId, answers });
    assert.equal(r.correctCount, 7);
    assert.equal(r.xpAwarded, 35);
    const again = await u.call<any>('submitQuiz', { sessionId: s.sessionId, answers: correct });
    assert.equal(again.correctCount, 7);
    const d = await userDoc(u.uid);
    assert.equal(d.totalXp, 35 + 10); // + günlük yarışma görevi
  });
  test('başkasının oturumu gönderilemez', async () => {
    const a = await createTestUser();
    const b = await createTestUser();
    const s = await a.call<any>('startQuiz', { category: 'general' });
    await expectCallError(b.call('submitQuiz', { sessionId: s.sessionId, answers: Array(10).fill(0) }), 'not-found');
  });
});

describe('Atık Avcısı', () => {
  test('erken gönderim reddedilir; geçerli oyun sunucuda puanlanır', async () => {
    const u = await createTestUser();
    const s = await u.call<any>('startGame');
    const early = await u.call<any>('submitGame', { sessionId: s.sessionId, drops: [] });
    assert.equal(early.rejected, true);

    const s2 = await u.call<any>('startGame');
    await adminDb.doc(`gameSessions/${s2.sessionId}`).update({ startedAtMs: Date.now() - 61_000 });
    const drops = (s2.sequence as number[]).slice(0, 30).map((typeIdx, i) => ({ i, bin: WASTE_ITEMS[typeIdx].bin, t: i * 900 + 300 }));
    const r = await u.call<any>('submitGame', { sessionId: s2.sessionId, drops, score: 999999 });
    assert.equal(r.points, 150);
    assert.equal(r.xpAwarded, 30);
  });
});

describe('Avatar seçimi (DECISIONS.md D-31)', () => {
  test('kayıtta geçerli avatarId users ve publicProfiles belgelerine yazılır', async () => {
    const u = await createTestUser({ register: false });
    await u.call('completeRegistration', {
      username: u.username,
      displayName: 'Avatarlı Kullanıcı',
      kvkkNoticeAcknowledged: true,
      avatarId: 'avatar_07',
    });
    const doc = await userDoc(u.uid);
    assert.equal(doc.avatarId, 'avatar_07');
    const pub = (await adminDb.doc(`publicProfiles/${u.uid}`).get()).data()!;
    assert.equal(pub.avatarId, 'avatar_07');
  });

  test('avatar seçilmeden kayıt olunabilir (avatarId null, çökme yok)', async () => {
    const u = await createTestUser({ register: false });
    await u.call('completeRegistration', {
      username: u.username,
      displayName: 'Avatarsız Kullanıcı',
      kvkkNoticeAcknowledged: true,
    });
    const doc = await userDoc(u.uid);
    assert.equal(doc.avatarId, null);
  });

  test('kayıtta geçersiz avatarId reddedilir', async () => {
    const u = await createTestUser({ register: false });
    await expectCallError(
      u.call('completeRegistration', {
        username: u.username,
        displayName: 'Test',
        kvkkNoticeAcknowledged: true,
        avatarId: 'avatar_99',
      }),
      'invalid-argument',
    );
  });

  test('yeni avatarlar (avatar_21–avatar_25) kayıtta ve profil düzenlemede kabul edilir; avatar_26 reddedilir', async () => {
    const u = await createTestUser({ register: false });
    await u.call('completeRegistration', {
      username: u.username,
      displayName: 'Yeni Avatarlı',
      kvkkNoticeAcknowledged: true,
      avatarId: 'avatar_21',
    });
    assert.equal((await userDoc(u.uid)).avatarId, 'avatar_21');
    assert.equal((await adminDb.doc(`publicProfiles/${u.uid}`).get()).data()!.avatarId, 'avatar_21');
    for (const id of ['avatar_22', 'avatar_23', 'avatar_24', 'avatar_25']) {
      await u.call('updateProfile', { avatarId: id });
      // Kaydedilen kimlik hem özel hem herkese açık profilde aynen geri okunur.
      assert.equal((await userDoc(u.uid)).avatarId, id);
      assert.equal((await adminDb.doc(`publicProfiles/${u.uid}`).get()).data()!.avatarId, id);
    }
    await expectCallError(u.call('updateProfile', { avatarId: 'avatar_26' }), 'invalid-argument');
    assert.equal((await userDoc(u.uid)).avatarId, 'avatar_25'); // reddedilen istek veriyi değiştirmez
  });

  test('profil düzenlemede avatar değişir; yalnızca avatarId alanı güncellenir (XP/rozet/sayaç korunur)', async () => {
    const u = await createTestUser();
    const before = await userDoc(u.uid);
    await u.call('updateProfile', { avatarId: 'avatar_12' });
    let doc = await userDoc(u.uid);
    assert.equal(doc.avatarId, 'avatar_12');
    assert.equal(doc.totalXp, before.totalXp);
    assert.deepEqual(doc.counters, before.counters);
    assert.deepEqual(doc.badges, before.badges);
    assert.equal(doc.displayName, before.displayName); // diğer alanlar dokunulmadı
    assert.equal((await adminDb.doc(`publicProfiles/${u.uid}`).get()).data()!.avatarId, 'avatar_12');

    // Boş gönderilirse avatar kaldırılır (varsayılan baş harf simgesine döner).
    await u.call('updateProfile', { avatarId: '' });
    doc = await userDoc(u.uid);
    assert.equal(doc.avatarId, null);
  });

  test('geçersiz avatarId ile güncelleme reddedilir, mevcut avatar değişmez', async () => {
    const u = await createTestUser();
    await u.call('updateProfile', { avatarId: 'avatar_05' });
    await expectCallError(u.call('updateProfile', { avatarId: 'not-a-real-avatar' }), 'invalid-argument');
    assert.equal((await userDoc(u.uid)).avatarId, 'avatar_05');
  });

  test('avatarId gönderilmezse (updateProfile başka alan günceller) avatar değişmeden kalır', async () => {
    const u = await createTestUser();
    await u.call('updateProfile', { avatarId: 'avatar_08' });
    await u.call('updateProfile', { displayName: 'Yeni İsim' });
    assert.equal((await userDoc(u.uid)).avatarId, 'avatar_08');
  });
});

describe('Arkadaşlık', () => {
  test('kendine istek ve yinelenen istek engellenir, karşılıklı istek otomatik kabul edilir', async () => {
    const a = await createTestUser();
    const b = await createTestUser();
    await expectCallError(a.call('sendFriendRequest', { username: a.username }), 'invalid-argument');
    assert.equal((await a.call<any>('sendFriendRequest', { username: b.username })).status, 'pending');
    await expectCallError(a.call('sendFriendRequest', { username: b.username }), 'already-exists');
    assert.equal((await b.call<any>('sendFriendRequest', { username: a.username })).status, 'accepted');
    assert.ok((await adminDb.doc(`users/${a.uid}/friends/${b.uid}`).get()).exists);
    await expectCallError(a.call('sendFriendRequest', { username: b.username }), 'already-exists');
  });

  test('arkadaşlık istekleri ve arkadaş kaydı avatarId\'yi de taşır (liste ekranında avatar göstermek için)', async () => {
    const a = await createTestUser();
    const b = await createTestUser();
    await a.call('updateProfile', { avatarId: 'avatar_09' });
    await b.call('updateProfile', { avatarId: 'avatar_14' });

    // a → b bekleyen istek: b tarafında "gelen istek" a'nın avatarını taşımalı.
    await a.call('sendFriendRequest', { username: b.username });
    const incoming = await adminDb.collection('friendRequests').where('to', '==', b.uid).where('status', '==', 'pending').get();
    assert.equal(incoming.docs[0].data().fromAvatarId, 'avatar_09');

    // Karşılıklı istek → otomatik kabul; iki tarafın friends kaydı da doğru avatarı taşımalı.
    await b.call('sendFriendRequest', { username: a.username });
    const aSeesB = (await adminDb.doc(`users/${a.uid}/friends/${b.uid}`).get()).data()!;
    const bSeesA = (await adminDb.doc(`users/${b.uid}/friends/${a.uid}`).get()).data()!;
    assert.equal(aSeesB.avatarId, 'avatar_14');
    assert.equal(bSeesA.avatarId, 'avatar_09');
  });

  test('normal bekle/kabul akışında da friends kaydına avatarId yazılır', async () => {
    const a = await createTestUser();
    const b = await createTestUser();
    await a.call('updateProfile', { avatarId: 'avatar_02' });
    const req = await b.call<any>('sendFriendRequest', { username: a.username });
    assert.equal(req.status, 'pending');
    const pending = await adminDb.collection('friendRequests').where('from', '==', b.uid).where('to', '==', a.uid).get();
    await a.call('respondFriendRequest', { requestId: pending.docs[0].id, accept: true });
    assert.equal((await adminDb.doc(`users/${b.uid}/friends/${a.uid}`).get()).data()!.avatarId, 'avatar_02');
  });
});

describe('Market', () => {
  before(async () => {
    await adminDb.doc('rewards/itest_bag').set({ name: 'Test Çanta', priceXp: 5000, active: true, stock: 5 });
  });
  test('XP düşer, toplam XP değişmez, ret iadesi bir kez yapılır', async () => {
    const u = await createTestUser();
    await makeMarketEligible(u, 6000);
    const before = await userDoc(u.uid);
    const r = await u.call<any>('redeemReward', { requestId: rid(), rewardId: 'itest_bag' });
    assert.equal(r.spendableXp, 1000);
    const after = await userDoc(u.uid);
    assert.equal(after.totalXp, before.totalXp);
    assert.equal((await adminDb.doc('rewards/itest_bag').get()).data()!.stock, 4);
    await expectCallError(u.call('redeemReward', { requestId: rid(), rewardId: 'itest_bag' }), 'already-exists'); // aynı ödülde bekleyen talep var

    const admin = await createTestUser();
    await makeAdmin(admin);
    await admin.call('adminUpdateClaim', { claimId: r.claimId, status: 'rejected', adminNote: 'Test' });
    assert.equal((await userDoc(u.uid)).spendableXp, 6000);
    assert.equal((await adminDb.doc('rewards/itest_bag').get()).data()!.stock, 5);
    await expectCallError(admin.call('adminUpdateClaim', { claimId: r.claimId, status: 'rejected' }), 'failed-precondition');
    assert.equal((await userDoc(u.uid)).spendableXp, 6000);
  });
  test('12.000 XP ile 10.000 XP fidan: bakiye 2.000, toplam XP ve haftalık sıralama değişmez', async () => {
    await adminDb.doc('rewards/itest_tree').set({ name: 'Test Fidan', priceXp: 10000, active: true, stock: null });
    await adminDb.doc('rewards/itest_tree2').set({ name: 'Test Fidan 2', priceXp: 10000, active: true, stock: null });
    const u = await createTestUser();
    await makeMarketEligible(u, 12000);
    const before = await userDoc(u.uid);
    const pubBefore = (await adminDb.doc(`publicProfiles/${u.uid}`).get()).data()!;
    const req = rid();
    const r = await u.call<any>('redeemReward', { requestId: req, rewardId: 'itest_tree' });
    assert.equal(r.spendableXp, 2000);
    // Aynı istek (çift tıklama / yeniden gönderim) ikinci kez XP düşmez
    const again = await u.call<any>('redeemReward', { requestId: req, rewardId: 'itest_tree' });
    assert.equal(again.claimId, r.claimId);
    const after = await userDoc(u.uid);
    assert.equal(after.spendableXp, 2000);
    assert.equal(after.totalXp, before.totalXp);
    const pubAfter = (await adminDb.doc(`publicProfiles/${u.uid}`).get()).data()!;
    assert.equal(pubAfter.totalXp, pubBefore.totalXp);
    assert.equal(pubAfter.weeklyXp ?? 0, pubBefore.weeklyXp ?? 0);
    const claims = await adminDb.collection('rewardClaims').where('uid', '==', u.uid).get();
    assert.equal(claims.size, 1);
    assert.equal(claims.docs[0].data().status, 'pending');
    // Yetersiz bakiye: başka ödül reddedilir, XP değişmez
    await expectCallError(u.call('redeemReward', { requestId: rid(), rewardId: 'itest_tree2' }), 'failed-precondition');
    assert.equal((await userDoc(u.uid)).spendableXp, 2000);
  });

  test('aynı anda gönderilen iki farklı istek iki kez XP düşmez', async () => {
    await adminDb.doc('rewards/itest_race').set({ name: 'Test Yarış', priceXp: 300, active: true, stock: null });
    const u = await createTestUser();
    await makeMarketEligible(u, 1000);
    const results = await Promise.allSettled([
      u.call<any>('redeemReward', { requestId: rid(), rewardId: 'itest_race' }),
      u.call<any>('redeemReward', { requestId: rid(), rewardId: 'itest_race' }),
    ]);
    assert.equal(results.filter((x) => x.status === 'fulfilled').length, 1);
    assert.equal((await userDoc(u.uid)).spendableXp, 700);
  });

  test('her talep için tek yönetici bildirimi; yönetici bazında okundu; yalnızca yönetici', async () => {
    await adminDb.doc('rewards/itest_pet').set({ name: 'Test Mama', priceXp: 100, active: true, stock: 10 });
    const u = await createTestUser();
    await makeMarketEligible(u, 500);
    const req = rid();
    const r = await u.call<any>('redeemReward', { requestId: req, rewardId: 'itest_pet' });
    await u.call<any>('redeemReward', { requestId: req, rewardId: 'itest_pet' });
    const n = await adminDb.doc(`adminNotifications/${r.claimId}`).get();
    assert.ok(n.exists);
    assert.equal(n.data()!.claimStatus, 'pending');
    assert.equal(n.data()!.type, 'claim_created');
    const all = await adminDb.collection('adminNotifications').where('claimId', '==', r.claimId).get();
    assert.equal(all.size, 1);

    // Normal kullanıcı bildirim fonksiyonlarını çağıramaz
    await expectCallError(u.call('adminMarkNotifications', { ids: [r.claimId], read: true }), 'permission-denied');
    await expectCallError(u.call('adminSyncNotifications'), 'permission-denied');

    const a1 = await createTestUser();
    const a2 = await createTestUser();
    await makeAdmin(a1);
    await makeAdmin(a2);
    await a1.call('adminMarkNotifications', { ids: [r.claimId], read: true });
    let readBy = (await adminDb.doc(`adminNotifications/${r.claimId}`).get()).data()!.readBy;
    assert.ok(readBy[a1.uid]);
    assert.equal(readBy[a2.uid], undefined); // diğer yönetici için hâlâ okunmamış
    await a1.call('adminMarkNotifications', { ids: [r.claimId], read: false });
    readBy = (await adminDb.doc(`adminNotifications/${r.claimId}`).get()).data()!.readBy;
    assert.equal(readBy[a1.uid], undefined);
    await a2.call('adminMarkNotifications', { all: true, read: true });
    readBy = (await adminDb.doc(`adminNotifications/${r.claimId}`).get()).data()!.readBy;
    assert.ok(readBy[a2.uid]);

    // Talep sonuçlanınca bildirim durumu da güncellenir; ret iadesi bir kez
    await a2.call('adminUpdateClaim', { claimId: r.claimId, status: 'rejected' });
    assert.equal((await adminDb.doc(`adminNotifications/${r.claimId}`).get()).data()!.claimStatus, 'rejected');
    assert.equal((await userDoc(u.uid)).spendableXp, 500);
    await expectCallError(a1.call('adminUpdateClaim', { claimId: r.claimId, status: 'rejected' }), 'failed-precondition');
    assert.equal((await userDoc(u.uid)).spendableXp, 500);
  });

  test('bildirimi eksik bekleyen talepler senkronizasyonla tek kez onarılır', async () => {
    await adminDb.doc('rewards/itest_sync').set({ name: 'Test Senk', priceXp: 100, active: true, stock: null });
    const u = await createTestUser();
    await makeMarketEligible(u, 500);
    const r = await u.call<any>('redeemReward', { requestId: rid(), rewardId: 'itest_sync' });
    await adminDb.doc(`adminNotifications/${r.claimId}`).delete(); // eski veri / tutarsızlık
    const admin = await createTestUser();
    await makeAdmin(admin);
    const s1 = await admin.call<any>('adminSyncNotifications');
    assert.ok(s1.created >= 1);
    assert.ok((await adminDb.doc(`adminNotifications/${r.claimId}`).get()).exists);
    await admin.call<any>('adminSyncNotifications');
    const all = await adminDb.collection('adminNotifications').where('claimId', '==', r.claimId).get();
    assert.equal(all.size, 1);
  });

  test('doğrulanmamış e-posta ile talep oluşturulamaz', async () => {
    const u = await createTestUser();
    await expectCallError(u.call('redeemReward', { requestId: rid(), rewardId: 'itest_bag' }), 'failed-precondition');
  });
});

describe('Yönetici yetkisi', () => {
  test('normal kullanıcı yönetici fonksiyonlarını çağıramaz', async () => {
    const u = await createTestUser();
    await expectCallError(u.call('adminStats'), 'permission-denied');
    await expectCallError(u.call('adminGetUserEmail', { uid: u.uid, reason: 'deneme' }), 'permission-denied');
  });
  test('yönetici istatistik görür', async () => {
    const a = await createTestUser();
    await makeAdmin(a);
    const s = await a.call<any>('adminStats');
    assert.ok(s.users >= 1);
  });
});

describe('İstek kimliği (requestId) çapraz-işlem koruması', () => {
  test('aynı requestId farklı işlemde kullanılırsa kontrollü hata, yan etki yok', async () => {
    await adminDb.doc('rewards/itest_xkind').set({ name: 'Test Çapraz', priceXp: 100, active: true, stock: null });
    const u = await createTestUser();
    await makeMarketEligible(u, 1000);
    const req = rid();
    const book = await u.call<any>('addBook', { requestId: req, title: 'Çapraz Kitap', author: 'Yazar', pages: 200, review });
    const afterBook = await userDoc(u.uid);

    // Aynı requestId + aynı işlem: mevcut idempotent davranış korunur
    const again = await u.call<any>('addBook', { requestId: req, title: 'Çapraz Kitap', author: 'Yazar', pages: 200, review });
    assert.deepEqual(again, book);

    // Aynı requestId + farklı işlem: önbellekteki addBook sonucu DÖNMEZ, hata verilir
    await expectCallError(u.call('redeemReward', { requestId: req, rewardId: 'itest_xkind' }), 'invalid-argument');
    await expectCallError(u.call('logEcoActivity', { requestId: req, type: 'walk', distanceKm: 3 }), 'invalid-argument');

    // Hiçbir yan etki yok: XP değişmedi, talep/faaliyet oluşmadı, kayıt hâlâ addBook'a ait
    const after = await userDoc(u.uid);
    assert.equal(after.spendableXp, afterBook.spendableXp);
    assert.equal(after.totalXp, afterBook.totalXp);
    const claims = await adminDb.collection('rewardClaims').where('uid', '==', u.uid).get();
    assert.equal(claims.size, 0);
    const eco = await adminDb.collection(`users/${u.uid}/activities`).get();
    assert.equal(eco.size, 0);
    const reqDoc = (await adminDb.doc(`users/${u.uid}/requests/${req}`).get()).data()!;
    assert.equal(reqDoc.kind, 'addBook');

    // Taze requestId ile aynı işlemler normal çalışır
    const r = await u.call<any>('redeemReward', { requestId: rid(), rewardId: 'itest_xkind' });
    assert.ok(r.claimId);
  });
});
