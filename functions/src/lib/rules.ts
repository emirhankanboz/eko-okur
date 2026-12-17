/**
 * Saf (Firebase'e bağımlı olmayan) iş kuralı fonksiyonları.
 * Birim testleri bu dosyayı doğrudan test eder.
 */
import {
  BADGES,
  BadgeId,
  BinId,
  EcoType,
  EmissionFactors,
  GAME,
  QUESTS,
  TransitMode,
  WASTE_ITEMS,
} from '../config';
import { previousDayKey } from './time';

/** Kalan günlük sınıra göre verilebilecek XP. */
export function applyCap(requested: number, alreadyToday: number, cap: number): number {
  if (requested <= 0) return 0;
  const remaining = Math.max(0, cap - alreadyToday);
  return Math.min(requested, remaining);
}

/** Kitap adı + yazar için tekrar kontrol anahtarı (Türkçe karakter duyarlı normalizasyon). */
export function normalizeText(s: string): string {
  return s
    .toLocaleLowerCase('tr-TR')
    .normalize('NFKD')
    .replace(/[̀-ͯ]/g, '')
    .replace(/ı/g, 'i')
    .replace(/[^a-z0-9]+/g, ' ')
    .trim()
    .replace(/\s+/g, ' ');
}

export function bookKey(title: string, author: string): string {
  const raw = `${normalizeText(title)}|${normalizeText(author)}`;
  // Firestore belge kimliği için güvenli, deterministik kısa anahtar (FNV-1a 64 bit, iki 32 bit parça).
  let h1 = 0x811c9dc5;
  let h2 = 0x01000193;
  for (let i = 0; i < raw.length; i++) {
    const c = raw.charCodeAt(i);
    h1 = Math.imul(h1 ^ c, 0x01000193) >>> 0;
    h2 = Math.imul(h2 ^ c, 0x0100019d) >>> 0;
  }
  return `b_${h1.toString(16).padStart(8, '0')}${h2.toString(16).padStart(8, '0')}`;
}

/**
 * Yinelenen kitap karşılaştırması için GÜÇLENDİRİLMİŞ anahtar (v2, 2026-11-28). v1 (`bookKey`) korunur ve eski
 * kayıtlarla eşleşme için ikisi birlikte denetlenir. v2 ek olarak: Kiril/Yunan benzer harfleri Latin karşılığına çevirir,
 * görünmez/ayraç karakterleri ve TÜM boşlukları yok sayar ("S.u.ç ve-Ceza" = "Suç ve Ceza" = "SUÇVECEZA").
 * Sayfa sayısı anahtara GİRMEZ (sayfa değiştirerek denetim aşılamaz). Harf/rakam içeriği farklı kitaplar ayrı kalır.
 */
const CONFUSABLES: Record<string, string> = {
  а: 'a', в: 'b', е: 'e', ё: 'e', к: 'k', м: 'm', н: 'h', о: 'o', р: 'p', с: 'c', т: 't', у: 'y', х: 'x', і: 'i', ї: 'i',
  ј: 'j', ѕ: 's', ԁ: 'd', ӏ: 'l', α: 'a', β: 'b', ε: 'e', η: 'n', ι: 'i', κ: 'k', ν: 'v', ο: 'o', ρ: 'p', τ: 't', υ: 'u',
  χ: 'x', ς: 's', ß: 'ss', æ: 'ae', œ: 'oe', ø: 'o', đ: 'd', ł: 'l', þ: 'th',
};

export function compactText(s: string): string {
  const lower = s.toLocaleLowerCase('tr-TR').normalize('NFKD').replace(/[̀-ͯ]/g, '').replace(/ı/g, 'i');
  let out = '';
  for (const ch of lower) out += CONFUSABLES[ch] ?? ch;
  return out.replace(/[^a-z0-9]+/g, '');
}

function fnvKey(prefix: string, raw: string): string {
  let h1 = 0x811c9dc5;
  let h2 = 0x01000193;
  for (let i = 0; i < raw.length; i++) {
    const c = raw.charCodeAt(i);
    h1 = Math.imul(h1 ^ c, 0x01000193) >>> 0;
    h2 = Math.imul(h2 ^ c, 0x0100019d) >>> 0;
  }
  return `${prefix}${h1.toString(16).padStart(8, '0')}${h2.toString(16).padStart(8, '0')}`;
}

export function bookKey2(title: string, author: string): string {
  return fnvKey('k2_', `${compactText(title)}|${compactText(author)}`);
}

/**
 * Bir gönderim için denetlenecek anahtarlar. `exact`: aynı kitap (v1 veya v2 anahtarı XP geçmişinde varsa yinelenen).
 * `titleOnly`: YAZARSIZ eski kayıtlarla belirsiz eşleşme (yalnızca uyarı; otomatik birleştirilmez).
 */
export function bookMatchKeys(title: string, author: string) {
  return {
    exact: [bookKey(title, author), bookKey2(title, author)],
    titleOnly: compactText(author) ? [bookKey(title, ''), bookKey2(title, '')] : [],
  };
}

// ---------------- Seri ----------------
export interface StreakState {
  current: number;
  best: number;
  lastDayKey: string | null;
}

/** Günün ilk açılışında seriyi günceller. Aynı gün tekrar çağrılırsa değişmez. */
export function advanceStreak(s: StreakState, today: string): StreakState {
  if (s.lastDayKey === today) return s;
  const current = s.lastDayKey === previousDayKey(today) ? s.current + 1 : 1;
  return { current, best: Math.max(s.best, current), lastDayKey: today };
}

/** Gösterim için: bugün veya dün girilmediyse seri fiilen 0'dır. */
export function effectiveStreak(s: StreakState, today: string): number {
  if (s.lastDayKey === today || s.lastDayKey === previousDayKey(today)) return s.current;
  return 0;
}

// ---------------- Rozetler ----------------
export interface Counters {
  eligibleBooks: number;
  ecoActivities: number;
  correctAnswers: number;
  gamePoints: number;
}

export function badgeProgress(c: Counters, bestStreak: number): Record<BadgeId, number> {
  return {
    bookworm: c.eligibleBooks,
    natureFriend: c.ecoActivities,
    quizMaster: c.correctAnswers,
    recycleHero: c.gamePoints,
    steadyReader: bestStreak,
  };
}

export function earnedBadges(c: Counters, bestStreak: number): BadgeId[] {
  const p = badgeProgress(c, bestStreak);
  return (Object.keys(BADGES) as BadgeId[]).filter((id) => p[id] >= BADGES[id].target);
}

// ---------------- Görevler ----------------
export interface DailyState {
  quests: Partial<Record<keyof typeof QUESTS.daily, boolean>>;
  opened: boolean;
  quizCompleted: boolean;
  ecoCount: number;
}
export interface WeeklyState {
  quests: Partial<Record<keyof typeof QUESTS.weekly, boolean>>;
  eligibleBooks: number;
  activeDays: string[];
  ecoCount: number;
}

/** Tamamlanmış fakat henüz ödülü verilmemiş görevleri döndürür. */
export function pendingQuestRewards(
  d: DailyState,
  w: WeeklyState,
): { scope: 'daily' | 'weekly'; id: string; xp: number }[] {
  const out: { scope: 'daily' | 'weekly'; id: string; xp: number }[] = [];
  if (d.opened && !d.quests.open) out.push({ scope: 'daily', id: 'open', xp: QUESTS.daily.open.xp });
  if (d.quizCompleted && !d.quests.quiz) out.push({ scope: 'daily', id: 'quiz', xp: QUESTS.daily.quiz.xp });
  if (d.ecoCount > 0 && !d.quests.eco) out.push({ scope: 'daily', id: 'eco', xp: QUESTS.daily.eco.xp });
  if (w.eligibleBooks >= QUESTS.weekly.books.target && !w.quests.books)
    out.push({ scope: 'weekly', id: 'books', xp: QUESTS.weekly.books.xp });
  if (w.activeDays.length >= QUESTS.weekly.activeDays.target && !w.quests.activeDays)
    out.push({ scope: 'weekly', id: 'activeDays', xp: QUESTS.weekly.activeDays.xp });
  if (w.ecoCount >= QUESTS.weekly.eco.target && !w.quests.eco)
    out.push({ scope: 'weekly', id: 'eco', xp: QUESTS.weekly.eco.xp });
  return out;
}

// ---------------- Karbon ----------------
/**
 * Araba yerine seçilen ulaşımla tahmini CO2e tasarrufu (kg). 3 ondalığa yuvarlanır.
 * Ulaşım dışı faaliyetler için tahmin üretilmez (null).
 */
export function estimateCo2eSavedKg(
  type: EcoType,
  distanceKm: number | null,
  mode: TransitMode | null,
  f: EmissionFactors,
): number | null {
  if (distanceKm == null) return null;
  let modeFactor: number;
  switch (type) {
    case 'walk':
      modeFactor = f.walkKgPerKm;
      break;
    case 'bike':
      modeFactor = f.bikeKgPerKm;
      break;
    case 'transit':
      modeFactor = mode === 'bus' ? f.busKgPerKm : mode === 'metro' ? f.metroKgPerKm : f.tramKgPerKm;
      break;
    default:
      return null;
  }
  const saved = Math.max(0, (f.carKgPerKm - modeFactor) * distanceKm);
  return Math.round(saved * 1000) / 1000;
}

// ---------------- Atık Avcısı ----------------
export interface GameDrop {
  /** Dizideki atık sırası (0 tabanlı). */
  i: number;
  /** Bırakıldığı kutu. */
  bin: BinId;
  /** Oyun başlangıcından itibaren ms. */
  t: number;
}

export interface GameValidation {
  ok: boolean;
  reason?: string;
  correct: number;
  wrong: number;
  points: number;
}

/**
 * Oyun olaylarını sunucu tarafında yeniden puanlar.
 * İstemcinin gönderdiği skor kullanılmaz; yalnızca bırakma olayları doğrulanır.
 */
export function scoreGame(sequence: number[], drops: GameDrop[]): GameValidation {
  const fail = (reason: string): GameValidation => ({ ok: false, reason, correct: 0, wrong: 0, points: 0 });
  if (!Array.isArray(drops)) return fail('drops');
  const maxDrops = Math.ceil(GAME.durationMs / GAME.spawnIntervalMs) + 1;
  if (drops.length > maxDrops) return fail('too_many_drops');
  const seen = new Set<number>();
  let lastT = -Infinity;
  let correct = 0;
  let wrong = 0;
  const sorted = [...drops].sort((a, b) => a.t - b.t);
  for (const d of sorted) {
    if (!Number.isInteger(d.i) || d.i < 0 || d.i >= sequence.length) return fail('bad_index');
    if (typeof d.t !== 'number' || !Number.isFinite(d.t) || d.t < 0 || d.t > GAME.durationMs + 500)
      return fail('bad_time');
    if (seen.has(d.i)) return fail('duplicate_item');
    // Atık doğmadan önce bırakılamaz.
    if (d.t < d.i * GAME.spawnIntervalMs) return fail('before_spawn');
    if (d.t - lastT < GAME.minDropGapMs) return fail('too_fast');
    if (!['plastic', 'paper', 'glass', 'organic'].includes(d.bin)) return fail('bad_bin');
    seen.add(d.i);
    lastT = d.t;
    const item = WASTE_ITEMS[sequence[d.i]];
    if (item && item.bin === d.bin) correct++;
    else wrong++;
  }
  return { ok: true, correct, wrong, points: correct * GAME.pointsPerCorrect };
}

/**
 * Oyun puanı -> XP dönüşümü (DECISIONS.md D-07):
 * - Her doğru atık 1 XP (5 puan = 1 XP), oyun başına en fazla 40 XP.
 * - İsabet oranı %60'ın altındaysa XP yarıya düşer (rastgele sürüklemeyi caydırır).
 */
export function gameXp(correct: number, wrong: number): number {
  const base = Math.min(GAME.maxXpPerGame, correct);
  const total = correct + wrong;
  if (total === 0) return 0;
  const accuracy = correct / total;
  return accuracy >= 0.6 ? base : Math.floor(base / 2);
}

/** Basit kriptografik olmayan karıştırma (Fisher-Yates) için rastgele kaynak. */
export function sample<T>(arr: T[], n: number, rand: () => number = Math.random): T[] {
  const a = [...arr];
  for (let i = a.length - 1; i > 0; i--) {
    const j = Math.floor(rand() * (i + 1));
    [a[i], a[j]] = [a[j], a[i]];
  }
  return a.slice(0, n);
}

/** Tekrarı azaltarak soru seçer: önce görülmemişler, eksik kalırsa görülmüşler. */
export function pickQuestions(allIds: string[], seen: string[], n: number, rand: () => number = Math.random): string[] {
  const seenSet = new Set(seen);
  const fresh = allIds.filter((id) => !seenSet.has(id));
  const picked = sample(fresh, n, rand);
  if (picked.length < n) {
    // Eskiden görülenlerden en eski görülenleri tercih et (seen dizisi eskiden yeniye sıralı).
    const pickedSet = new Set(picked);
    const allSet = new Set(allIds);
    for (const id of seen) {
      if (picked.length >= n) break;
      if (allSet.has(id) && !pickedSet.has(id)) {
        picked.push(id);
        pickedSet.add(id);
      }
    }
  }
  return picked;
}

export function gradeQuiz(correctIndexes: number[], answers: (number | null)[]): boolean[] {
  return correctIndexes.map((c, i) => answers[i] === c);
}

// ---------------- Kitap istatistikleri ----------------
/**
 * Kullanıcının GÜNCEL kitaplığı (silinmemiş kitaplar). Tarihsel başarı sayaçlarından
 * (`counters.books`, `counters.eligibleBooks`) ve XP kayıtlarından (`bookKeys`, ledger) ayrıdır:
 * silme ve düzenleme yalnızca bu değerleri değiştirir.
 */
export interface BookStats {
  /** Silinmemiş kitap sayısı ("Toplam kitap"). */
  active: number;
  /** Silinmemiş ve en az `minPages` sayfalık kitap sayısı ("Uygun kitap"). */
  activeEligible: number;
}

export interface BookStateLike {
  pages?: unknown;
  deleted?: unknown;
  /** Kitap onay sistemi (2026-11-28): 'pending' | 'approved' | 'rejected' | 'cancelled'. Alanı olmayan eski kitaplar onaylıdır. */
  status?: unknown;
}

/** Kitabın onay durumu. Alan yoksa (sistemden önce eklenmiş kitap) ONAYLI kabul edilir. */
export function bookStatus(b: BookStateLike | null | undefined): 'pending' | 'approved' | 'rejected' | 'cancelled' {
  const s = b?.status;
  return s === 'pending' || s === 'rejected' || s === 'cancelled' ? s : 'approved';
}

/** Yalnızca onaylı ve silinmemiş kitaplar güncel istatistiklere sayılır (bekleyen/reddedilen/iptal edilen SAYILMAZ). */
const isActiveBook = (b: BookStateLike | null | undefined): boolean =>
  !!b && b.deleted !== true && bookStatus(b) === 'approved';
const isActiveEligibleBook = (b: BookStateLike | null | undefined, minPages: number): boolean =>
  isActiveBook(b) && typeof b!.pages === 'number' && (b!.pages as number) >= minPages;

/** Tüm kitap belgelerinden istatistiği baştan hesaplar (eski hesaplar için tek seferlik geçiş). */
export function computeBookStats(books: BookStateLike[], minPages: number): BookStats {
  let active = 0;
  let activeEligible = 0;
  for (const b of books) {
    if (isActiveBook(b)) active++;
    if (isActiveEligibleBook(b, minPages)) activeEligible++;
  }
  return { active, activeEligible };
}

/**
 * Bir kitabın önceki/sonraki durumuna göre güncel istatistiği değiştirir.
 * Ekleme: before=null · Silme: after.deleted=true · Düzenleme: sayfa 30 eşiğini geçerse uygunluk değişir.
 */
export function applyBookChange(
  s: BookStats,
  before: BookStateLike | null,
  after: BookStateLike | null,
  minPages: number,
): BookStats {
  const delta = (f: (b: BookStateLike | null) => boolean) => (f(after) ? 1 : 0) - (f(before) ? 1 : 0);
  return {
    active: Math.max(0, s.active + delta(isActiveBook)),
    activeEligible: Math.max(0, s.activeEligible + delta((b) => isActiveEligibleBook(b, minPages))),
  };
}

// ---------------- Arkadaş düellosu (saf mantık) ----------------
export type DuelLegStatus = 'not_started' | 'in_progress' | 'done';
export type DuelOverallStatus = 'open' | 'completed' | 'cancelled' | 'voided';
export type DuelFinishReason = 'completed' | 'timeout' | null;

export interface DuelLeg {
  status: DuelLegStatus;
  startedAtMs: number | null;
  /** 0..questionsPerDuel — sıradaki beklenen soru indeksi; tek yetkili ilerleme işaretçisi. */
  answeredCount: number;
  answers: (number | null)[];
  score: number;
  /** Bitirildiğinde kişisel çözme süresi (ms), en fazla totalTimeMs. */
  timeMs: number | null;
  finishReason: DuelFinishReason;
}

export interface DuelQuestionSnapshot {
  text: string;
  options: string[];
  correctIndex: number;
  explanation: string | null;
  /** İsteğe bağlı İngilizce metin (L-Aşama 4). Seçenek sırası Türkçe ile aynı → correctIndex ortak. */
  text_en?: string;
  options_en?: string[];
}

/** İstemciye gidebilecek soru alanları — doğru cevap/açıklama ASLA dahil değildir. */
export interface PublicQuestion {
  text: string;
  options: string[];
  text_en?: string;
  options_en?: string[];
}

/**
 * Soru belgesindeki geriye uyumlu İngilizce alanları döner; yalnızca eksiksiz ve Türkçe seçeneklerle
 * aynı sayıda ise (aksi hâlde boş nesne → istemci Türkçe gösterir). Doğru cevap bilgisi içermez.
 */
export function englishQuestionFields(q: Record<string, unknown>): { text_en?: string; options_en?: string[] } {
  const t = q.text_en;
  const o = q.options_en;
  const trCount = Array.isArray(q.options) ? q.options.length : -1;
  if (typeof t !== 'string' || t.trim() === '' || !Array.isArray(o) || o.length !== trCount) return {};
  if (!o.every((x) => typeof x === 'string' && x.trim() !== '')) return {};
  return { text_en: t, options_en: [...(o as string[])] };
}

/** Oturum/snapshot sorusunu istemciye gidecek biçime indirger (correctIndex/explanation düşer). */
export function toPublicQuestion(q: { text: string; options: string[]; text_en?: string; options_en?: string[] }): PublicQuestion {
  return { text: q.text, options: q.options, ...englishQuestionFields(q as unknown as Record<string, unknown>) };
}

export interface DuelResult {
  /** null = berabere. */
  winnerUid: string | null;
  scores: Record<string, number>;
  times: Record<string, number>;
}

export interface DuelState {
  pairKey: string;
  uidA: string;
  uidB: string;
  /** Davet eden kullanıcının seçtiği kategori; 10 soru YALNIZCA bu kategoriden seçilir. */
  category: string;
  status: DuelOverallStatus;
  createdAtMs: number;
  expiresAtMs: number;
  questions: DuelQuestionSnapshot[];
  legs: Record<string, DuelLeg>;
  result: DuelResult | null;
  cancelledBy: string | null;
  resolvedAtMs: number | null;
}

/** İki kullanıcı arasında sıraya bağlı olmayan deterministik kilit/eşleşme anahtarı. */
export function pairKey(a: string, b: string): string {
  return a < b ? `${a}_${b}` : `${b}_${a}`;
}

/**
 * Düello kazananını belirler: önce skor (yüksek kazanır), eşitlikte kişisel süre
 * (kısa olan kazanır), ikisi de eşitse berabere (null).
 */
export function duelWinner(
  uidA: string,
  scoreA: number,
  timeA: number,
  uidB: string,
  scoreB: number,
  timeB: number,
): string | null {
  if (scoreA !== scoreB) return scoreA > scoreB ? uidA : uidB;
  if (timeA !== timeB) return timeA < timeB ? uidA : uidB;
  return null;
}

/** questionIndex zaten cevaplanmış bir indeksse ve değer aynıysa: güvenli tekrar gönderim. */
export function isDuplicateSameAnswer(leg: DuelLeg, questionIndex: number, answerIndex: number): boolean {
  return questionIndex < leg.answeredCount && leg.answers[questionIndex] === answerIndex;
}

/** İki bölüm de bittiyse düelloyu 'completed' olarak sonuçlandırır; değilse değiştirmez. */
export function maybeFinalizeDuel(d: DuelState, now: number): DuelState {
  if (d.status !== 'open') return d;
  const a = d.legs[d.uidA];
  const b = d.legs[d.uidB];
  if (a.status !== 'done' || b.status !== 'done') return d;
  const timeA = a.timeMs ?? 0;
  const timeB = b.timeMs ?? 0;
  const winnerUid = duelWinner(d.uidA, a.score, timeA, d.uidB, b.score, timeB);
  return {
    ...d,
    status: 'completed',
    resolvedAtMs: now,
    result: {
      winnerUid,
      scores: { [d.uidA]: a.score, [d.uidB]: b.score },
      times: { [d.uidA]: timeA, [d.uidB]: timeB },
    },
  };
}

/**
 * Tembel (lazy) uzlaştırma: Cloud Scheduler kullanılmadığı için her düello-dokunan çağrının
 * başında çalışır. Öncelik sırası KESİNDİR:
 *  1) Düello zaten açık değilse hiçbir şey değişmez.
 *  2) 24 saatlik genel süre dolduysa düello — devam eden bir bölüm olsa bile — bütünüyle
 *     'voided' sayılır. Bu kontrol kişisel 150 sn kontrolünden HER ZAMAN önce gelir.
 *  3) 24 saat dolmadıysa, süresi geçen (kişisel bütçeyi veya kalan 24h'i aşan) devam eden
 *     bölümler 'done'/'timeout' olarak kapatılır.
 *  4) İki bölüm de bittiyse düello 'completed' olarak sonuçlandırılır.
 */
export function reconcileDuelState(
  d: DuelState,
  now: number,
  timeBudgetMs: number,
): { state: DuelState; changed: boolean } {
  if (d.status !== 'open') return { state: d, changed: false };

  if (now >= d.expiresAtMs) {
    return { changed: true, state: { ...d, status: 'voided', result: null, resolvedAtMs: now } };
  }

  let legs = d.legs;
  let anyTimeout = false;
  for (const uid of [d.uidA, d.uidB]) {
    const leg = legs[uid];
    if (leg.status === 'in_progress' && leg.startedAtMs != null) {
      const elapsed = now - leg.startedAtMs;
      const budget = Math.min(timeBudgetMs, d.expiresAtMs - leg.startedAtMs);
      if (elapsed > budget) {
        legs = { ...legs, [uid]: { ...leg, status: 'done', timeMs: Math.max(0, budget), finishReason: 'timeout' } };
        anyTimeout = true;
      }
    }
  }
  if (!anyTimeout) return { state: d, changed: false };

  return { changed: true, state: maybeFinalizeDuel({ ...d, legs }, now) };
}

// ---------------- İstek tekrar önleme (idempotency) ----------------
/** `users/{uid}/requests/{requestId}` kaydının saklanan biçimi (yalnızca okunan alanlar). */
export interface StoredRequest {
  kind?: unknown;
  result?: unknown;
}

/**
 * Önbellekteki istek kaydını, beklenen işlem türüyle karşılaştırır.
 * - Aynı `kind` → `{ ok: true, result }` (mevcut idempotent davranış: önceki sonuç döner).
 * - Farklı/eksik `kind` → `{ ok: false }`: aynı `requestId` başka bir işlemde kullanılmış;
 *   çağıran taraf alakasız sonucu DÖNDÜRMEMELİ, kontrollü hata vermelidir.
 */
export function matchCachedRequest(
  stored: StoredRequest,
  expectedKind: string,
): { ok: true; result: unknown } | { ok: false; storedKind: string | null } {
  if (stored.kind === expectedKind) return { ok: true, result: stored.result };
  return { ok: false, storedKind: typeof stored.kind === 'string' ? stored.kind : null };
}

// ---------------- Yönetici kitap silmesinde XP geri alma (2026-11-28) ----------------
/** Ledger kaydının XP geri alma hesabında kullanılan alanları. */
export interface BookLedgerEntry {
  amount?: unknown;
  category?: unknown;
  sourceId?: unknown;
}

/**
 * Bir kitabın GERÇEK XP kazanımı: `users/{uid}/ledger` içinde `category: 'book'` ve `sourceId: kitapId` olan kayıtların
 * toplamı (kazanım kaydı + varsa önceki ters kayıtlar). Kitap belgesindeki `xpAwarded` alanı istemciye gösterim içindir;
 * geri alınacak miktar her zaman bu kalıcı kayıttan belirlenir. Sonuç 0'ın altına inmez.
 */
export function bookEarnedXp(entries: BookLedgerEntry[], bookId: string): number {
  let sum = 0;
  for (const e of entries) {
    if (e.category !== 'book' || e.sourceId !== bookId) continue;
    const a = Number(e.amount);
    if (Number.isFinite(a)) sum += Math.trunc(a);
  }
  return Math.max(0, sum);
}

export interface XpRevokeInput {
  /** Kitaptan kazanılan XP (bookEarnedXp). */
  earned: number;
  spendableXp: number;
  totalXp: number;
  /** Kitabın eklendiği haftanın `periods/w_*` XP'si (belge yoksa null). */
  bookWeekXp: number | null;
  /** Herkese açık profildeki haftalık XP; yalnızca profilin haftası kitabın haftasıyla aynıysa verilir, yoksa null. */
  profileWeeklyXp: number | null;
}

export interface XpRevokePlan {
  /** Toplam XP'den (genel sıralama) düşülen. */
  revokedTotal: number;
  /** Harcanabilir XP'den düşülen (bakiyeyle sınırlı). */
  recovered: number;
  /** Harcanmış olduğu için geri alınamayan (yalnızca bilgi + denetim kaydı; borç/negatif bakiye YOK). */
  unrecovered: number;
  spendableXp: number;
  totalXp: number;
  bookWeekXp: number | null;
  profileWeeklyXp: number | null;
}

/**
 * XP geri alma planı (saf). Mevcut ayrım korunur: toplam XP (genel sıralama) kazanılmış XP'nin tamamı kadar düşer;
 * harcanabilir XP yalnızca mevcut bakiye kadar düşer (asla negatif olmaz); haftalık XP yalnızca kitabın haftasında ve
 * herkese açık profil aynı haftayı gösteriyorsa düşer (haftalık sıralama ile kişisel haftalık kayıt tutarlı kalır).
 */
export function planXpRevoke(i: XpRevokeInput): XpRevokePlan {
  const n = (v: number) => Math.max(0, Math.trunc(Number.isFinite(v) ? v : 0));
  const earned = n(i.earned);
  const spendable = n(i.spendableXp);
  const total = n(i.totalXp);
  const revokedTotal = Math.min(earned, total);
  const recovered = Math.min(earned, spendable);
  return {
    revokedTotal,
    recovered,
    unrecovered: earned - recovered,
    spendableXp: spendable - recovered,
    totalXp: total - revokedTotal,
    bookWeekXp: i.bookWeekXp === null ? null : Math.max(0, n(i.bookWeekXp) - earned),
    profileWeeklyXp: i.profileWeeklyXp === null ? null : Math.max(0, n(i.profileWeeklyXp) - earned),
  };
}

// ---------------- Başlatma hız sınırı (D2, 2026-11-28; teknik kötüye kullanım koruması) ----------------
/**
 * Quiz / Atık Avcısı / düello başlatma için kullanıcı başına kayan pencere. Normal oyunu kısıtlamaz (oyun hakkı veya
 * günlük kota DEĞİLDİR; XP sınırları ayrıdır): ardışık iki başlatma arasında en az [minGapMs], [windowMs] içinde en çok
 * [max] başlatma. Saf fonksiyon; durum `users/{uid}/limits/starts` belgesinde (istemciye kapalı) transaction içinde tutulur.
 */
export const START_LIMIT = { minGapMs: 2_000, windowMs: 10 * 60_000, max: 20 } as const;

export function checkStartRate(
  history: unknown,
  now: number,
  limit: { minGapMs: number; windowMs: number; max: number } = START_LIMIT,
): { ok: boolean; history: number[] } {
  const recent = (Array.isArray(history) ? history : [])
    .filter((t): t is number => typeof t === 'number' && Number.isFinite(t) && t > now - limit.windowMs && t <= now + 60_000)
    .sort((a, b) => a - b)
    .slice(-limit.max);
  const last = recent.length ? recent[recent.length - 1] : -Infinity;
  if (now - last < limit.minGapMs || recent.length >= limit.max) return { ok: false, history: recent };
  return { ok: true, history: [...recent, now] };
}
