/**
 * D3 (2026-11-30): geçici oyun oturumları için Firestore TTL ALTYAPISI — VARSAYILAN KAPALI (docs/TTL_PLAN.md).
 *
 * - Yalnızca `quizSessions` ve `gameSessions` YENİ belgelerine, yapılandırılmışsa `deleteAt` (Timestamp) alanı yazılır.
 *   Mevcut `expiresAt` oyunun geçerlilik süresidir (30 dk / 10 dk) ve TTL için KULLANILMAZ (anlam karışmasın).
 * - Yapılandırma: Functions ortam değişkeni `EKO_SESSION_TTL_DAYS` (tam sayı, MIN..MAX gün). Tanımsız, boş, geçersiz
 *   veya aralık dışı → KAPALI (alan yazılmaz; fail-safe). Bugün hiçbir ortamda tanımlı değildir; saklama süresi hukuki/ürün
 *   kararıyla belirlenecek.
 * - Alan yazılsa bile silme ancak Console/gcloud'da `deleteAt` için TTL POLİTİKASI oluşturulunca başlar (oluşturulmadı).
 * - Mevcut belgelere toplu `deleteAt` YAZILMAZ (geçiş betiği yok); eski oturumlar ayrı kararla ele alınır.
 *
 * Neden güvenli: oturum geçerlilik süresi dolduktan sonra belge yalnızca aynı oturumun tekrar gönderiminde önceki sonucu
 * döndürmeye yarar. Silinmiş oturuma gönderim `quizSessionNotFound`/`gameSessionNotFound` ile reddedilir → XP iki kez
 * verilemez. XP geçmişi (ledger), sınırlar (periods), kitap tekrar koruması (bookKeys) ve tekrar istek önbelleği
 * (requests, kendi expireAt alanı) oturumdan BAĞIMSIZDIR. En kısa süre (1 gün) en uzun oturum geçerliliğinin (30 dk)
 * çok üzerindedir; Firestore TTL silmesi gecikmeli (genellikle ≤24 saat) olduğundan kod süresi dolmuş belgeyi zaten
 * `expiresAt` ile geçersiz sayar.
 *
 * KAPSAM DIŞI (TTL UYGULANMAZ): XP hareketleri, kitap tekrar ekleme engelleri, düello oturumları/geçmişi ve kilitleri,
 * kullanıcı istatistikleri/dönemleri, denetim ve şikâyet kayıtları, ödül talepleri ve bildirimleri, devam eden oyunlar
 * (geçerlilik süresi içindeki oturum hiçbir koşulda silinemez: deleteAt ≥ başlangıç + 1 gün).
 */
import { Timestamp } from 'firebase-admin/firestore';

export const SESSION_TTL_FIELD = 'deleteAt';
export const SESSION_TTL_ENV = 'EKO_SESSION_TTL_DAYS';
export const SESSION_TTL_MIN_DAYS = 1;
export const SESSION_TTL_MAX_DAYS = 3650;
/** TTL alanı yazılabilecek koleksiyonlar (başka koleksiyonda kullanılması birim testle engellenir). */
export const SESSION_TTL_COLLECTIONS = ['quizSessions', 'gameSessions'] as const;

/** Ortam değerinden gün sayısı; geçersizse null (KAPALI). */
export function sessionTtlDays(raw: string | undefined = process.env[SESSION_TTL_ENV]): number | null {
  if (raw === undefined) return null;
  const s = raw.trim();
  if (!/^\d{1,4}$/.test(s)) return null;
  const n = Number(s);
  return n >= SESSION_TTL_MIN_DAYS && n <= SESSION_TTL_MAX_DAYS ? n : null;
}

/** Oturum belgesine eklenecek alan: kapalıyken BOŞ nesne (hiçbir alan yazılmaz). */
export function sessionTtlField(nowMs: number, raw?: string): Record<string, Timestamp> {
  const days = sessionTtlDays(raw === undefined ? process.env[SESSION_TTL_ENV] : raw);
  if (days === null) return {};
  return { [SESSION_TTL_FIELD]: Timestamp.fromMillis(nowMs + days * 86_400_000) };
}
