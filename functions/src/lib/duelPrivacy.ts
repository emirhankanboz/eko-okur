/** Düello veri azaltma — saf yardımcılar (Firebase bağımlılığı YOK; scripts/privacy-cleanup.ts de kullanır). */
import type { DuelLeg } from './rules';

/** Silinen kullanıcının yerine geçen rastgele takma kimliğin öneki. */
export const DELETED_PREFIX = 'deleted_';

/**
 * Silinen tarafın bölümünde YALNIZCA bunlar tutulur (2026-11-27 veri azaltma): durum, puan, süre, bitiş nedeni,
 * cevap sayısı. Cevap listesi ve başlama zamanı kaldırılır. Rakibin bölümü, sonuç (result) ve sorular aynen kalır.
 * Kalan veri TAM ANONİM DEĞİLDİR (rakip kiminle ne zaman oynadığını kendi bilgisiyle ilişkilendirebilir).
 */
export type ReducedDuelLeg = Pick<DuelLeg, 'status' | 'score' | 'timeMs' | 'finishReason' | 'answeredCount'>;
export const REDUCED_LEG_KEYS = ['status', 'score', 'timeMs', 'finishReason', 'answeredCount'] as const;

export function reduceLeg(leg: DuelLeg | ReducedDuelLeg): ReducedDuelLeg {
  return {
    status: leg.status,
    score: leg.score,
    timeMs: leg.timeMs ?? null,
    finishReason: leg.finishReason ?? null,
    answeredCount: leg.answeredCount,
  };
}

/** Bölüm zaten sadeleştirilmiş mi (fazladan alan yok)? */
export function isReducedLeg(leg: Record<string, unknown>): boolean {
  return Object.keys(leg).every((k) => (REDUCED_LEG_KEYS as readonly string[]).includes(k));
}

/**
 * Önceden kimliği arındırılmış ama bölümü henüz sadeleştirilmemiş oturum (bu değişiklikten önceki silmeler):
 * `deleted_` önekli her bölüm sadeleştirilir; başka hiçbir alan değişmez. Değişiklik yoksa null (idempotent).
 */
export function reduceDeletedLegs<T extends { legs: Record<string, DuelLeg | ReducedDuelLeg> }>(d: T): T | null {
  let changed = false;
  const legs: Record<string, DuelLeg | ReducedDuelLeg> = {};
  for (const [k, leg] of Object.entries(d.legs)) {
    if (k.startsWith(DELETED_PREFIX) && !isReducedLeg(leg as unknown as Record<string, unknown>)) {
      legs[k] = reduceLeg(leg);
      changed = true;
    } else legs[k] = leg;
  }
  return changed ? { ...d, legs } : null;
}

