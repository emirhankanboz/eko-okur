/**
 * Scriptler için ortam seçimi.
 *  --emulator : Yerel Firebase Emulator (proje: demo-eko-okur). Gerçek veriye dokunmaz.
 *  --live --project <id> : Canlı Firebase projesi. Kimlik bilgisi için
 *      `gcloud auth application-default login` veya GOOGLE_APPLICATION_CREDENTIALS gerekir.
 */
import { initializeApp } from 'firebase-admin/app';

/** Gerçek Firebase proje kimliği. */
export const LIVE_PROJECT_ID = 'your-firebase-project-id';
const EMULATOR_ENV_VARS = ['FIRESTORE_EMULATOR_HOST', 'FIREBASE_AUTH_EMULATOR_HOST', 'FIREBASE_STORAGE_EMULATOR_HOST'];

export function initScriptEnv(): { mode: 'emulator' | 'live'; projectId: string } {
  const args = process.argv.slice(2);
  const live = args.includes('--live');
  const projectArg = args[args.indexOf('--project') + 1];
  if (live) {
    if (!projectArg || args.indexOf('--project') < 0) {
      console.error('Canlı ortam için --project <firebase-proje-id> belirtmelisin.');
      process.exit(1);
    }
    // Fail-closed: canlı modda emulator değişkeni tanımlıysa Admin SDK sessizce emulator'a
    // yönelir ve ekrana yanlışlıkla "live" yazılırdı — iki ortam karışmasın diye durdurulur.
    const leaked = EMULATOR_ENV_VARS.filter((v) => (process.env[v] ?? '').trim() !== '');
    if (leaked.length) {
      console.error(`Canlı ortam reddedildi: emulator ortam değişkenleri tanımlı (${leaked.join(', ')}). Bu kabukta önce kaldırın.`);
      process.exit(1);
    }
    if (projectArg.startsWith('demo-')) {
      console.error(`Canlı ortam reddedildi: "${projectArg}" bir demo (emulator) proje kimliği.`);
      process.exit(1);
    }
    if (projectArg !== LIVE_PROJECT_ID && !args.includes('--confirm-other-project')) {
      console.error(`Canlı ortam reddedildi: beklenen proje "${LIVE_PROJECT_ID}", verilen "${projectArg}".`);
      process.exit(1);
    }
    initializeApp({ projectId: projectArg });
    return { mode: 'live', projectId: projectArg };
  }
  const projectId = 'demo-eko-okur';
  process.env.FIRESTORE_EMULATOR_HOST ??= '127.0.0.1:8080';
  process.env.FIREBASE_AUTH_EMULATOR_HOST ??= '127.0.0.1:9099';
  process.env.FIREBASE_STORAGE_EMULATOR_HOST ??= '127.0.0.1:9199';
  initializeApp({ projectId });
  return { mode: 'emulator', projectId };
}

export function argValue(name: string): string | undefined {
  const args = process.argv.slice(2);
  const i = args.indexOf(name);
  return i >= 0 ? args[i + 1] : undefined;
}
