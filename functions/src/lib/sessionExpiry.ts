/**
 * Yarım kalmış oyun oturumlarının kapatılması (2026-11-30, Aşama 2 kapanış) — ALTYAPI, canlıda ÇALIŞTIRILMADI.
 *
 * Sorun: başlatılıp hiç gönderilmeyen quiz / Atık Avcısı oturumları sonsuza dek `active` kalır; saklama politikası (T-3) yalnızca
 * terminal (kapanmış) oturumlara süre verdiğinden bunlar hiç silinmez.
 *
 * Kural (sunucu saati, `Date.now()` — Functions/Admin SDK ortamı):
 *  - Yalnızca `status === 'active'` VE `expiresAt + EXPIRY_GRACE_MS < şimdi` olan oturum kapatılır. Geçerlilik süreleri
 *    DEĞİŞMEDİ: quiz 30 dk (`QUIZ.sessionTtlMs`), oyun 10 dk (`GAME.maxSubmitDelayMs`). Pay (5 dk) saat sapmasına karşıdır;
 *    süresi dolmamış/yeni dolmuş oturuma dokunulmaz.
 *  - Terminal durum MEVCUT veri modeliyle aynı: quiz → `submitQuiz`'in süresi dolmuş gönderimde yazdığı `status: 'expired'`
 *    (+ `expiredAt`); oyun → `submitGame`'in yazdığı `status: 'rejected'`, `result: {rejected, reason: 'expired', points: 0,
 *    xpAwarded: 0}` (+ `completedAt`). Ek alan: `expiredBy: 'sweep'`.
 *  - Her oturum KENDİ transaction'ında yeniden okunur ve koşul yeniden denetlenir → eşzamanlı gönderim/kapatma yarışında
 *    Firestore biri bitene kadar diğerini yeniden dener; ikinci işlem kapalı oturumu görür. Kapalı oturumdan XP, sayaç, görev,
 *    rozet KAZANILAMAZ (submitQuiz `quizSessionClosed`, submitGame kayıtlı `expired` sonucunu döner). İdempotent: kapalı oturum
 *    tekrar kapatılmaz. XP geçmişi, kullanıcı istatistikleri, `quizSeen`, başlatma sınırı ve tekrar ödül engellerine DOKUNULMAZ.
 *  - Varsayılan DRY-RUN; yazma yalnızca `apply: true` ile (bugün yalnızca izole testler). Zamanlanmış görev YOK; TTL/saklama alanı
 *    yazımı KAPALI kalır (kapanan oturum, saklama etkinleşirse 30 günlük taslak kurala girer — `lib/retention.ts`).
 *  - Düello oturumları KAPSAM DIŞI (kendi zaman aşımı/sonuçlandırma kuralları değişmedi).
 */
import { FieldValue, Firestore, Timestamp } from 'firebase-admin/firestore';

export const EXPIRY_GRACE_MS = 5 * 60 * 1000;
export const SWEEP_COLLECTIONS = { quiz: 'quizSessions', game: 'gameSessions' } as const;
export type SweepKind = keyof typeof SWEEP_COLLECTIONS;

const ms = (v: unknown): number | null => (v instanceof Timestamp ? v.toMillis() : null);

/** SAF: oturum güvenle kapatılabilir mi? (aktif + geçerlilik + pay geçmiş). `expiresAt` yoksa HAYIR. */
export function isExpiredActiveSession(data: Record<string, unknown> | undefined, nowMs: number): boolean {
  if (!data || data.status !== 'active') return false;
  const exp = ms(data.expiresAt);
  return exp !== null && exp + EXPIRY_GRACE_MS < nowMs;
}

/** Kapatma yamaları — mevcut veri modelindeki terminal durumlarla aynı. */
export function expiryPatch(kind: SweepKind): Record<string, unknown> {
  const ts = FieldValue.serverTimestamp();
  if (kind === 'quiz') return { status: 'expired', expiredAt: ts, expiredBy: 'sweep' };
  return {
    status: 'rejected',
    result: { rejected: true, reason: 'expired', points: 0, xpAwarded: 0 },
    completedAt: ts,
    expiredBy: 'sweep',
  };
}

export interface SweepReport {
  apply: boolean;
  nowMs: number;
  kinds: Record<SweepKind, { scanned: number; active: number; expired: string[]; stillValid: string[]; closed: number }>;
}

/**
 * Tüm aktif oturumları tarar. `apply: false` (varsayılan) → YALNIZCA okur. `apply: true` → süresi dolmuşları tek tek kendi
 * transaction'ında yeniden denetleyerek kapatır.
 */
export async function sweepExpiredSessions(db: Firestore, opts: { apply?: boolean; nowMs?: number } = {}): Promise<SweepReport> {
  const apply = opts.apply === true;
  const nowMs = opts.nowMs ?? Date.now();
  const report: SweepReport = { apply, nowMs, kinds: {} as SweepReport['kinds'] };
  for (const kind of Object.keys(SWEEP_COLLECTIONS) as SweepKind[]) {
    const col = db.collection(SWEEP_COLLECTIONS[kind]);
    const all = await col.get();
    const r = { scanned: all.size, active: 0, expired: [] as string[], stillValid: [] as string[], closed: 0 };
    for (const d of all.docs) {
      if (d.data().status !== 'active') continue;
      r.active++;
      if (!isExpiredActiveSession(d.data(), nowMs)) {
        r.stillValid.push(d.id);
        continue;
      }
      r.expired.push(d.id);
      if (!apply) continue;
      const closed = await db.runTransaction(async (tx) => {
        const fresh = await tx.get(d.ref);
        // Yarış: bu arada gönderildiyse/kapatıldıysa dokunulmaz.
        if (!isExpiredActiveSession(fresh.data(), nowMs)) return false;
        tx.update(d.ref, expiryPatch(kind));
        return true;
      });
      if (closed) r.closed++;
    }
    report.kinds[kind] = r;
  }
  return report;
}
