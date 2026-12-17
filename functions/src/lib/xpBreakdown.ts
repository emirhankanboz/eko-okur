/**
 * D9 (2026-11-28): ödül talebini inceleyen yönetici için XP kaynak dağılımı — SAF hesaplama (Firebase'siz, birim testli).
 *
 * Kaynak: `users/{uid}/ledger` (UserTx.commit ve kitap XP geri alma yazar). Gerçekte var olan türler:
 *  - category 'book'  reason 'book'                 → kitap okuma (onaylı kitap XP'si)
 *  - category 'book'  reason 'revoke:admin|user'    → kitap XP'si geri alma (amount < 0; spendableDelta/unrecovered)
 *  - category 'eco'   reason 'eco:<tür>'            → çevre faaliyeti
 *  - category 'quiz'  reason 'quiz'                 → bilgi yarışması
 *  - category 'game'  reason 'game'                 → Atık Avcısı
 *  - category 'quest' reason 'quest:daily:<id>'     → günlük görev (günün ilk açılışı dahil)
 *  - category 'quest' reason 'quest:weekly:<id>'    → haftalık görev
 *  - category 'market' amount < 0 (reward:<id>)      → ödül harcaması
 *  - category 'market' amount > 0 (refund:<id>)      → reddedilen talep iadesi
 * Düello ve rozetler XP VERMEZ (tasarım gereği) → ayrı kategori yoktur. Bilinmeyen kayıt "diğer" altında gösterilir.
 *
 * Bakiye formülleri (UserTx ile aynı): toplam XP = Σ amount (affectsTotal); harcanabilir = Σ (spendableDelta ?? amount).
 * Tarama SINIRLIDIR (en yeni [cap] kayıt). Kayıt sayısı sınırı aşarsa sonuç KISMİ işaretlenir; kısmi geçmişten kesin
 * toplam/uyum sonucu ÜRETİLMEZ. Hiçbir değer kullanıcıyı "hileci" olarak etiketlemez; yalnızca bilgi verir.
 */

import { dayKey } from './time';

export type EarnSource = 'book' | 'eco' | 'quiz' | 'game' | 'questDaily' | 'questWeekly' | 'other';
export const EARN_SOURCES: EarnSource[] = ['book', 'eco', 'quiz', 'game', 'questDaily', 'questWeekly', 'other'];

export interface LedgerRow {
  amount: number;
  category?: string | null;
  reason?: string | null;
  affectsTotal?: boolean | null;
  spendableDelta?: number | null;
  unrecovered?: number | null;
  dayKey?: string | null;
  createdAtMs?: number | null;
}

export type SourceTotals = Record<EarnSource, number>;
const emptySources = (): SourceTotals => ({ book: 0, eco: 0, quiz: 0, game: 0, questDaily: 0, questWeekly: 0, other: 0 });

export interface WindowSummary {
  fromDayKey: string;
  earned: SourceTotals;
  earnedTotal: number;
  activeDays: number;
  /** Pencere içindeki TÜM kayıtlar tarandı mı? (Tam geçmiş VEYA taranan en eski kayıt pencereden önce.) */
  complete: boolean;
}

export interface XpBreakdown {
  coverage: {
    ledgerCount: number;
    scanned: number;
    complete: boolean;
    cap: number;
    oldestDayKey: string | null;
    newestDayKey: string | null;
  };
  earned: SourceTotals;
  earnedTotal: number;
  revoked: number;
  revokeUnrecovered: number;
  spent: number;
  refunded: number;
  windows: { last7: WindowSummary; last30: WindowSummary };
  /** Son 30 günde, sınırlı kategorilerde günlük XP sınırına ulaşılan gün sayısı (yalnızca bilgi). */
  capDaysLast30: Record<'book' | 'eco' | 'quiz' | 'game', number>;
  /** Yalnızca geçmiş TAM tarandıysa: ledger'dan beklenen bakiye ile profil bakiyesi. Kısmi taramada null. */
  reconciliation: null | {
    ledgerTotalXp: number;
    profileTotalXp: number;
    totalDiff: number;
    ledgerSpendableXp: number;
    profileSpendableXp: number;
    spendableDiff: number;
  };
}

export function earnSource(row: LedgerRow): EarnSource {
  const c = row.category ?? '';
  const r = row.reason ?? '';
  if (c === 'book') return 'book';
  if (c === 'eco') return 'eco';
  if (c === 'quiz') return 'quiz';
  if (c === 'game') return 'game';
  if (c === 'quest') return r.startsWith('quest:weekly:') ? 'questWeekly' : 'questDaily';
  return 'other';
}

const isRevoke = (r: LedgerRow) => (r.reason ?? '').startsWith('revoke:') && r.amount < 0;
const num = (v: unknown) => (typeof v === 'number' && Number.isFinite(v) ? v : 0);

export function computeXpBreakdown(args: {
  rows: LedgerRow[];
  ledgerCount: number;
  cap: number;
  todayKey: string;
  last7FromKey: string;
  last30FromKey: string;
  caps: Record<'book' | 'eco' | 'quiz' | 'game', number>;
  profile: { totalXp: number; spendableXp: number };
}): XpBreakdown {
  const { rows, ledgerCount, cap } = args;
  const earned = emptySources();
  let revoked = 0;
  let revokeUnrecovered = 0;
  let spent = 0;
  let refunded = 0;
  let ledgerTotal = 0;
  let ledgerSpendable = 0;
  const w7 = emptySources();
  const w30 = emptySources();
  const days7 = new Set<string>();
  const days30 = new Set<string>();
  const perDay = new Map<string, Record<string, number>>();
  let oldest: string | null = null;
  let newest: string | null = null;
  let oldestCreatedMs: number | null = null;

  for (const r of rows) {
    const amount = num(r.amount);
    const day = typeof r.dayKey === 'string' ? r.dayKey : null;
    if (typeof r.createdAtMs === 'number' && (oldestCreatedMs === null || r.createdAtMs < oldestCreatedMs)) oldestCreatedMs = r.createdAtMs;
    if (day) {
      if (!oldest || day < oldest) oldest = day;
      if (!newest || day > newest) newest = day;
    }
    if (r.affectsTotal === true) ledgerTotal += amount;
    ledgerSpendable += typeof r.spendableDelta === 'number' ? r.spendableDelta : amount;

    if (r.category === 'market') {
      if (amount < 0) spent += -amount;
      else refunded += amount;
      continue;
    }
    if (isRevoke(r)) {
      revoked += -amount;
      revokeUnrecovered += num(r.unrecovered);
      continue;
    }
    if (amount <= 0) continue;
    const src = earnSource(r);
    earned[src] += amount;
    if (day && day >= args.last30FromKey && day <= args.todayKey) {
      w30[src] += amount;
      days30.add(day);
      if (day >= args.last7FromKey) {
        w7[src] += amount;
        days7.add(day);
      }
      if (src === 'book' || src === 'eco' || src === 'quiz' || src === 'game') {
        const m = perDay.get(day) ?? {};
        m[src] = (m[src] ?? 0) + amount;
        perDay.set(day, m);
      }
    }
  }

  const capDaysLast30 = { book: 0, eco: 0, quiz: 0, game: 0 };
  for (const m of perDay.values()) {
    for (const k of Object.keys(capDaysLast30) as (keyof typeof capDaysLast30)[]) {
      if ((m[k] ?? 0) >= args.caps[k]) capDaysLast30[k]++;
    }
  }
  const sum = (s: SourceTotals) => EARN_SOURCES.reduce((a, k) => a + s[k], 0);
  const complete = rows.length >= ledgerCount && ledgerCount <= cap;
  // Ledger createdAt'e göre en yeniden taranır; bir kaydın gün anahtarı (kitapta gönderim günü) createdAt gününden SONRA
  // olamaz → taranmayan (daha eski createdAt) kayıtlar, en eski taranan kaydın gününden önceki günlere aittir.
  const oldestCreatedDay = oldestCreatedMs === null ? null : dayKey(new Date(oldestCreatedMs));
  const windowComplete = (from: string) => complete || (oldestCreatedDay !== null && oldestCreatedDay < from);
  return {
    coverage: { ledgerCount, scanned: rows.length, complete, cap, oldestDayKey: oldest, newestDayKey: newest },
    earned,
    earnedTotal: sum(earned),
    revoked,
    revokeUnrecovered,
    spent,
    refunded,
    windows: {
      last7: { fromDayKey: args.last7FromKey, earned: w7, earnedTotal: sum(w7), activeDays: days7.size, complete: windowComplete(args.last7FromKey) },
      last30: { fromDayKey: args.last30FromKey, earned: w30, earnedTotal: sum(w30), activeDays: days30.size, complete: windowComplete(args.last30FromKey) },
    },
    capDaysLast30,
    reconciliation: complete
      ? {
          ledgerTotalXp: ledgerTotal,
          profileTotalXp: args.profile.totalXp,
          totalDiff: args.profile.totalXp - ledgerTotal,
          ledgerSpendableXp: ledgerSpendable,
          profileSpendableXp: args.profile.spendableXp,
          spendableDiff: args.profile.spendableXp - ledgerSpendable,
        }
      : null,
  };
}
