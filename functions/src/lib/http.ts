import { CallableRequest, HttpsError, onCall } from 'firebase-functions/v2/https';
import { logger } from 'firebase-functions';
import { REGION } from '../config';
import { getAuth } from 'firebase-admin/auth';
import { appError, fieldError } from './errors';
import { requireClosedTestAccess } from './closedTest';

export { HttpsError };

/**
 * Tüm callable fonksiyonlar için ortak sarmalayıcı: bölge, beklenmeyen hata maskeleme. K4 (2026-12-03): doğrudan
 * KULLANILMAZ — her fonksiyon `lib/access.ts`'teki erişim sınıfı sarmalayıcılarından biriyle tanımlanır ([access] yalnızca
 * belgeleme/denetim içindir; [guard] işlemden önce çalışan denetimdir, ör. kullanım koşulu kabulü).
 */
/**
 * Firebase App Check (2026-12-05) — ZORUNLULUK VARSAYILAN KAPALI. Yalnızca dağıtım ortamında `APP_CHECK_ENFORCE=true`
 * (functions/.env.<proje>) verilirse callable'lar geçersiz/eksik App Check token'ı olan istekleri reddeder (resmî
 * `enforceAppCheck` seçeneği). Emulator'da ASLA zorunlu değildir. Kapalıyken istekler aynen işlenir; yalnızca izleme için
 * token durumu (verified/missing) kişisel veri içermeden loglanır. Kimlik/yetki/kapalı test kontrollerinin YERİNE GEÇMEZ.
 */
export function appCheckEnforced(env: NodeJS.ProcessEnv = process.env): boolean {
  return env.APP_CHECK_ENFORCE === 'true' && env.FUNCTIONS_EMULATOR !== 'true';
}

/** İzleme kaydı: yalnızca token durumu (uid, e-posta, veri YOK). */
export function appCheckStatus(req: Pick<CallableRequest<unknown>, 'app'>): 'verified' | 'missing' {
  return req.app?.appId ? 'verified' : 'missing';
}

export function callableWithAccess<T = Record<string, unknown>, R = unknown>(
  access: 'user' | 'rights' | 'registration' | 'admin',
  handler: (req: CallableRequest<T>) => Promise<R>,
  guard?: (req: CallableRequest<T>) => Promise<void>,
) {
  void access;
  return onCall<T>({ region: REGION, cors: true, maxInstances: 10, enforceAppCheck: appCheckEnforced() }, async (req) => {
    logger.info('appCheck', { appCheck: appCheckStatus(req) });
    try {
      // KAPALI TEST (2026-12-04): gerçek projede yalnızca tester/admin talepli hesaplar (emulator etkilenmez).
      requireClosedTestAccess(req);
      if (guard) await guard(req);
      return await handler(req);
    } catch (e) {
      if (e instanceof HttpsError) throw e;
      console.error('Beklenmeyen hata', safeErrorSummary(e));
      throw appError('internal', 'internal');
    }
  });
}

export function requireAuth(req: CallableRequest<unknown>): string {
  if (!req.auth?.uid) throw appError('unauthenticated', 'unauthenticated');
  return req.auth.uid;
}

/**
 * Yönetici yetkisi (D4, 2026-11-28): token'daki `admin` talebi GEREKLİ ama YETERLİ DEĞİL — yetkisi kaldırılmış bir
 * yöneticinin eski ID token'ı (≤1 saat) yeni ayrıcalıklı sunucu işlemlerinde kullanılamasın diye her çağrıda Auth'taki
 * GÜNCEL özel talep de doğrulanır (`getUser`; Firestore okuması değildir, Auth Admin API çağrısıdır). Ayrıca
 * `adminSetRole` yetki kaldırırken yenileme token'larını iptal eder. İstemciden gelen rol/uid'ye güvenilmez.
 */
export async function requireAdmin(req: CallableRequest<unknown>): Promise<string> {
  const uid = requireAuth(req);
  if (req.auth?.token?.admin !== true) throw appError('permission-denied', 'adminRequired');
  const current = await getAuth().getUser(uid).catch(() => null);
  if (current?.disabled || current?.customClaims?.admin !== true) throw appError('permission-denied', 'adminRequired');
  return uid;
}

/**
 * Beklenmeyen hata için güvenli log özeti (D4): istisna nesnesinin tamamı (belge verisi, istek gövdesi, token,
 * e-posta içerebilir) LOGLANMAZ; yalnızca tür, kod ve maskelenmiş kısa mesaj + yığının ilk satırları.
 */
export function safeErrorSummary(e: unknown): Record<string, unknown> {
  const err = e as { name?: unknown; code?: unknown; message?: unknown; stack?: unknown };
  const mask = (x: string) =>
    x
      .replace(/[\w.+-]+@[\w-]+\.[\w.]+/g, '<email>')
      .replace(/Bearer\s+[\w.-]+/gi, 'Bearer <token>')
      .replace(/eyJ[\w-]+\.[\w-]+\.[\w-]+/g, '<jwt>')
      .replace(/https?:\/\/\S+/g, '<url>')
      .replace(/[A-Za-z0-9]{20,}/g, (m) => m.slice(0, 4) + '…');
  return {
    name: typeof err?.name === 'string' ? err.name : typeof e,
    code: typeof err?.code === 'string' || typeof err?.code === 'number' ? err.code : undefined,
    message: typeof err?.message === 'string' ? mask(err.message).slice(0, 200) : undefined,
    stack: typeof err?.stack === 'string' ? mask(err.stack.split(/\r?\n/).slice(1, 4).join(' | ')).slice(0, 300) : undefined,
  };
}

// ---------------- Doğrulama yardımcıları ----------------

export function obj(data: unknown): Record<string, unknown> {
  if (data == null || typeof data !== 'object' || Array.isArray(data)) throw appError('invalid-argument', 'invalidRequest');
  return data as Record<string, unknown>;
}

export function str(v: unknown, label: string, min: number, max: number): string {
  if (typeof v !== 'string') throw fieldError('fieldRequired', label);
  const s = v.trim();
  if (s.length < min) throw fieldError('fieldTooShort', label, { min });
  if (s.length > max) throw fieldError('fieldTooLong', label, { max });
  return s;
}

export function int(v: unknown, label: string, min: number, max: number): number {
  if (typeof v !== 'number' || !Number.isInteger(v)) throw fieldError('fieldNotInteger', label);
  if (v < min || v > max) throw fieldError('fieldOutOfRange', label, { min, max });
  return v;
}

export function num(v: unknown, label: string, min: number, max: number): number {
  if (typeof v !== 'number' || !Number.isFinite(v)) throw fieldError('fieldNotNumber', label);
  if (v < min || v > max) throw fieldError('fieldOutOfRange', label, { min, max });
  return v;
}

export function oneOf<T extends string>(v: unknown, label: string, allowed: readonly T[]): T {
  if (typeof v !== 'string' || !allowed.includes(v as T)) throw fieldError('fieldInvalid', label);
  return v as T;
}

export function bool(v: unknown, label: string): boolean {
  if (typeof v !== 'boolean') throw fieldError('fieldRequired', label);
  return v;
}

/** İstemcinin ürettiği tekrar-önleme anahtarı (UUID benzeri). */
export function requestId(v: unknown): string {
  if (typeof v !== 'string' || !/^[A-Za-z0-9_-]{8,64}$/.test(v)) throw appError('invalid-argument', 'invalidRequestId');
  return v;
}
