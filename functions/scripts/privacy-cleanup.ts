/**
 * Gizlilik veri azaltma geçişi (2026-11-27). VARSAYILAN: DRY-RUN — hiçbir belge değiştirilmez; yalnızca rapor.
 * Yazma YALNIZCA açık `--apply` parametresiyle yapılır. Tekrar çalıştırılabilir ve idempotenttir (ikinci
 * çalıştırma 0 değişiklik bulur). Başka hiçbir alana dokunmaz.
 *
 * Görevler (`--task profileFields|duelLegs|all`, varsayılan all):
 *  - profileFields: `publicProfiles/*` belgelerinden YALNIZCA `createdAt`, `updatedAt`, `streakDay` silinir
 *    (alan bazında `FieldValue.delete()`; diğer alanlar ve özel `users/*` kayıtları aynen kalır).
 *  - duelLegs: `participantDeleted == true` düello oturumlarında `deleted_` önekli bölümler sadeleştirilir
 *    (cevap listesi ve başlama zamanı kaldırılır; yalnızca `legs.<takma kimlik>` yolu yazılır).
 *
 *   npm run build && node lib/scripts/privacy-cleanup.js --emulator              (dry-run)
 *   node lib/scripts/privacy-cleanup.js --emulator --apply                      (YALNIZCA ayrı onayla)
 *   --task profileFields   --verbose (belge yollarını da yazar)   --json
 * Kalıcı emulator / canlı ortamda --apply ayrı kullanıcı onayı gerektirir (PROJECT_HANDOFF.md §0.3.9).
 */
import { FieldValue, type Firestore } from 'firebase-admin/firestore';
import { DELETED_PREFIX, reduceDeletedLegs, ReducedDuelLeg } from '../src/lib/duelPrivacy';
import { REMOVED_PUBLIC_PROFILE_FIELDS } from '../src/lib/publicProfile';
import type { DuelLeg } from '../src/lib/rules';

export type CleanupTask = 'profileFields' | 'duelLegs';
export interface CleanupChange {
  path: string;
  /** Silinecek alanlar (profileFields) veya sadeleştirilecek bölüm anahtarları (duelLegs). */
  fields: string[];
}
export interface CleanupReport {
  apply: boolean;
  scanned: Record<CleanupTask, number>;
  changes: Record<CleanupTask, CleanupChange[]>;
  written: number;
}

/** Saf: bir herkese açık profilde silinecek alanlar. */
export function profileFieldsToRemove(data: Record<string, unknown>): string[] {
  return REMOVED_PUBLIC_PROFILE_FIELDS.filter((f) => f in data);
}

/** Saf: bir düello oturumunda sadeleştirilecek `deleted_` bölüm anahtarları ve yeni değerleri. */
export function duelLegsToReduce(data: Record<string, unknown>): Record<string, ReducedDuelLeg> {
  const legs = data.legs as Record<string, DuelLeg> | undefined;
  if (!legs || typeof legs !== 'object') return {};
  const reduced = reduceDeletedLegs({ legs });
  if (!reduced) return {};
  const out: Record<string, ReducedDuelLeg> = {};
  for (const [k, v] of Object.entries(reduced.legs)) {
    if (k.startsWith(DELETED_PREFIX) && JSON.stringify(v) !== JSON.stringify(legs[k])) out[k] = v as ReducedDuelLeg;
  }
  return out;
}

export async function runPrivacyCleanup(
  db: Firestore,
  opts: { apply: boolean; tasks?: CleanupTask[] },
): Promise<CleanupReport> {
  const tasks = opts.tasks ?? ['profileFields', 'duelLegs'];
  const report: CleanupReport = {
    apply: opts.apply,
    scanned: { profileFields: 0, duelLegs: 0 },
    changes: { profileFields: [], duelLegs: [] },
    written: 0,
  };
  const writes: { ref: FirebaseFirestore.DocumentReference; patch: Record<string, unknown> }[] = [];

  if (tasks.includes('profileFields')) {
    const snap = await db.collection('publicProfiles').get();
    report.scanned.profileFields = snap.size;
    for (const d of snap.docs) {
      const fields = profileFieldsToRemove(d.data());
      if (!fields.length) continue;
      report.changes.profileFields.push({ path: d.ref.path, fields });
      writes.push({ ref: d.ref, patch: Object.fromEntries(fields.map((f) => [f, FieldValue.delete()])) });
    }
  }
  if (tasks.includes('duelLegs')) {
    const snap = await db.collection('duelSessions').where('participantDeleted', '==', true).get();
    report.scanned.duelLegs = snap.size;
    for (const d of snap.docs) {
      const legs = duelLegsToReduce(d.data());
      const keys = Object.keys(legs);
      if (!keys.length) continue;
      report.changes.duelLegs.push({ path: d.ref.path, fields: keys });
      writes.push({ ref: d.ref, patch: Object.fromEntries(keys.map((k) => [`legs.${k}`, legs[k]])) });
    }
  }

  if (opts.apply) {
    for (let i = 0; i < writes.length; i += 400) {
      const batch = db.batch();
      for (const w of writes.slice(i, i + 400)) batch.update(w.ref, w.patch);
      await batch.commit();
      report.written += Math.min(400, writes.length - i);
    }
  }
  return report;
}

async function main() {
  const { initScriptEnv, argValue } = await import('./env');
  const { getFirestore } = await import('firebase-admin/firestore');
  const env = initScriptEnv();
  const apply = process.argv.includes('--apply');
  const t = argValue('--task') ?? 'all';
  if (!['all', 'profileFields', 'duelLegs'].includes(t)) {
    console.error(`Geçersiz --task: ${t}`);
    process.exit(1);
  }
  const tasks: CleanupTask[] = t === 'all' ? ['profileFields', 'duelLegs'] : [t as CleanupTask];
  const report = await runPrivacyCleanup(getFirestore(), { apply, tasks });
  if (process.argv.includes('--json')) {
    console.log(JSON.stringify({ env, ...report }, null, 1));
    return;
  }
  console.log(`Ortam: ${env.mode} (${env.projectId}) — ${apply ? 'UYGULAMA (--apply)' : 'DRY-RUN (hiçbir belge değiştirilmedi)'}`);
  for (const task of tasks) {
    console.log(`${task}: taranan ${report.scanned[task]}, değişecek ${report.changes[task].length}`);
    if (process.argv.includes('--verbose'))
      for (const c of report.changes[task]) console.log(`  ${c.path}: ${c.fields.join(', ')}`);
  }
  if (apply) console.log(`Yazılan belge: ${report.written}`);
}

if (require.main === module) {
  main().catch((e) => {
    console.error(e);
    process.exit(1);
  });
}
