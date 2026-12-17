/**
 * K4 (2026-12-03): callable ERİŞİM SINIFLARI ve sunucu tarafı kullanım koşulu zorunluluğu.
 *
 * Her callable bu dört sarmalayıcıdan BİRİYLE tanımlanmak ZORUNDADIR (`lib/http.ts` düz `callable` dışa açmaz; birim test
 * `test/unit/terms-gate.test.ts` tüm dışa aktarılan fonksiyonların sınıfını denetler → yeni fonksiyon denetim dışında
 * kalamaz):
 *  - `userCallable`         : NORMAL kullanıcı işlemleri. Koşullar yürürlükteyse ve kullanıcı son esaslı sürümü kabul
 *                             etmediyse `failed-precondition / termsRequired` (eski istemci ve doğrudan çağrı dahil).
 *  - `rightsCallable`       : koşulları kabul etmeyen kullanıcının da kullanabileceği TEMEL HAKLAR: hesap silme, açık
 *                             rızayı geri çekme (`updateConsent` yalnızca geri çekmeye izin verir), hukuki metinleri
 *                             kabul etme. (Metinleri okuma, destek, itiraz ve çıkış istemci tarafıdır; sunucu çağrısı yok.)
 *  - `registrationCallable` : kayıt akışı (kullanıcı adı denetimi, kaydı tamamlama — koşullar burada kabul edilir).
 *  - `adminCallable`        : yönetici işlemleri (`requireAdmin`); koşul denetimine TABİ DEĞİL (kullanıcı adına işlem
 *                             değildir; bekleyen ödül talepleri vb. yönetici tarafından işlenmeye devam eder).
 * Kimlik doğrulama, e-posta doğrulama ve şifre sıfırlama Firebase Authentication istemci akışlarıdır; callable değildir,
 * bu denetimden etkilenmez.
 *
 * Maliyet: koşullar yürürlükte DEĞİLKEN (bugün) ek okuma YOKTUR. Yürürlükteyken her `userCallable` çağrısı 1 ek belge okuması
 * (`users/{uid}`) yapar; işlem kendi transaction'ında aynı belgeyi ayrıca okur (transaction içi okumaya müdahale
 * edilmedi — 50+ işlemde transaction'ı değiştirmek daha riskli). İstemci önbelleği veya doğrulanmamış token talebi
 * KULLANILMAZ.
 *
 * Yarış koşulu: denetim, işlemin transaction'ından ÖNCE yapılır. Kullanıcının kabul durumu yalnızca İLERİ gider (kabul
 * geri alınamaz) ve zorunlu eşik yalnızca dağıtımla değişir; bu nedenle aradaki pencere kabul edilmemiş bir kullanıcıya
 * normal işlem açamaz (en kötü durumda dağıtım anındaki tek bir çağrı eski eşikle değerlendirilir). Hesap silme ve
 * eş zamanlı işlem güvenliği değişmez (silme `rightsCallable`; işlemler kendi `accountDeletion` denetimlerini korur).
 */
import type { CallableRequest } from 'firebase-functions/v2/https';
import { appError } from './errors';
import { db } from './firebase';
import { callableWithAccess } from './http';
import { effectiveLegalRegistry, termsAccepted } from './legalVersions';

export type CallableAccess = 'user' | 'rights' | 'registration' | 'admin';

/** Kullanıcı son esaslı koşul sürümünü kabul etmiş mi? (koşullar yürürlükte değilse okuma YAPMAZ) */
export async function requireCurrentTerms(uid: string | undefined): Promise<void> {
  if (!uid) return; // kimliksiz çağrı: işlemin kendisi `unauthenticated` verir
  const reg = await effectiveLegalRegistry();
  if (!reg.terms) return;
  const u = await db.collection('users').doc(uid).get();
  if (!u.exists) return; // kayıt tamamlanmamış: işlem `profileNotFound` ile kendisi reddeder
  if (!termsAccepted(u.data()!.consents, reg))
    throw appError('failed-precondition', 'termsRequired', undefined, { termsRequired: true });
}

/** Koşulları kabul etmemiş kullanıcı yalnızca açık rızayı GERİ ÇEKEBİLİR (yeni rıza veremez). */
export async function termsPendingFor(uid: string): Promise<boolean> {
  const reg = await effectiveLegalRegistry();
  if (!reg.terms) return false;
  const u = await db.collection('users').doc(uid).get();
  return u.exists && !termsAccepted(u.data()!.consents, reg);
}

type Handler<T, R> = (req: CallableRequest<T>) => Promise<R>;

export function userCallable<T = Record<string, unknown>, R = unknown>(handler: Handler<T, R>) {
  return callableWithAccess<T, R>('user', handler, (req) => requireCurrentTerms(req.auth?.uid));
}
export function rightsCallable<T = Record<string, unknown>, R = unknown>(handler: Handler<T, R>) {
  return callableWithAccess<T, R>('rights', handler);
}
export function registrationCallable<T = Record<string, unknown>, R = unknown>(handler: Handler<T, R>) {
  return callableWithAccess<T, R>('registration', handler);
}
export function adminCallable<T = Record<string, unknown>, R = unknown>(handler: Handler<T, R>) {
  return callableWithAccess<T, R>('admin', handler);
}
