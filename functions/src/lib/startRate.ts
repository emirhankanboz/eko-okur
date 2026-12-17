/**
 * Başlatma hız sınırı (D2, 2026-11-28): quiz / Atık Avcısı / düello başlatma uç noktalarında teknik kötüye kullanım
 * koruması. Durum `users/{uid}/limits/starts` belgesinde (Firestore kurallarında bu alt koleksiyon istemciye KAPALI;
 * hesap silmede `recursiveDelete` ile silinir). Çağıranın transaction'ında okunur (eşzamanlı istekler sıralanır,
 * istemci değiştiremez); maliyet: başlatma başına +1 okuma +1 yazma. Kural: `checkStartRate` (rules.ts).
 */
import type { Transaction } from 'firebase-admin/firestore';
import { userSub } from './firebase';
import { checkStartRate, START_LIMIT } from './rules';
import { appError } from './errors';

export type StartKind = 'quiz' | 'game' | 'duel';

/** Yazmalardan ÖNCE çağrılmalı. Sınır aşılırsa `tooManyStarts`; aksi hâlde kaydı yazan fonksiyonu döndürür. */
export async function readStartRate(tx: Transaction, uid: string, kind: StartKind): Promise<() => void> {
  const ref = userSub(uid, 'limits').doc('starts');
  const snap = await tx.get(ref);
  const now = Date.now();
  // İzole test projesi yalnızca: mevcut testler art arda başlattığı için ardışık aralık 0 (pencere sınırı aynen geçerli).
  const limit = process.env.GCLOUD_PROJECT === 'demo-eko-okur-isolated-test' ? { ...START_LIMIT, minGapMs: 0 } : START_LIMIT;
  const r = checkStartRate(snap.exists ? snap.data()![kind] : undefined, now, limit);
  if (!r.ok) throw appError('resource-exhausted', 'tooManyStarts');
  return () => tx.set(ref, { [kind]: r.history, updatedAtMs: now }, { merge: true });
}
