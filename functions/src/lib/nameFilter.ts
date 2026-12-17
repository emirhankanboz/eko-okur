/**
 * Basit, yerel uygunsuz ad filtresi (kullanıcı adı ve görünen ad; Türkçe + İngilizce) — 2026-11-28.
 *
 * Harici/ücretli/yapay zekâ servisi KULLANILMAZ. Amaç kaba ve açık ifadeleri engellemek; normal isimleri mümkün olduğunca
 * engellememek ("Işık", "Kamil", "Hancock", "Dickens", "badminton" gibi). Bu nedenle iki liste vardır:
 *  - SUBSTRING_TERMS: uzun ve belirsiz olmayan ifadeler; birleştirilmiş metnin HERHANGİ bir yerinde aranır.
 *  - TOKEN_TERMS: kısa/çok anlamlı ifadeler; YALNIZCA ayrı bir kelime (harf dışı karakterlerle ayrılmış parça) olarak
 *    veya tüm ad olarak eşleşir.
 * Normalleştirme: küçük harf (Türkçe İ/I dahil), Türkçe harflerin ASCII karşılığı, basit karakter oyunları
 * (0→o, 1→i, 3→e, 4→a, 5→s, 7→t, 8→b, @→a, $→s, !→i), ayraçların kaldırılması ve tekrar eden harflerin tekilleştirilmesi.
 * Mevcut hesaplara otomatik işlem YAPILMAZ; filtre yalnızca kayıt ve ad DEĞİŞİKLİĞİNDE çalışır.
 * Liste uygulamadaki kopyayla (`app/lib/core/name_filter.dart`) birebir aynı tutulur (test denetler).
 */
export const SUBSTRING_TERMS: readonly string[] = [
  // Türkçe
  'orospu', 'orosbu', 'siktir', 'sikerim', 'sikeyim', 'yarrak', 'amcik', 'pezevenk', 'kahpe',
  'kaltak', 'yavsak', 'serefsiz', 'fahise', 'dalyarak', 'gavat', 'tasak', 'ananisik', 'ananiskm',
  // İngilizce
  'fuck', 'bitch', 'asshole', 'bastard', 'pussy', 'nigger', 'nigga', 'whore', 'porn', 'hitler', 'motherf',
];

export const TOKEN_TERMS: readonly string[] = [
  // Türkçe
  'sik', 'sikis', 'sikik', 'amk', 'aq', 'pic', 'ibne', 'pust', 'yarak', 'gerizekali', 'salak', 'aptal',
  // İngilizce
  'shit', 'cunt', 'dick', 'cock', 'slut', 'rape', 'sex', 'nazi', 'fag', 'tits',
];

const TR_MAP: Record<string, string> = { ı: 'i', İ: 'i', ş: 's', ğ: 'g', ü: 'u', ö: 'o', ç: 'c', â: 'a', î: 'i', û: 'u' };
const LEET: Record<string, string> = { '0': 'o', '1': 'i', '3': 'e', '4': 'a', '5': 's', '7': 't', '8': 'b', '@': 'a', $: 's', '!': 'i' };

/** Küçük harf + Türkçe harf + karakter oyunu normalleştirmesi (ayraçlar korunur). */
export function normalizeName(input: string): string {
  let s = '';
  for (const ch of input.replace(/I/g, 'ı').replace(/İ/g, 'i').toLowerCase()) s += TR_MAP[ch] ?? LEET[ch] ?? ch;
  return s;
}

const collapse = (s: string) => s.replace(/(.)\1+/g, '$1');

/** Ad uygunsuz bir ifade içeriyor mu? */
export function isInappropriateName(input: string): boolean {
  const norm = normalizeName(input);
  const tokens = norm.split(/[^a-z]+/).filter(Boolean);
  const joined = tokens.join('');
  const variants = new Set([joined, collapse(joined)]);
  for (const v of variants) if (SUBSTRING_TERMS.some((t) => v.includes(t))) return true;
  const tokenSet = new Set([...tokens, ...tokens.map(collapse), joined, collapse(joined)]);
  return TOKEN_TERMS.some((t) => tokenSet.has(t));
}
