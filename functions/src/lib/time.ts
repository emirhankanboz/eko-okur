import { TIME_ZONE } from '../config';

/** Europe/Istanbul yerel tarih bileşenleri. */
export interface LocalDate {
  year: number;
  month: number; // 1-12
  day: number;
}

const fmt = new Intl.DateTimeFormat('en-CA', {
  timeZone: TIME_ZONE,
  year: 'numeric',
  month: '2-digit',
  day: '2-digit',
});

export function localDate(now: Date): LocalDate {
  const parts = fmt.formatToParts(now);
  const get = (t: string) => Number(parts.find((p) => p.type === t)!.value);
  return { year: get('year'), month: get('month'), day: get('day') };
}

const pad = (n: number, w = 2) => String(n).padStart(w, '0');

/** "2026-11-11" biçiminde gün anahtarı (Türkiye saatine göre). */
export function dayKey(now: Date): string {
  const d = localDate(now);
  return `${d.year}-${pad(d.month)}-${pad(d.day)}`;
}

/** Yerel tarihi UTC gece yarısı Date'ine çevirir (yalnızca takvim aritmetiği için). */
function asUtcDate(d: LocalDate): Date {
  return new Date(Date.UTC(d.year, d.month - 1, d.day));
}

/** ISO-8601 hafta anahtarı, pazartesi başlangıçlı: "2026-W46". */
export function weekKey(now: Date): string {
  const d = asUtcDate(localDate(now));
  const dow = d.getUTCDay() || 7; // pazartesi=1 ... pazar=7
  d.setUTCDate(d.getUTCDate() + 4 - dow); // haftanın perşembesi
  const isoYear = d.getUTCFullYear();
  const yearStart = new Date(Date.UTC(isoYear, 0, 1));
  const week = Math.ceil(((d.getTime() - yearStart.getTime()) / 86_400_000 + 1) / 7);
  return `${isoYear}-W${pad(week)}`;
}

/** Bir önceki günün anahtarı. */
export function previousDayKey(key: string): string {
  const [y, m, d] = key.split('-').map(Number);
  const dt = new Date(Date.UTC(y, m - 1, d));
  dt.setUTCDate(dt.getUTCDate() - 1);
  return `${dt.getUTCFullYear()}-${pad(dt.getUTCMonth() + 1)}-${pad(dt.getUTCDate())}`;
}

export interface Periods {
  dayKey: string;
  weekKey: string;
}

export function periods(now: Date): Periods {
  return { dayKey: dayKey(now), weekKey: weekKey(now) };
}

/** "2026-11-28" gün anahtarının ISO hafta anahtarı ("2026-W48"). Geçersiz anahtarda null. */
export function weekKeyOfDay(day: unknown): string | null {
  if (typeof day !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(day)) return null;
  const [y, m, d] = day.split('-').map(Number);
  // Gün anahtarı zaten Türkiye takvim günüdür; o günün öğlesi (UTC 09:00) yerel tarihte aynı gündür.
  return weekKey(new Date(Date.UTC(y, m - 1, d, 9)));
}

/** Gün anahtarının ("2026-11-28") o günün Türkiye öğlesine denk gelen anı; geçersizde null. Dönem hesabı içindir. */
export function dateOfDayKey(day: unknown): Date | null {
  if (typeof day !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(day)) return null;
  const [y, m, d] = day.split('-').map(Number);
  return new Date(Date.UTC(y, m - 1, d, 9));
}
