/**
 * Yönetici Bildirim Merkezi (DECISIONS.md D-22).
 * - Her ödül talebi için TEK bildirim: belge kimliği = talep kimliği (`adminNotifications/{claimId}`).
 * - Bildirim, talebi oluşturan transaction'ın içinde yazılır (talep ↔ bildirim tutarlılığı).
 * - Okundu bilgisi yönetici bazındadır: `readBy.{adminUid} = zaman`. Yalnızca Cloud Functions yazar.
 * - E-posta / SMTP / push yoktur; panel Firestore akışıyla gerçek zamanlı güncellenir.
 */
import { FieldValue } from 'firebase-admin/firestore';
import { db } from './firebase';

export const notifications = () => db.collection('adminNotifications');
export const notificationRef = (claimId: string) => notifications().doc(claimId);

export interface ClaimInfo {
  uid: string | null;
  username: string;
  rewardId: string;
  rewardName: string;
  priceXp: number;
}

export function claimNotification(claimId: string, c: ClaimInfo, createdAt: unknown = FieldValue.serverTimestamp()) {
  return {
    type: 'claim_created',
    claimId,
    uid: c.uid,
    username: c.username,
    rewardId: c.rewardId,
    rewardName: c.rewardName,
    priceXp: c.priceXp,
    claimStatus: 'pending',
    title: 'Yeni ödül talebi',
    body: `@${c.username} · ${c.rewardName} · ${c.priceXp} XP`,
    readBy: {},
    createdAt,
    updatedAt: FieldValue.serverTimestamp(),
  };
}
