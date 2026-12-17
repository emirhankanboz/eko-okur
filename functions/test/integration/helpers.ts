/**
 * Emulator entegrasyon testleri için yardımcılar.
 *
 * GÜVENLİ/İZOLE ÇALIŞTIRMA (önerilen — canlı geliştirme oturumunuzu asla etkilemez):
 *   Aşağıdaki ortam değişkenlerinin TAMAMI, canlı oturumdan (firebase.json: 8080/9099/5001/9199,
 *   proje "demo-eko-okur") FARKLI bir izole emulator paketini göstermelidir:
 *     TEST_PROJECT_ID                 (ör. demo-eko-okur-isolated-test)
 *     TEST_AUTH_EMULATOR_HOST         (ör. 127.0.0.1:19099)
 *     TEST_FUNCTIONS_EMULATOR_HOST    (ör. 127.0.0.1)
 *     TEST_FUNCTIONS_EMULATOR_PORT    (ör. 15001)
 *     FIRESTORE_EMULATOR_HOST         (`firebase emulators:exec` bunu otomatik ayarlar)
 *
 * Bu dosya BİLEREK sabit bir varsayılan port/proje kimliğine GERİ DÖNMEZ (fail-closed):
 * yukarıdaki değişkenlerden biri eksikse veya canlı oturumun bilinen port/proje kimliğine
 * işaret ediyorsa, modül yüklenir yüklenmez (hiçbir test çalışmadan) açık bir hata fırlatır.
 */
import { initializeApp as initClient, FirebaseApp } from 'firebase/app';
import { connectAuthEmulator, createUserWithEmailAndPassword, getAuth as clientAuth } from 'firebase/auth';
import { connectFunctionsEmulator, getFunctions, httpsCallable } from 'firebase/functions';
import { initializeApp as initAdmin, getApps } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { getFirestore, Timestamp } from 'firebase-admin/firestore';
import { REGION } from '../../src/config';
import { setAdminRole } from '../../src/lib/adminRoles';
import { safeTestUsername } from './testNames';

/** Canlı geliştirme oturumunun bilinen kimliği (bkz. proje kökü `firebase.json`). Bu testler
 * BUNLARDAN HİÇBİRİNE bağlanmamalıdır — eşleşirse fail-closed olarak durulur. */
const LIVE_PROJECT_ID = 'demo-eko-okur';
const LIVE_PORTS = new Set(['8080', '9099', '5001', '9199', '4000']);

function portOf(hostPort: string, label: string): string {
  const port = hostPort.split(':')[1];
  if (!port) throw new Error(`${label} geçersiz: "${hostPort}" bir "host:port" biçiminde olmalı.`);
  return port;
}

function fail(reason: string): never {
  throw new Error(
    `GÜVENLİ OLMAYAN TEST ÇALIŞTIRMASI ENGELLENDİ (fail-closed): ${reason}\n` +
      'Bu entegrasyon testleri yalnızca izole bir emulator paketine karşı çalıştırılabilir. ' +
      'TEST_PROJECT_ID, TEST_AUTH_EMULATOR_HOST, TEST_FUNCTIONS_EMULATOR_HOST, ' +
      'TEST_FUNCTIONS_EMULATOR_PORT ortam değişkenlerini canlı oturumdan FARKLI bir izole ' +
      'pakete göre ayarlayıp tekrar deneyin. Sabit/varsayılan canlı portlara geri dönülmez.',
  );
}

function requiredEnv(name: string): string {
  const v = process.env[name];
  if (!v || v.trim() === '') fail(`"${name}" ortam değişkeni ayarlanmamış.`);
  return v!.trim();
}

export const PROJECT_ID = requiredEnv('TEST_PROJECT_ID');
if (PROJECT_ID === LIVE_PROJECT_ID) {
  fail(`TEST_PROJECT_ID canlı oturumun proje kimliğiyle ("${LIVE_PROJECT_ID}") aynı olamaz.`);
}
// "demo-" önekli projeler gerçek Firebase kaynaklarına HİÇ ulaşamaz; gerçek proje kimliği
// (ör. your-firebase-project-id) burada kesin olarak reddedilir.
if (!PROJECT_ID.startsWith('demo-')) {
  fail(`TEST_PROJECT_ID "demo-" önekiyle başlamalı (gerçek Firebase projesi olamaz): "${PROJECT_ID}".`);
}

const AUTH_EMULATOR_HOST = requiredEnv('TEST_AUTH_EMULATOR_HOST'); // "host:port"
const FUNCTIONS_EMULATOR_HOST = requiredEnv('TEST_FUNCTIONS_EMULATOR_HOST'); // yalnızca host
const FUNCTIONS_EMULATOR_PORT = requiredEnv('TEST_FUNCTIONS_EMULATOR_PORT'); // yalnızca port
const FIRESTORE_EMULATOR_HOST_ENV = requiredEnv('FIRESTORE_EMULATOR_HOST'); // "host:port"

const authPort = portOf(AUTH_EMULATOR_HOST, 'TEST_AUTH_EMULATOR_HOST');
const firestorePort = portOf(FIRESTORE_EMULATOR_HOST_ENV, 'FIRESTORE_EMULATOR_HOST');
for (const [label, port] of [
  ['TEST_AUTH_EMULATOR_HOST', authPort],
  ['TEST_FUNCTIONS_EMULATOR_PORT', FUNCTIONS_EMULATOR_PORT],
  ['FIRESTORE_EMULATOR_HOST', firestorePort],
] as const) {
  if (LIVE_PORTS.has(port)) fail(`${label} canlı oturumun bilinen bir portuna (${port}) işaret ediyor.`);
}

if (!getApps().length) initAdmin({ projectId: PROJECT_ID });
export const adminDb = getFirestore();
export const adminAuth = getAuth();

let counter = 0;
const uniq = () => `${Date.now().toString(36)}${(counter++).toString(36)}`;

export interface TestUser {
  app: FirebaseApp;
  uid: string;
  username: string;
  call: <T = any>(name: string, data?: unknown) => Promise<T>;
  refreshToken: () => Promise<void>;
}

export async function createTestUser(opts: { register?: boolean } = {}): Promise<TestUser> {
  const id = uniq();
  const app = initClient({ apiKey: 'demo-key', projectId: PROJECT_ID, authDomain: `${PROJECT_ID}.firebaseapp.com` }, `u_${id}`);
  const auth = clientAuth(app);
  connectAuthEmulator(auth, `http://${AUTH_EMULATOR_HOST}`, { disableWarnings: true });
  const fns = getFunctions(app, REGION);
  connectFunctionsEmulator(fns, FUNCTIONS_EMULATOR_HOST, Number(FUNCTIONS_EMULATOR_PORT));
  const cred = await createUserWithEmailAndPassword(auth, `t_${id}@example.com`, 'Test1234!');
  // Kararlı ad: saatten bağımsız, gerçek ad kurallarıyla denetlenmiş (testNames.ts).
  const username = safeTestUsername();
  const call = async <T>(name: string, data?: unknown) => (await httpsCallable(fns, name)(data ?? {})).data as T;
  const user: TestUser = {
    app,
    uid: cred.user.uid,
    username,
    call,
    refreshToken: async () => {
      await cred.user.getIdToken(true);
    },
  };
  if (opts.register !== false) {
    await call('completeRegistration', {
      username,
      displayName: 'Test Kullanıcı',
      kvkkNoticeAcknowledged: true,
      explicitConsent: false,
    });
  }
  return user;
}

export const rid = () => `req_${uniq()}_${Math.random().toString(36).slice(2, 8)}`;

export async function makeMarketEligible(u: TestUser, spendableXp: number) {
  await adminAuth.updateUser(u.uid, { emailVerified: true });
  await adminDb.doc(`users/${u.uid}`).set(
    { createdAt: Timestamp.fromMillis(Date.now() - 10 * 86_400_000), spendableXp },
    { merge: true },
  );
  await u.refreshToken();
}

/** Yönetici yapar — gerçek araçlarla AYNI yol (N-3, 2026-11-30: claim + sunucu kontrollü adminRoles belgesi). */
export async function makeAdmin(u: TestUser) {
  await setAdminRole({ db: adminDb, auth: adminAuth }, u.uid, true, 'test');
  await u.refreshToken();
}

export const userDoc = async (uid: string) => (await adminDb.doc(`users/${uid}`).get()).data()!;

export async function expectCallError(p: Promise<unknown>, code: string) {
  try {
    await p;
  } catch (e) {
    const c = (e as { code?: string }).code ?? '';
    if (c === `functions/${code}`) return;
    throw new Error(`Beklenen hata ${code}, alınan ${c}: ${(e as Error).message}`);
  }
  throw new Error(`Beklenen hata ${code} oluşmadı`);
}

// ---------------- Kitap onay sistemi (2026-11-28) ----------------
let approverUser: TestUser | null = null;
/** Testlerde kitap onaylayan ortak yönetici hesabı (bir kez oluşturulur). */
export async function bookApprover(): Promise<TestUser> {
  if (!approverUser) {
    approverUser = await createTestUser();
    await makeAdmin(approverUser);
  }
  return approverUser;
}

/**
 * Kitap gönderir ve yönetici olarak ONAYLAR. 2026-11-28'den önce `addBook` kitabı doğrudan onaylı ekleyip XP veriyordu;
 * XP/görev/rozet/istatistik kurallarını doğrulayan eski testler aynı davranışı artık gönderim + onay ile sınar.
 * Dönen nesne eski `addBook` sonucunun alanlarını taşır (bookId, xpAwarded, baseXp, capReached, duplicate, eligible, …).
 */
export async function addApprovedBook(u: TestUser, data: Record<string, unknown>) {
  const sub = await u.call<any>('addBook', data);
  const admin = await bookApprover();
  const r = await admin.call<any>('adminReviewBook', { uid: u.uid, bookId: sub.bookId, decision: 'approve' });
  return { ...sub, ...r, capReached: Number(r.xpAwarded ?? 0) < Number(r.baseXp ?? sub.baseXp ?? 0) };
}
