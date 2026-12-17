/**
 * Yarım kalmış quiz / Atık Avcısı oturumları — SALT OKUNUR rapor (2026-11-30). Bu betik HİÇBİR ZAMAN yazmaz: `apply` seçeneği
 * yoktur ve `sweepExpiredSessions` her zaman `apply: false` ile çağrılır (birim test kaynak düzeyinde denetler). Süresi dolmuş
 * oturumların gerçekten kapatılması ayrı kullanıcı onayı gerektirir (canlı emulator / gerçek Firebase).
 *
 *   npm run build && node lib/scripts/expire-sessions-dry-run.js --emulator [--json] [--verbose]
 */
import { getFirestore } from 'firebase-admin/firestore';
import { EXPIRY_GRACE_MS, sweepExpiredSessions } from '../src/lib/sessionExpiry';
import { initScriptEnv } from './env';

async function main() {
  const env = initScriptEnv();
  const r = await sweepExpiredSessions(getFirestore(), { apply: false });
  if (process.argv.includes('--json')) {
    console.log(JSON.stringify({ mode: env.mode, projectId: env.projectId, dryRun: true, ...r }, null, 2));
    return;
  }
  console.log(
    `Yarım oturum DRY-RUN (${env.mode}: ${env.projectId}) — ${new Date(r.nowMs).toISOString()} — pay ${EXPIRY_GRACE_MS / 60000} dk — HİÇBİR ŞEY DEĞİŞMEZ`,
  );
  for (const [kind, k] of Object.entries(r.kinds)) {
    console.log(`  ${kind}: taranan ${k.scanned}, aktif ${k.active}, süresi dolmuş (kapatılabilir) ${k.expired.length}, hâlâ geçerli ${k.stillValid.length}`);
    if (process.argv.includes('--verbose')) {
      for (const id of k.expired) console.log(`    dolmuş   ${id}`);
      for (const id of k.stillValid) console.log(`    geçerli  ${id}`);
    }
  }
}

if (require.main === module) {
  main().catch((e) => {
    console.error(e);
    process.exit(1);
  });
}
