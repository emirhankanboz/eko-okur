/**
 * K14 (2026-12-03): kişisel veri İMHA İŞLEM KAYITLARI — `destructionLog/{otomatik}`. Saklama 3 yıl (`retention.ts`
 * `destructionLog`), genel 1 yıllık denetim kuralından AYRI koleksiyon. Kayıt yalnızca işlemin kendisini tanımlar:
 * tarih, veri kategorisi, yöntem, etkilenen kayıt sayısı, işlemi yapan (yetkili yönetici uid'si veya sistem süreci) ve
 * sonuç. Silinen kişisel verinin KENDİSİ, ilgili kişinin uid'si, kullanıcı adı, e-posta veya serbest metin YAZILMAZ.
 * İstemciye kapalıdır (kural eşleşmesi yok → varsayılan red); yalnızca Admin SDK yazar. Aylık imha GÖREVİ ETKİN DEĞİL.
 */
import { FieldValue } from 'firebase-admin/firestore';
import { db } from './firebase';
import { DESTRUCTION_LOG_COLLECTION } from './retention';

export const DESTRUCTION_CATEGORIES = [
  'accountData',
  'adminAuditRedaction',
  'deletedUserDuelHistory',
  'expiredDeletedDuel',
  'sessionRecords',
  'reportRecords',
  'adminAuditRecords',
  'rewardRecords',
  'supportCorrespondence',
  'deliveryData',
] as const;
export type DestructionCategory = (typeof DESTRUCTION_CATEGORIES)[number];
export const DESTRUCTION_METHODS = ['deletion', 'pseudonymisation', 'redaction'] as const;
export type DestructionMethod = (typeof DESTRUCTION_METHODS)[number];
export const DESTRUCTION_RESULTS = ['completed', 'partial', 'deferredLegalHold'] as const;
export type DestructionResult = (typeof DESTRUCTION_RESULTS)[number];

export type DestructionActor = { type: 'admin'; adminUid: string } | { type: 'system'; process: string };

export interface DestructionEntry {
  category: DestructionCategory;
  method: DestructionMethod;
  count: number;
  actor: DestructionActor;
  result: DestructionResult;
}

/** SAF: doğrulanmış imha kaydı belgesi (bilinmeyen kategori/yöntem/sonuç veya negatif sayı reddedilir). */
export function destructionDoc(e: DestructionEntry, at: unknown = FieldValue.serverTimestamp()): Record<string, unknown> {
  if (!DESTRUCTION_CATEGORIES.includes(e.category)) throw new Error('destructionLog: bilinmeyen kategori');
  if (!DESTRUCTION_METHODS.includes(e.method)) throw new Error('destructionLog: bilinmeyen yöntem');
  if (!DESTRUCTION_RESULTS.includes(e.result)) throw new Error('destructionLog: bilinmeyen sonuç');
  if (!Number.isInteger(e.count) || e.count < 0) throw new Error('destructionLog: geçersiz sayı');
  const actor =
    e.actor.type === 'admin'
      ? { type: 'admin', adminUid: String(e.actor.adminUid) }
      : { type: 'system', process: String(e.actor.process).slice(0, 60) };
  return { category: e.category, method: e.method, count: e.count, actor, result: e.result, at };
}

/** İmha kaydı yazar (sayı 0 ise yazmaz). */
export async function recordDestruction(e: DestructionEntry): Promise<void> {
  if (e.count === 0 && e.result === 'completed') return;
  await db.collection(DESTRUCTION_LOG_COLLECTION).add(destructionDoc(e));
}
