import { Transaction } from 'firebase-admin/firestore';
import { userSub } from './firebase';

/**
 * Kullanıcı engelleme kayıtları (2026-11-28). Yalnızca sunucu fonksiyonları yazar/okur (Firestore kuralları DEĞİŞMEDİ:
 * `users/{uid}/blocks` ve `blockedBy` istemci okuma listesinde YOK → istemciye kapalı).
 *  - `users/{engelleyen}/blocks/{engellenen}`   { createdAt }  — engelleyenin listesi
 *  - `users/{engellenen}/blockedBy/{engelleyen}` { createdAt } — ayna kayıt: hesap silmede iki yönlü temizlik için
 *    (koleksiyon grubu sorgusu ve ek indeks gerekmez).
 * Kişisel veri kopyası (ad, kullanıcı adı, avatar) TUTULMAZ; liste gösterilirken herkese açık profilden okunur.
 */
export const blockRef = (blocker: string, blocked: string) => userSub(blocker, 'blocks').doc(blocked);
export const blockedByRef = (blocked: string, blocker: string) => userSub(blocked, 'blockedBy').doc(blocker);

/** İki kullanıcı arasında HERHANGİ bir yönde engel var mı? (transaction içinde; 2 belge okuması) */
export async function isBlockedEitherWay(tx: Transaction, a: string, b: string): Promise<boolean> {
  const [ab, ba] = await tx.getAll(blockRef(a, b), blockRef(b, a));
  return ab.exists || ba.exists;
}
