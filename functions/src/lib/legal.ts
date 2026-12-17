import { oneOf } from './http';

/** Hukuki metin dilleri (onay kaydında hangi dildeki metnin onaylandığı). */
export const LEGAL_TEXT_LANGUAGES = ['tr', 'en'] as const;
export type LegalTextLanguage = (typeof LEGAL_TEXT_LANGUAGES)[number];

/**
 * Onay anında kullanıcıya gösterilen metnin dili. `undefined`: istemci göndermedi (eski uygulama sürümü veya
 * kullanıcı açık rıza kutusuna hiç dokunmadı) → kayda dil YAZILMAZ (bilinmeyen dil uydurulmaz).
 * Aksi hâlde yalnızca 'tr' | 'en'; başka her değer `invalid-argument` (fieldInvalid, alan: textLanguage).
 */
export function parseLegalLanguage(v: unknown): LegalTextLanguage | undefined {
  if (v === undefined || v === null) return undefined;
  return oneOf(v, 'Metin dili', LEGAL_TEXT_LANGUAGES);
}
