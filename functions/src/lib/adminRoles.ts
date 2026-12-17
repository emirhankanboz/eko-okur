/**
 * N-3 (2026-11-28): güncel yönetici yetkisinin sunucu kontrollü kaydı `adminRoles/{uid}`.
 *
 * Yönetici yetkisinin TEK doğruluk kaynağı yine Auth custom claim'idir (`admin: true`; `requireAdmin` her çağrıda
 * Auth'taki güncel değeri denetler). `adminRoles/{uid}` bunun Firestore kurallarının okuyabildiği AYNASIDIR: aday kural
 * (`firestore.n3-candidate.rules`) doğrudan Firestore erişiminde token talebine EK OLARAK bu belgenin varlığını ister.
 * Böylece yetkisi kaldırılan yöneticinin hâlâ geçerli eski ID token'ı (≤1 saat) ayrıcalıklı Firestore verisini açamaz.
 *
 * Tutarlılık / yarış koşulları (her iki yön de "yetki VERMEYEN" tarafta kalır):
 *  - Verme: önce claim, sonra belge. Belge yazılamazsa claim var ama belge yok → Firestore yöneticiliği yok (fail-closed),
 *    Functions çalışır; işlem hata döner ve tekrar çağrı tamamlar (idempotent).
 *  - Kaldırma: önce belge SİLİNİR (Firestore erişimi anında kesilir), sonra claim kaldırılır, sonra yenileme token'ları
 *    iptal edilir. Ara adımda hata olursa belge zaten yoktur; tekrar çağrı kalan adımları tamamlar.
 *  - Eşzamanlı verme/kaldırma: kural İKİSİNİ de istediği için olası her ara durum ya tutarlı ya da yetkisizdir; asla
 *    "belge var + claim yok" yöneticilik vermez. `reconcileAdminRoles` (sync-admin-roles betiği) farkları raporlar/düzeltir.
 *
 * Bu modül `firebase.ts`'i İÇE AKTARMAZ (betikler kendi ortamını kurar); bağımlılıklar parametre olarak verilir.
 */
import type { Auth } from 'firebase-admin/auth';
import { FieldValue, type Firestore } from 'firebase-admin/firestore';

export const ADMIN_ROLES = 'adminRoles';

export interface AdminRoleDeps {
  db: Firestore;
  auth: Auth;
}

/** Yönetici yetkisini verir/kaldırır (claim + adminRoles belgesi). `by`: işlemi yapan yönetici uid'i veya 'script'. */
export async function setAdminRole(deps: AdminRoleDeps, uid: string, isAdmin: boolean, by: string): Promise<void> {
  const { db, auth } = deps;
  const ref = db.collection(ADMIN_ROLES).doc(uid);
  if (isAdmin) {
    const user = await auth.getUser(uid);
    await auth.setCustomUserClaims(uid, { ...(user.customClaims ?? {}), admin: true });
    await ref.set({ uid, grantedBy: by, grantedAt: FieldValue.serverTimestamp() });
    return;
  }
  await ref.delete();
  const user = await auth.getUser(uid).catch(() => null);
  if (user) {
    await auth.setCustomUserClaims(uid, { ...(user.customClaims ?? {}), admin: false });
    await auth.revokeRefreshTokens(uid);
  }
}

export interface AdminRoleReport {
  /** Claim'i olan ama belgesi olmayan (aday kural etkinleşince Firestore'da yönetici sayılmayacak) hesaplar. */
  missingDoc: string[];
  /** Belgesi olan ama claim'i olmayan / Auth'ta bulunmayan (artık yönetici olmayan) hesaplar. */
  staleDoc: string[];
  /** Claim + belge tutarlı yöneticiler. */
  ok: string[];
}

/** Auth'taki tüm hesapları ve adminRoles belgelerini karşılaştırır (salt okunur). */
export async function inspectAdminRoles(deps: AdminRoleDeps): Promise<AdminRoleReport> {
  const { db, auth } = deps;
  const claimAdmins = new Set<string>();
  let pageToken: string | undefined;
  do {
    const page = await auth.listUsers(1000, pageToken);
    for (const u of page.users) if (u.customClaims?.admin === true && !u.disabled) claimAdmins.add(u.uid);
    pageToken = page.pageToken;
  } while (pageToken);
  const docs = new Set((await db.collection(ADMIN_ROLES).select().get()).docs.map((d) => d.id));
  const report: AdminRoleReport = { missingDoc: [], staleDoc: [], ok: [] };
  for (const uid of claimAdmins) (docs.has(uid) ? report.ok : report.missingDoc).push(uid);
  for (const uid of docs) if (!claimAdmins.has(uid)) report.staleDoc.push(uid);
  for (const k of Object.keys(report) as (keyof AdminRoleReport)[]) report[k].sort();
  return report;
}

/**
 * Aynayı claim'lere göre düzeltir: eksik belgeleri oluşturur, bayat belgeleri siler. Claim'lere DOKUNMAZ (yetki
 * vermez/almaz). Tekrar çalıştırıldığında değişiklik yapmaz.
 */
export async function reconcileAdminRoles(deps: AdminRoleDeps, by: string): Promise<AdminRoleReport> {
  const report = await inspectAdminRoles(deps);
  const batch = deps.db.batch();
  for (const uid of report.missingDoc) {
    batch.set(deps.db.collection(ADMIN_ROLES).doc(uid), { uid, grantedBy: by, grantedAt: FieldValue.serverTimestamp(), migrated: true });
  }
  for (const uid of report.staleDoc) batch.delete(deps.db.collection(ADMIN_ROLES).doc(uid));
  if (report.missingDoc.length || report.staleDoc.length) await batch.commit();
  return report;
}
