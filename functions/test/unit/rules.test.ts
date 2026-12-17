import { test } from 'node:test';
import assert from 'node:assert/strict';
import { bookXpForPages, DEFAULT_EMISSION_FACTORS, GAME, QUESTS, WASTE_ITEMS } from '../../src/config';
import {
  advanceStreak,
  applyBookChange,
  applyCap,
  bookKey,
  computeBookStats,
  earnedBadges,
  effectiveStreak,
  estimateCo2eSavedKg,
  gameXp,
  gradeQuiz,
  pendingQuestRewards,
  pickQuestions,
  scoreGame,
} from '../../src/lib/rules';
import { dayKey, previousDayKey, weekKey } from '../../src/lib/time';

test('güncel kitap istatistiği: ekleme, silme, sayfa eşiği ve tekrar silme', () => {
  const s0 = { active: 0, activeEligible: 0 };
  const s1 = applyBookChange(s0, null, { pages: 150 }, 30);
  assert.deepEqual(s1, { active: 1, activeEligible: 1 });
  const s2 = applyBookChange(s1, null, { pages: 10 }, 30);
  assert.deepEqual(s2, { active: 2, activeEligible: 1 });
  // Düzenleme: 10 → 40 sayfa uygun olur, 150 → 20 sayfa uygunluğunu kaybeder
  assert.deepEqual(applyBookChange(s2, { pages: 10 }, { pages: 40 }, 30), { active: 2, activeEligible: 2 });
  assert.deepEqual(applyBookChange(s2, { pages: 150 }, { pages: 20 }, 30), { active: 2, activeEligible: 0 });
  // Silme: uygun kitap silinince iki sayı birlikte azalır
  const s3 = applyBookChange(s2, { pages: 150 }, { pages: 150, deleted: true }, 30);
  assert.deepEqual(s3, { active: 1, activeEligible: 0 });
  // Zaten silinmiş kitap tekrar değişiklik üretmez; değerler negatife düşmez
  assert.deepEqual(applyBookChange(s3, { pages: 150, deleted: true }, { pages: 150, deleted: true }, 30), s3);
  assert.deepEqual(applyBookChange(s0, { pages: 150 }, { pages: 150, deleted: true }, 30), s0);
  assert.deepEqual(
    computeBookStats([{ pages: 150 }, { pages: 10 }, { pages: 300, deleted: true }, { pages: 30, deleted: false }, {}], 30),
    { active: 4, activeEligible: 2 },
  );
});

test('kitap XP tablosu sınır değerleri', () => {
  assert.equal(bookXpForPages(1), 0);
  assert.equal(bookXpForPages(29), 0);
  assert.equal(bookXpForPages(30), 20);
  assert.equal(bookXpForPages(99), 20);
  assert.equal(bookXpForPages(100), 40);
  assert.equal(bookXpForPages(199), 40);
  assert.equal(bookXpForPages(200), 60);
  assert.equal(bookXpForPages(1500), 60);
});

test('günlük sınır: kalan kadar verilir, dolunca 0', () => {
  assert.equal(applyCap(60, 0, 100), 60);
  assert.equal(applyCap(60, 60, 100), 40);
  assert.equal(applyCap(60, 100, 100), 0);
  assert.equal(applyCap(20, 120, 100), 0);
  assert.equal(applyCap(-5, 0, 100), 0);
});

test('günlük kitap senaryosu: 60 + 60 = 100 (ikincisi 40 alır), üçüncü 0', () => {
  let today = 0;
  const g = (xp: number) => {
    const a = applyCap(xp, today, 100);
    today += a;
    return a;
  };
  assert.deepEqual([g(60), g(60), g(20)], [60, 40, 0]);
});

test('kitap anahtarı büyük/küçük harf, Türkçe karakter ve boşluktan bağımsız', () => {
  assert.equal(bookKey('Kürk Mantolu Madonna', 'Sabahattin Ali'), bookKey('  kürk  mantolu MADONNA ', 'SABAHATTİN ALİ'));
  assert.equal(bookKey('IŞIK', 'Yazar'), bookKey('ışık', 'yazar'));
  assert.notEqual(bookKey('Kitap', 'Yazar A'), bookKey('Kitap', 'Yazar B'));
  assert.match(bookKey('a', 'b'), /^b_[0-9a-f]{16}$/);
});

test('kitap anahtarı: Türkçe büyük/küçük harf varyantları aynı kitap sayılır', () => {
  const k = bookKey('Kürk Mantolu Madonna', 'Sabahattin Ali');
  for (const t of ['kürk mantolu madonna', 'KÜRK MANTOLU MADONNA', 'Kürk  Mantolu  Madonna ', 'kürk mantolu madonna.'])
    assert.equal(bookKey(t, 'sabahattin ali'), k, t);
  assert.equal(bookKey('İnce Memed', 'Yaşar Kemal'), bookKey('ince memed', 'YAŞAR KEMAL'));
  assert.equal(bookKey('Çalıkuşu', 'Reşat Nuri Güntekin'), bookKey('ÇALIKUŞU', 'reşat nuri güntekin'));
  assert.equal(bookKey('Ağaçlar', 'Öğretmen'), bookKey('AĞAÇLAR', 'ÖĞRETMEN'));
  assert.notEqual(bookKey('Kürk Mantolu Madonna', 'Sabahattin Ali'), bookKey('Kürk Mantolu Madonna', 'Başka Yazar'));
});

test('Türkiye saatine göre gün anahtarı (UTC 21:30 = ertesi gün 00:30)', () => {
  assert.equal(dayKey(new Date('2026-11-10T21:30:00Z')), '2026-11-11');
  assert.equal(dayKey(new Date('2026-11-10T20:59:59Z')), '2026-11-10');
});

test('ISO hafta anahtarı pazartesi gece yarısı (TR) değişir', () => {
  // 15 Kasım 2026 Pazar 23:59 TR -> W46 ; 16 Kasım Pazartesi 00:00 TR -> W47
  assert.equal(weekKey(new Date('2026-11-15T20:59:00Z')), '2026-W46');
  assert.equal(weekKey(new Date('2026-11-15T21:00:00Z')), '2026-W47');
  // Yıl sınırı: 1 Ocak 2027 Cuma -> 2026-W53
  assert.equal(weekKey(new Date('2027-01-01T09:00:00Z')), '2026-W53');
  assert.equal(weekKey(new Date('2027-01-04T09:00:00Z')), '2027-W01');
});

test('önceki gün anahtarı ay/yıl sınırı', () => {
  assert.equal(previousDayKey('2026-03-01'), '2026-02-28');
  assert.equal(previousDayKey('2027-01-01'), '2026-12-31');
});

test('seri: ardışık gün artar, aynı gün değişmez, gün kaçarsa sıfırlanır', () => {
  let s = { current: 0, best: 0, lastDayKey: null as string | null };
  s = advanceStreak(s, '2026-11-01');
  assert.equal(s.current, 1);
  s = advanceStreak(s, '2026-11-01');
  assert.equal(s.current, 1);
  s = advanceStreak(s, '2026-11-02');
  assert.equal(s.current, 2);
  s = advanceStreak(s, '2026-11-04');
  assert.equal(s.current, 1);
  assert.equal(s.best, 2);
  assert.equal(effectiveStreak(s, '2026-11-05'), 1);
  assert.equal(effectiveStreak(s, '2026-11-06'), 0);
});

test('7 günlük seri İstikrarlı Okur rozetini açar', () => {
  let s = { current: 0, best: 0, lastDayKey: null as string | null };
  for (let d = 1; d <= 7; d++) s = advanceStreak(s, `2026-11-0${d}`);
  const zero = { eligibleBooks: 0, ecoActivities: 0, correctAnswers: 0, gamePoints: 0 };
  assert.deepEqual(earnedBadges(zero, s.best), ['steadyReader']);
});

test('rozet eşikleri', () => {
  const c = { eligibleBooks: 10, ecoActivities: 19, correctAnswers: 100, gamePoints: 500 };
  assert.deepEqual(earnedBadges(c, 6).sort(), ['bookworm', 'quizMaster', 'recycleHero']);
});

test('görev ödülleri yalnızca bir kez verilir', () => {
  const d = { quests: {} as Record<string, boolean>, opened: true, quizCompleted: true, ecoCount: 1 };
  const w = { quests: {} as Record<string, boolean>, eligibleBooks: 2, activeDays: ['a', 'b', 'c', 'd', 'e'], ecoCount: 3 };
  const first = pendingQuestRewards(d, w);
  assert.equal(first.length, 6);
  const total = first.reduce((a, r) => a + r.xp, 0);
  assert.equal(
    total,
    QUESTS.daily.open.xp + QUESTS.daily.quiz.xp + QUESTS.daily.eco.xp + QUESTS.weekly.books.xp + QUESTS.weekly.activeDays.xp + QUESTS.weekly.eco.xp,
  );
  for (const r of first) (r.scope === 'daily' ? d.quests : w.quests)[r.id] = true;
  assert.equal(pendingQuestRewards(d, w).length, 0);
});

test('karbon tahmini: yürüyüş/bisiklet/toplu taşıma, ulaşım dışı null', () => {
  const f = DEFAULT_EMISSION_FACTORS;
  assert.equal(estimateCo2eSavedKg('walk', 10, null, f), 1.66);
  assert.equal(estimateCo2eSavedKg('transit', 10, 'bus', f), 0.64);
  assert.equal(estimateCo2eSavedKg('recycle', null, null, f), null);
});

test('yarışma puanlama', () => {
  const r = gradeQuiz([0, 1, 2, 3], [0, 1, 0, null]);
  assert.deepEqual(r, [true, true, false, false]);
});

test('soru seçimi önce görülmemişleri tercih eder', () => {
  const all = Array.from({ length: 15 }, (_, i) => `q${i}`);
  const seen = all.slice(0, 10);
  const picked = pickQuestions(all, seen, 10, () => 0.5);
  assert.equal(picked.length, 10);
  assert.equal(new Set(picked).size, 10);
  for (const id of all.slice(10)) assert.ok(picked.includes(id));
});

const binOf = (seq: number[], i: number) => WASTE_ITEMS[seq[i]].bin;

test('oyun: geçerli bırakmalar sunucuda puanlanır', () => {
  const seq = [0, 4, 8, 11, 0];
  const drops = [
    { i: 0, bin: binOf(seq, 0), t: 500 },
    { i: 1, bin: binOf(seq, 1), t: 1500 },
    { i: 2, bin: 'organic' as const, t: 2500 },
  ];
  const v = scoreGame(seq, drops);
  assert.equal(v.ok, true);
  assert.equal(v.correct, 2);
  assert.equal(v.wrong, 1);
  assert.equal(v.points, 2 * GAME.pointsPerCorrect);
});

test('oyun: hile denemeleri reddedilir', () => {
  const seq = Array.from({ length: 70 }, () => 0);
  assert.equal(scoreGame(seq, [{ i: 5, bin: 'plastic', t: 100 }]).reason, 'before_spawn');
  assert.equal(
    scoreGame(seq, [
      { i: 0, bin: 'plastic', t: 1000 },
      { i: 0, bin: 'plastic', t: 2000 },
    ]).reason,
    'duplicate_item',
  );
  assert.equal(
    scoreGame(seq, [
      { i: 0, bin: 'plastic', t: 1000 },
      { i: 1, bin: 'plastic', t: 1100 },
    ]).reason,
    'too_fast',
  );
  assert.equal(scoreGame(seq, [{ i: 0, bin: 'plastic', t: 99_000 }]).reason, 'bad_time');
  assert.equal(scoreGame(seq, [{ i: 999, bin: 'plastic', t: 1000 }]).reason, 'bad_index');
});

test('oyun XP dönüşümü: oyun başına en fazla 40, düşük isabette yarım', () => {
  assert.equal(gameXp(0, 0), 0);
  assert.equal(gameXp(20, 0), 20);
  assert.equal(gameXp(60, 5), 40);
  assert.equal(gameXp(10, 10), 5); // %50 isabet
  assert.equal(gameXp(6, 4), 6); // %60 isabet
});
