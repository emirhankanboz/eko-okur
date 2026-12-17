/**
 * Soru ve ödül belgelerinin YAPISAL geçerliliği — tek kaynak (2026-11-27).
 *
 * Ölçütler `firestore.rules` (hasText, fourOptions, validQuestion, validRewardBase, validRewardText) ve
 * admin paneli (`admin/lib/content_rules.dart`) ile aynıdır. Firebase Console ve Admin SDK kuralları
 * atladığı için sunucu, yarışma/düello havuzuna yalnızca OYNANABİLİR soruları alır; `scripts/audit-content.ts`
 * aynı ölçütlerle salt-okunur rapor üretir. Saf modül (Firebase'e bağımlı değil).
 */
import { QUIZ_CATEGORIES } from '../config';

export type IssueLevel = 'error' | 'warning';
export interface Issue {
  level: IssueLevel;
  code: string;
  field: string;
}

/** Kurallardaki `hasText` ile aynı: string, uzunluk [min, max], en az bir boşluk dışı karakter. */
export function hasText(v: unknown, min: number, max: number): v is string {
  return typeof v === 'string' && v.length >= min && v.length <= max && /\S/.test(v);
}

function optionIssues(o: unknown, field: string, level: IssueLevel): Issue[] {
  if (!Array.isArray(o)) return [{ level, code: 'notList', field }];
  if (o.length !== 4) return [{ level, code: 'notFourOptions', field }];
  const out: Issue[] = [];
  o.forEach((x, i) => {
    if (!hasText(x, 1, 200)) out.push({ level, code: 'invalidOption', field: `${field}[${i}]` });
  });
  return out;
}

/** Oyunu bozan (Türkçe yapı, doğru cevap, kategori) hataların kodları — bunlardan biri varsa soru oynanamaz. */
const PLAY_BLOCKING_FIELDS = ['text', 'options', 'correctIndex', 'category'];

export function questionIssues(q: Record<string, unknown>): Issue[] {
  const out: Issue[] = [];
  if (!hasText(q.text, 5, 500)) out.push({ level: 'error', code: 'invalidText', field: 'text' });
  out.push(...optionIssues(q.options, 'options', 'error'));
  if (!Number.isInteger(q.correctIndex) || (q.correctIndex as number) < 0 || (q.correctIndex as number) > 3)
    out.push({ level: 'error', code: 'invalidCorrectIndex', field: 'correctIndex' });
  if (typeof q.category !== 'string' || !(QUIZ_CATEGORIES as readonly string[]).includes(q.category))
    out.push({ level: 'error', code: 'invalidCategory', field: 'category' });
  if (typeof q.published !== 'boolean') out.push({ level: 'error', code: 'invalidPublished', field: 'published' });
  if (q.explanation !== undefined && q.explanation !== null && !(typeof q.explanation === 'string' && q.explanation.length <= 1000))
    out.push({ level: 'error', code: 'invalidExplanation', field: 'explanation' });
  // İngilizce: hiç yoksa uyarı (eski belge; uygulama Türkçe gösterir), varsa ama bozuksa hata.
  if (q.text_en === undefined && q.options_en === undefined) {
    out.push({ level: 'warning', code: 'missingEnglish', field: 'text_en/options_en' });
  } else {
    if (!hasText(q.text_en, 5, 500)) out.push({ level: 'error', code: 'invalidTextEn', field: 'text_en' });
    out.push(...optionIssues(q.options_en, 'options_en', 'error'));
  }
  return out;
}

/**
 * Soru yarışma/düello havuzuna girebilir mi? Türkçe metin, dört geçerli seçenek, 0–3 doğru cevap indeksi ve
 * istenen kategori şart. İngilizce eksik/bozuksa soru YİNE oynanır (istemci Türkçe gösterir — mevcut davranış).
 */
export function isPlayableQuestion(q: Record<string, unknown>, category: string): boolean {
  if (q.category !== category) return false;
  return !questionIssues(q).some((i) => i.level === 'error' && PLAY_BLOCKING_FIELDS.some((f) => i.field === f || i.field.startsWith(`${f}[`)));
}

export function rewardIssues(r: Record<string, unknown>): Issue[] {
  const out: Issue[] = [];
  if (!hasText(r.name, 1, 80)) out.push({ level: 'error', code: 'invalidName', field: 'name' });
  if (!hasText(r.description, 1, 500)) out.push({ level: 'error', code: 'invalidDescription', field: 'description' });
  if (!Number.isInteger(r.priceXp) || (r.priceXp as number) <= 0 || (r.priceXp as number) > 1_000_000)
    out.push({ level: 'error', code: 'invalidPrice', field: 'priceXp' });
  if (typeof r.active !== 'boolean') out.push({ level: 'error', code: 'invalidActive', field: 'active' });
  if (!(r.stock === null || r.stock === undefined || (Number.isInteger(r.stock) && (r.stock as number) >= 0)))
    out.push({ level: 'error', code: 'invalidStock', field: 'stock' });
  if (!(r.icon === undefined || r.icon === null || (typeof r.icon === 'string' && r.icon.length <= 40)))
    out.push({ level: 'error', code: 'invalidIcon', field: 'icon' });
  if (!(r.order === undefined || Number.isInteger(r.order))) out.push({ level: 'error', code: 'invalidOrder', field: 'order' });
  if (r.name_en === undefined && r.description_en === undefined) {
    out.push({ level: 'warning', code: 'missingEnglish', field: 'name_en/description_en' });
  } else {
    if (!hasText(r.name_en, 1, 80)) out.push({ level: 'error', code: 'invalidNameEn', field: 'name_en' });
    if (!hasText(r.description_en, 1, 500)) out.push({ level: 'error', code: 'invalidDescriptionEn', field: 'description_en' });
  }
  return out;
}

/**
 * Sorgu sonucundaki oynanabilir soru belgeleri (sıra korunur). Elenenler yalnızca belge kimliğiyle
 * sunucu loguna yazılır (içerik/doğru cevap loglanmaz) — yönetici `audit-content` ile ayrıntıyı görür.
 */
export function playablePool<T extends { id: string; data(): Record<string, unknown> }>(docs: T[], category: string, where: string): T[] {
  const ok: T[] = [];
  const skipped: string[] = [];
  for (const d of docs) {
    if (isPlayableQuestion(d.data(), category)) ok.push(d);
    else skipped.push(d.id);
  }
  if (skipped.length) console.warn(`${where}: ${skipped.length} yapısal olarak geçersiz soru havuz dışı bırakıldı`, skipped.slice(0, 20));
  return ok;
}
