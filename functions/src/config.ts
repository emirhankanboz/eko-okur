/**
 * Eko Okur iş kuralları. Tüm XP değerleri ve sınırlar buradadır.
 * Mobil uygulamadaki `app/lib/core/constants.dart` yalnızca GÖSTERİM içindir;
 * gerçek hesaplama her zaman bu dosyadaki değerlerle sunucuda yapılır.
 */

export const TIME_ZONE = 'Europe/Istanbul';
/** Firestore veritabanıyla AYNI bölge (gerçek proje: europe-west3 / Frankfurt). İstemcilerdeki
 * app/lib/core/env.dart `functionsRegion` ve admin/lib/core.dart `region` ile AYNI olmalı. */
export const REGION = 'europe-west3';

/**
 * KAPALI TEST (Aşama 3, 2026-12-04; kullanıcı onayıyla). Hukuki onay alınana kadar gerçek proje YALNIZCA kontrollü test
 * hesaplarına açıktır: `projectId` projesinde çalışırken her callable `tester` (veya `admin`) özel talebi ister
 * (`lib/closedTest.ts`). Emulator (`demo-*`) ve diğer projeler ETKİLENMEZ. Kapatmak = bu değeri `false` yapıp yeniden
 * dağıtmak (genel yayın; T-9 normal yayın kontrolünün tamamen geçmesini gerektirir). Yayın kontrolünün kapalı test modu
 * (`scripts/legal-release-check.js`) bu değerin `true` olduğunu doğrular.
 */
export const CLOSED_TEST = { enabled: true, projectId: 'your-firebase-project-id' } as const;

/** XP kategorileri. `quest` ve `market` günlük sınıra tabi değildir. */
export type XpCategory = 'book' | 'eco' | 'quiz' | 'game' | 'quest' | 'market';
export type CappedCategory = 'book' | 'eco' | 'quiz' | 'game';

export const DAILY_CAPS: Record<CappedCategory, number> = {
  book: 100,
  eco: 100,
  quiz: 100,
  game: 100,
};

// ---------------- Kitaplar ----------------
export const BOOK = {
  minReviewLength: 50,
  maxReviewLength: 2000,
  maxTitleLength: 150,
  maxAuthorLength: 100,
  maxPages: 5000,
  /** Kısa kitap eşiği: bunun altı görev/rozete sayılmaz. */
  eligibleMinPages: 30,
  /** Suistimal sınırı: günde en fazla bu kadar kitap kaydı. */
  maxBooksPerDay: 10,
};

export function bookXpForPages(pages: number): number {
  if (pages >= 200) return 60;
  if (pages >= 100) return 40;
  if (pages >= 30) return 20;
  return 0;
}

// ---------------- Görevler ----------------
export const QUESTS = {
  daily: {
    open: { xp: 5, title: 'Günün ilk açılışı' },
    quiz: { xp: 10, title: 'Bir bilgi yarışması tamamla' },
    eco: { xp: 10, title: 'Bir çevre faaliyeti kaydet' },
  },
  weekly: {
    books: { xp: 30, target: 2, title: 'İki uygun kitap bitir' },
    activeDays: { xp: 20, target: 5, title: 'Beş farklı gün uygulamayı kullan' },
    eco: { xp: 25, target: 3, title: 'Üç çevre faaliyeti tamamla' },
  },
} as const;

export type DailyQuestId = keyof typeof QUESTS.daily;
export type WeeklyQuestId = keyof typeof QUESTS.weekly;

// ---------------- Çevre faaliyetleri ----------------
export type EcoType = 'walk' | 'bike' | 'transit' | 'recycle' | 'water' | 'electricity' | 'noBag';
export type TransitMode = 'bus' | 'metro' | 'tram';

export const ECO_ACTIVITIES: Record<EcoType, { xp: number; title: string; transport: boolean }> = {
  walk: { xp: 10, title: 'Araba yerine yürüyüş', transport: true },
  bike: { xp: 10, title: 'Araba yerine bisiklet', transport: true },
  transit: { xp: 10, title: 'Araba yerine toplu taşıma', transport: true },
  recycle: { xp: 10, title: 'Geri dönüşüm', transport: false },
  water: { xp: 5, title: 'Su tasarrufu', transport: false },
  electricity: { xp: 5, title: 'Elektrik tasarrufu', transport: false },
  noBag: { xp: 5, title: 'Tek kullanımlık poşet kullanmama', transport: false },
};

export const ECO_DISTANCE = { min: 1, max: 30 };

/**
 * Varsayılan emisyon katsayıları (kg CO2e / yolcu-km).
 * Firestore `config/emissionFactors` belgesi varsa o kullanılır (yönetici değiştirebilir).
 * Kaynak: UK Government GHG Conversion Factors for Company Reporting (DESNZ), 2024,
 * "Passenger vehicles" ve "Business travel - land" tabloları. Değerler yaklaşık olup
 * Türkiye'deki araç/şebeke koşullarını birebir yansıtmaz; uygulamada "tahmini" olarak gösterilir.
 */
export const DEFAULT_EMISSION_FACTORS = {
  version: 'desnz-2024-v1',
  source:
    'UK DESNZ GHG Conversion Factors 2024 (yaklaşık değerler; yayından önce güncel tablo ile doğrulayın)',
  carKgPerKm: 0.166,
  busKgPerKm: 0.102,
  metroKgPerKm: 0.028,
  tramKgPerKm: 0.029,
  walkKgPerKm: 0,
  bikeKgPerKm: 0,
};
export type EmissionFactors = typeof DEFAULT_EMISSION_FACTORS;

// ---------------- Bilgi yarışması ----------------
export type QuizCategory = 'environment' | 'literature' | 'general';
export const QUIZ_CATEGORIES: QuizCategory[] = ['environment', 'literature', 'general'];
export const QUIZ = {
  questionsPerQuiz: 10,
  optionsPerQuestion: 4,
  xpPerCorrect: 5,
  sessionTtlMs: 30 * 60 * 1000,
  /** Kullanıcı başına hatırlanan son görülen soru sayısı (tekrarı azaltmak için). */
  seenMemory: 300,
  /** Seçim havuzu için okunacak en fazla soru. */
  poolLimit: 500,
};

// ---------------- Atık Avcısı ----------------
export type BinId = 'plastic' | 'paper' | 'glass' | 'organic';
export const GAME = {
  durationMs: 60_000,
  pointsPerCorrect: 5,
  /** Her X ms'de bir yeni atık doğar. */
  spawnIntervalMs: 900,
  /** Sunucunun ürettiği atık dizisi uzunluğu (60 sn / 0.9 sn ≈ 67). */
  sequenceLength: 70,
  /** İki bırakma arası en kısa insanî süre. */
  minDropGapMs: 250,
  /** İstemci saat sapması toleransı. */
  clockSkewMs: 5_000,
  /** Oturum açıldıktan sonra en geç bu sürede gönderilmeli. */
  maxSubmitDelayMs: 10 * 60 * 1000,
  /** Tek oyundan alınabilecek en fazla XP. */
  maxXpPerGame: 40,
};

/** Atık türleri. index sunucu ile istemci arasında ortaktır (app/lib/features/game/waste_items.dart). */
export const WASTE_ITEMS: { id: string; bin: BinId }[] = [
  { id: 'pet_bottle', bin: 'plastic' },
  { id: 'can', bin: 'plastic' },
  { id: 'yogurt_cup', bin: 'plastic' },
  { id: 'detergent', bin: 'plastic' },
  { id: 'newspaper', bin: 'paper' },
  { id: 'cardboard', bin: 'paper' },
  { id: 'notebook', bin: 'paper' },
  { id: 'paper_bag', bin: 'paper' },
  { id: 'glass_bottle', bin: 'glass' },
  { id: 'jar', bin: 'glass' },
  { id: 'perfume', bin: 'glass' },
  { id: 'apple', bin: 'organic' },
  { id: 'banana', bin: 'organic' },
  { id: 'leaf', bin: 'organic' },
  { id: 'egg_shell', bin: 'organic' },
  { id: 'bread', bin: 'organic' },
];

// ---------------- Rozetler ----------------
export type BadgeId = 'bookworm' | 'natureFriend' | 'quizMaster' | 'recycleHero' | 'steadyReader';
export const BADGES: Record<BadgeId, { title: string; target: number }> = {
  bookworm: { title: 'Kitap Kurdu', target: 10 },
  natureFriend: { title: 'Doğa Dostu', target: 20 },
  quizMaster: { title: 'Bilgi Ustası', target: 100 },
  recycleHero: { title: 'Geri Dönüşüm Kahramanı', target: 500 },
  steadyReader: { title: 'İstikrarlı Okur', target: 7 },
};

// ---------------- Market ----------------
/** Varsayılan ödüller. `name_en`/`description_en` geriye uyumlu İngilizce alanlardır (L-Aşama 4). */
export const DEFAULT_REWARDS = [
  {
    id: 'cloth_bag',
    name: 'Bez Çanta',
    description: 'Eko Okur bez çanta. Teslimat için hesabındaki e-posta adresinden seninle iletişime geçilir.',
    name_en: 'Cloth Bag',
    description_en: 'An Eko Okur cloth bag. We will contact you at the email address on your account to arrange delivery.',
    priceXp: 5000,
    icon: 'bag',
    stock: 50,
    order: 1,
  },
  {
    id: 'tree',
    name: 'Fidan Dikme',
    description: 'Senin adına bir fidan dikilmesi için bağış yapılır.',
    name_en: 'Plant a Sapling',
    description_en: 'A donation is made to plant a sapling in your name.',
    priceXp: 10000,
    icon: 'tree',
    stock: 50,
    order: 2,
  },
  {
    id: 'pet_food',
    name: 'Sokak Hayvanlarına Mama',
    description: 'Senin adına sokak hayvanları için mama bağışı yapılır.',
    name_en: 'Food for Street Animals',
    description_en: 'A food donation is made for street animals in your name.',
    priceXp: 15000,
    icon: 'pet',
    stock: 50,
    order: 3,
  },
];

export const MARKET = {
  /** Suistimal kontrolleri */
  minAccountAgeDays: 3,
  requireEmailVerified: true,
  maxPendingClaimsPerUser: 2,
  maxPendingPerReward: 1,
  maxNoteLength: 500,
};

// ---------------- Arkadaş Düellosu ----------------
export const DUEL = {
  questionsPerDuel: 10,
  optionsPerQuestion: 4,
  /** Her oyuncunun kendi bölümünü çözmek için kişisel süresi (ms). */
  totalTimeMs: 150_000,
  /**
   * Davetin toplam geçerlilik süresi (ms). Bu süre dolduğunda düello — hangi bölüm hangi
   * durumda olursa olsun (devam ediyor dahil) — bütünüyle geçersiz sayılır; bu kontrol her
   * zaman kişisel 150 sn kontrolünden ÖNCE çalışır (reconcileDuelState önceliği).
   */
  inviteTtlMs: 24 * 60 * 60 * 1000,
  /** İstemci saat sapması toleransı (yalnızca startDuelLeg bütçe hesaplamasında kullanılır). */
  clockSkewMs: 5_000,
  /** Soru havuzu için okunacak en fazla yayınlanmış soru (tüm kategoriler birleşik). */
  poolLimit: 500,
  /** syncMyDuels: tek çağrıda uzlaştırılacak en fazla açık düello (maliyet üst sınırı). */
  maxOpenDuelsPerSync: 100,
};

// ---------------- Kullanıcı ----------------
export const USERNAME_REGEX = /^[a-z0-9_]{3,20}$/;
export const DISPLAY_NAME_MAX = 40;
export const KVKK_NOTICE_VERSION = '2026-11-v1';
export const EXPLICIT_CONSENT_VERSION = '2026-11-v1';

/**
 * İzin verilen avatar kimlikleri (`avatar_01`…`avatar_25`; 21–25 2026-11-21'de eklendi). Görseller Flutter'ın yerel
 * asset'leridir (`app/assets/avatars/`); Firebase Storage KULLANILMAZ, Firestore'da yalnızca
 * bu kimliklerden biri saklanır (DECISIONS.md D-31). Flutter tarafındaki `kAvatarIds`
 * (core/constants.dart) ile birebir aynı olmalıdır.
 */
export const AVATAR_IDS: readonly string[] = Array.from(
  { length: 25 },
  (_, i) => `avatar_${String(i + 1).padStart(2, '0')}`,
);
