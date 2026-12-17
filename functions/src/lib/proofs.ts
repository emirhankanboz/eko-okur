/**
 * Ödül teslim kanıtları (2026-11-27) — saf yardımcılar (Firebase bağımlılığı YOK; script ve testler de kullanır).
 *
 * Firebase Storage, istemci SDK'sıyla (Firebase API) yüklenen her dosyaya otomatik bir indirme erişim anahtarı
 * (`metadata.firebaseStorageDownloadTokens`) ekler; anahtarlı adres Storage kurallarını ATLAR. Admin SDK (Google Cloud
 * Storage API) ile yazılan dosyalara bu anahtar EKLENMEZ. Bu yüzden kanıtlar artık sunucuda (`adminUploadClaimProof`)
 * yazılır; eski dosyaların anahtarları `scripts/revoke-proof-tokens.ts` ile kaldırılır.
 */

export const PROOF_PREFIX = 'claimProofs/';
export const PROOF_MAX_BYTES = 5 * 1024 * 1024;
export const DOWNLOAD_TOKEN_KEY = 'firebaseStorageDownloadTokens';

/** İzinli kanıt türleri → dosya uzantısı. Panel de yalnızca jpg/jpeg/png/pdf seçtirir. */
export const PROOF_TYPES: Readonly<Record<string, string>> = {
  'image/png': 'png',
  'image/jpeg': 'jpg',
  'application/pdf': 'pdf',
};

/** Dosya imzası (magic bytes) beyan edilen türle uyuşuyor mu? (uzantı/tür sahteciliğine karşı) */
export function matchesSignature(contentType: string, b: Uint8Array): boolean {
  const starts = (sig: number[]) => sig.every((v, i) => b[i] === v);
  if (contentType === 'image/png') return starts([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);
  if (contentType === 'image/jpeg') return starts([0xff, 0xd8, 0xff]);
  if (contentType === 'application/pdf') return starts([0x25, 0x50, 0x44, 0x46, 0x2d]); // %PDF-
  return false;
}

/** Sunucunun ürettiği kanıt yolu: claimProofs/<talep>/<zaman damgası>.<uzantı> */
export function proofPathFor(claimId: string, contentType: string, nowMs: number): string {
  return `${PROOF_PREFIX}${claimId}/${nowMs}.${PROOF_TYPES[contentType]}`;
}

/** Bir dosyanın özel meta verisinde indirme anahtarı var mı? (Anahtar DEĞERİ hiçbir yerde döndürülmez/loglanmaz.) */
export function hasDownloadToken(customMetadata: Record<string, unknown> | undefined | null): boolean {
  const v = customMetadata?.[DOWNLOAD_TOKEN_KEY];
  return typeof v === 'string' && v.trim() !== '';
}
