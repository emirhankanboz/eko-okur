import { CallableRequest } from 'firebase-functions/v2/https';
import { CLOSED_TEST } from '../config';
import { appError } from './errors';

/**
 * KAPALI TEST erişim kapısı (Aşama 3, 2026-12-04). `config.ts` → `CLOSED_TEST`.
 *
 * - Etkin proje: `GCLOUD_PROJECT`, yoksa `FIREBASE_CONFIG.projectId` (Firebase CLI ikisini de dağıtımda tanımlar).
 * - Proje belirlenemezse kapı AÇIK DEĞİL, KAPALI sayılır (fail-closed): yalnızca `demo-*` ya da bilinen başka bir
 *   proje kimliği kapıyı devre dışı bırakır.
 * - Erişim: ID token'da `tester === true` veya `admin === true` (yönetici işlemleri ayrıca `requireAdmin` ile güncel
 *   Auth talebini doğrular). Talep yalnızca sunucu betiğiyle verilir (`functions/scripts/closed-test.ts`).
 * - Firestore kuralları aynı kapıyı `system/closedTest` belgesiyle uygular (`firestore.rules` → `closedTestOk`).
 */
export function currentProjectId(env: NodeJS.ProcessEnv = process.env): string {
  const direct = (env.GCLOUD_PROJECT ?? '').trim();
  if (direct) return direct;
  try {
    const cfg = JSON.parse(env.FIREBASE_CONFIG ?? '') as { projectId?: unknown };
    if (typeof cfg.projectId === 'string') return cfg.projectId.trim();
  } catch {
    // belirlenemedi
  }
  return '';
}

export function closedTestActive(projectId: string = currentProjectId(), cfg: { enabled: boolean; projectId: string } = CLOSED_TEST): boolean {
  if (!cfg.enabled) return false;
  if (!projectId) return true; // belirsiz → kapalı (fail-closed)
  return projectId === cfg.projectId;
}

export function hasTesterAccess(token: Record<string, unknown> | undefined | null): boolean {
  return token?.tester === true || token?.admin === true;
}

/** Kapalı test etkinse: giriş + tester/admin talebi zorunlu. Etkin değilse hiçbir şey yapmaz. */
export function requireClosedTestAccess(req: Pick<CallableRequest<unknown>, 'auth'>, projectId: string = currentProjectId()): void {
  if (!closedTestActive(projectId)) return;
  if (!req.auth?.uid) throw appError('unauthenticated', 'unauthenticated');
  if (!hasTesterAccess(req.auth.token as unknown as Record<string, unknown>)) throw appError('permission-denied', 'closedTestOnly');
}

// ---------------- Yönetim (yalnızca sunucu betiği: functions/scripts/closed-test.ts) ----------------

/** Firestore kurallarındaki kapı belgesi (`firestore.rules` → closedTestOk). İstemci okuyamaz/yazamaz. */
export const CLOSED_TEST_FLAG_PATH = 'system/closedTest';

type Db = import('firebase-admin/firestore').Firestore;
type Auth = import('firebase-admin/auth').Auth;

/** Mevcut özel talepleri KORUYARAK tester talebini ekler/kaldırır (admin vb. dokunulmaz). */
export function testerClaims(existing: Record<string, unknown> | undefined | null, on: boolean): Record<string, unknown> {
  const next = { ...(existing ?? {}) };
  if (on) next.tester = true;
  else delete next.tester;
  return next;
}

export async function closedTestFlagExists(db: Db): Promise<boolean> {
  return (await db.doc(CLOSED_TEST_FLAG_PATH).get()).exists;
}

/** Kapı belgesini oluşturur (varsa dokunmaz). Kapatma bilerek betikte YOK (genel yayın ayrı karardır). */
export async function enableClosedTestFlag(db: Db, by: string): Promise<'created' | 'exists'> {
  const { FieldValue } = await import('firebase-admin/firestore');
  const ref = db.doc(CLOSED_TEST_FLAG_PATH);
  return db.runTransaction(async (tx) => {
    if ((await tx.get(ref)).exists) return 'exists' as const;
    tx.create(ref, { enabled: true, enabledBy: by, enabledAt: FieldValue.serverTimestamp() });
    return 'created' as const;
  });
}

/** Test katılımcısı ekler/çıkarır. Çıkarmada yenileme token'ları iptal edilir (en geç ~1 saatte erişim biter). */
export async function setTester(auth: Auth, uid: string, on: boolean): Promise<void> {
  const user = await auth.getUser(uid);
  await auth.setCustomUserClaims(uid, testerClaims(user.customClaims, on));
  if (!on) await auth.revokeRefreshTokens(uid);
}

export async function listTesters(auth: Auth): Promise<Array<{ uid: string; email: string | undefined; admin: boolean; disabled: boolean }>> {
  const out: Array<{ uid: string; email: string | undefined; admin: boolean; disabled: boolean }> = [];
  let token: string | undefined;
  do {
    const page = await auth.listUsers(1000, token);
    for (const u of page.users) {
      if (u.customClaims?.tester === true) out.push({ uid: u.uid, email: u.email, admin: u.customClaims?.admin === true, disabled: u.disabled });
    }
    token = page.pageToken;
  } while (token);
  return out;
}
