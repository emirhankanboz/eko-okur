/**
 * Zamanlanmış saklama görevleri ALTYAPISI (2026-12-03) — ETKİN DEĞİL, DAĞITILMAZ.
 *
 *  - `runScheduledRetention(nowMs, projectId)`: (1) silinen kullanıcıların 1 yılı dolan düello kayıtlarını temizler
 *    (`purgeExpiredDeletedDuels` — YALNIZCA izole test projesi + emulator; başka her ortamda hata verir, hiçbir şey silmez),
 *    (2) aylık imha kontrolü: tüm saklama kurallarının SALT OKUNUR raporunu üretir (silme yapmaz). Kontrolün kendisi bir imha
 *    olmadığından `destructionLog`'a yazılmaz; yalnızca (1)'deki gerçek silmeler `purgeExpiredDeletedDuels` tarafından yazılır.
 *  - `scheduledRetentionDefinition()`: Cloud Scheduler tanımı (her ayın 1'i 03:00, Europe/Istanbul). Bu fonksiyon
 *    `src/index.ts`'ten DIŞA AKTARILMAZ → emulator yüklemez, `firebase deploy` oluşturmaz (birim test denetler). Ayrıca
 *    `SCHEDULED_RETENTION_ENABLED = false` iken tanım çağrılsa bile çalıştırma reddedilir.
 * Gerçek ortamda etkinleştirme: hukukçu onaylı süreler + T-6 + ayrı onay; o zaman bayrak açılır, `index.ts`'e dışa aktarım
 * eklenir ve `retentionPurge.ts` izin listesi gerçek proje için ayrı kararla genişletilir.
 */
import { onSchedule } from 'firebase-functions/v2/scheduler';
import { Firestore } from 'firebase-admin/firestore';
import { REGION } from '../config';
import { db } from './firebase';
import { purgeExpiredDeletedDuels } from './retentionPurge';
import { scanRetention, KindReport } from '../../scripts/retention-dry-run';
import type { RetentionKind } from './retention';

/** Zamanlanmış görev bayrağı — KAPALI. */
export const SCHEDULED_RETENTION_ENABLED = false;
/** Aylık çalışma zamanı (yalnızca belgeleme/tanım). */
export const SCHEDULED_RETENTION_CRON = '0 3 1 * *';
export const SCHEDULED_RETENTION_TZ = 'Europe/Istanbul';

export interface ScheduledRetentionResult {
  purged: { sessions: number; cards: number; skippedHold: number };
  review: Record<RetentionKind, KindReport>;
}

/** Görevin gövdesi (yalnızca izole testte çağrılır). */
export async function runScheduledRetention(
  nowMs: number,
  projectId: string | undefined,
  database: Firestore = db,
): Promise<ScheduledRetentionResult> {
  const purged = await purgeExpiredDeletedDuels(nowMs, projectId); // izole dışında hata → hiçbir şey yapılmaz
  const review = await scanRetention(database, nowMs);
  return { purged, review };
}

/** Cloud Scheduler tanımı — `index.ts`'ten dışa aktarılmadıkça OLUŞTURULMAZ. */
export function scheduledRetentionDefinition() {
  return onSchedule({ schedule: SCHEDULED_RETENTION_CRON, timeZone: SCHEDULED_RETENTION_TZ, region: REGION }, async () => {
    if (!SCHEDULED_RETENTION_ENABLED) return; // kapalı: hiçbir şey yapma
    await runScheduledRetention(Date.now(), process.env.GCLOUD_PROJECT);
  });
}
