/**
 * N-3 (2026-11-28): adminRoles/{uid} aynasını Auth custom claim'lerine göre denetler / eşitler.
 *
 *   npm run build
 *   node lib/scripts/sync-admin-roles.js --emulator                  → DRY-RUN (varsayılan; HİÇBİR ŞEY yazmaz)
 *   node lib/scripts/sync-admin-roles.js --emulator --apply          → YALNIZCA ayrı kullanıcı onayıyla
 *   node lib/scripts/sync-admin-roles.js --live --project your-firebase-project-id [--apply]   (canlı; ayrı onay)
 *
 * Aday kural (firestore.n3-candidate.rules) etkinleştirilmeden ÖNCE `--apply` çalıştırılmalı ve ikinci dry-run
 * "eksik 0 / bayat 0" göstermelidir; aksi hâlde mevcut yönetici(ler) doğrudan Firestore erişimini (panelde sorular,
 * ödüller, talepler, denetim kayıtları) kaybeder. Claim'lere DOKUNMAZ: kimseye yetki vermez/almaz. Kimlikler maskelidir.
 * Etkinleştirme sonrası da her yönetici işleminden sonra dry-run ile "eksik 0" doğrulanabilir.
 */
import { getAuth } from 'firebase-admin/auth';
import { getFirestore } from 'firebase-admin/firestore';
import { inspectAdminRoles, reconcileAdminRoles } from '../src/lib/adminRoles';
import { initScriptEnv } from './env';

const mask = (uid: string) => uid.slice(0, 6) + '…';

async function main() {
  const env = initScriptEnv();
  const apply = process.argv.includes('--apply');
  const deps = { db: getFirestore(), auth: getAuth() };
  console.log(`Ortam: ${env.mode} (${env.projectId}) · Mod: ${apply ? 'UYGULA' : 'DRY-RUN (yazma yok)'}`);
  const before = await inspectAdminRoles(deps);
  console.log(`Tutarlı yönetici: ${before.ok.length} [${before.ok.map(mask).join(', ')}]`);
  console.log(`Eksik adminRoles belgesi (claim var): ${before.missingDoc.length} [${before.missingDoc.map(mask).join(', ')}]`);
  console.log(`Bayat adminRoles belgesi (claim yok): ${before.staleDoc.length} [${before.staleDoc.map(mask).join(', ')}]`);
  if (!apply) {
    console.log('DRY-RUN: değişiklik yapılmadı. Uygulamak için --apply (ayrı onayla).');
    return;
  }
  await reconcileAdminRoles(deps, 'sync-admin-roles');
  const after = await inspectAdminRoles(deps);
  console.log(`Sonrası → tutarlı ${after.ok.length}, eksik ${after.missingDoc.length}, bayat ${after.staleDoc.length}`);
  if (after.missingDoc.length || after.staleDoc.length) process.exitCode = 2;
}

main().then(
  () => process.exit(process.exitCode ?? 0),
  (e) => {
    console.error(e);
    process.exit(1);
  },
);
