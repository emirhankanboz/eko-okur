/**
 * Hesap silmede düello kayıtlarının kimlikten arındırılması (2026-11-27, kullanıcı onaylı).
 *
 * Silinen kullanıcı (S) ile rakibi (R) arasındaki her düello için:
 *  - `duelSessions/{id}`: S'nin uid'si HER YERDE (uidA/uidB, legs anahtarı, result.scores/times anahtarları,
 *    winnerUid, cancelledBy, pairKey) rastgele üretilmiş, S ile hiçbir bağı olmayan bir takma kimlikle
 *    (`deleted_<rastgele>`) değiştirilir. Puanlar, süreler, sorular ve sonuç AYNEN kalır (R'nin geçmişi ve
 *    sonucu bozulmaz). NOT: Bu tam anonimleştirme DEĞİL, kimlikten arındırmadır — R, kiminle hangi tarihte
 *    oynadığını kendi bilgisiyle yeniden ilişkilendirebilir.
 *  - Hâlâ 'open' olan düello (önce 24 saat / 150 sn kuralıyla uzlaştırılır; doğal olarak sonuçlanmışsa o sonuç
 *    korunur) 'cancelled' olur (`closedReason: 'participantDeleted'`): iptal edilen düellolar istatistiği
 *    hiçbir zaman etkilemez → R'ye kazanılmamış galibiyet/mağlubiyet yazılmaz, R'nin kendi skoru kartında kalır.
 *  - R'nin kartı `users/{R}/duels/{id}`: opponentUid/opponentUsername/opponentDisplayName/opponentAvatarId → null,
 *    `opponentDeleted: true` (uygulama "Silinmiş kullanıcı" / "Deleted user" gösterir). myScore/oppScore/outcome,
 *    R'nin `duelStats` sayaçları DEĞİŞMEZ.
 *  - Çift kilidi `duelLocks/{pairKey}` (belge kimliği S'nin uid'sini içerir) silinir.
 * İşlemler idempotenttir: S'nin uid'sini artık içermeyen oturum yeniden işlenmez (tekrar denenebilir silme).
 *
 * K11 (2026-12-03, kullanıcı onaylı): silinme zamanı SUNUCUDA kaydedilir — oturumda `participantDeletedAtMs`, rakip
 * kartında `opponentDeletedAtMs` (yalnızca İLK arındırmada; tekrar denemede değişmez). Takma kimlikli kayıt bu andan
 * itibaren en fazla 1 yıl saklanır (`retention.ts` `deletedDuelSession`/`deletedDuelCard`; süreli silme ETKİN DEĞİL,
 * `purgeExpiredDeletedDuels` yalnızca izole testte çalıştırılır). İKİ taraf da hesabını silmişse (ikinci silmede diğer
 * taraf zaten takma kimlik) ortak oturum HEMEN silinir — ikinci kullanıcının kendi kartı hesabıyla silinir, rakip kartı
 * yoktur. İkinci silinen kullanıcı için yasal saklama kilidi (`legalHolds/{uid}`) varsa oturum silinmez, yalnızca
 * arındırılır. Rakibin XP, rozet, görev, `duelStats` ve liderlik değerleri bu işlemlerden ETKİLENMEZ (ayrı belgeler).
 */
import { randomBytes } from 'node:crypto';
import { col, db, userSub } from './firebase';
import { DuelLeg, DuelState, pairKey } from './rules';
import { LEGAL_HOLDS_COLLECTION } from './retention';
import { DELETED_PREFIX, reduceLeg } from './duelPrivacy';

// Saf yardımcılar Firebase'e bağımlı olmayan modülde (scriptler de kullanır); geriye uyum için yeniden dışa aktarılır.
export { DELETED_PREFIX, isReducedLeg, REDUCED_LEG_KEYS, reduceDeletedLegs, reduceLeg } from './duelPrivacy';
export type { ReducedDuelLeg } from './duelPrivacy';


/** S ile bağı olmayan takma kimlik (kriptografik rastgele; uid'den türetilmez). */
export function newDeletedToken(): string {
  return DELETED_PREFIX + randomBytes(12).toString('hex');
}

export function involves(d: Pick<DuelState, 'uidA' | 'uidB'>, uid: string): boolean {
  return d.uidA === uid || d.uidB === uid;
}

/**
 * Rakip kartında kimlik alanlarının kaldırılması (R'nin skor/sonuç alanlarına dokunulmaz). [firstDeletedAtMs]: kartta
 * zaten kayıtlı ilk silinme zamanı (varsa korunur; tekrar denemede DEĞİŞMEZ).
 */
export function deletedOpponentCardPatch(now: number, cancelOpen: boolean, firstDeletedAtMs?: unknown): Record<string, unknown> {
  return {
    opponentUid: null,
    opponentUsername: null,
    opponentDisplayName: null,
    opponentAvatarId: null,
    opponentDeleted: true,
    opponentDeletedAtMs: typeof firstDeletedAtMs === 'number' && Number.isFinite(firstDeletedAtMs) ? firstDeletedAtMs : now,
    updatedAtMs: now,
    ...(cancelOpen ? { overallStatus: 'cancelled' } : {}),
  };
}

/** Oturumda kayıtlı ilk silinme zamanı (yoksa null — eski kayıtlarda tarih UYDURULMAZ). */
export function firstDeletedAt(d: unknown): number | null {
  const v = (d as { participantDeletedAtMs?: unknown } | null)?.participantDeletedAtMs;
  return typeof v === 'number' && Number.isFinite(v) ? v : null;
}

/** Arındırmadan sonra iki taraf da takma kimlik mi? (iki oyuncu da hesabını silmiş → oturum hemen silinir) */
export function bothParticipantsDeleted(d: Pick<DuelState, 'uidA' | 'uidB'>): boolean {
  return String(d.uidA).startsWith(DELETED_PREFIX) && String(d.uidB).startsWith(DELETED_PREFIX);
}

/**
 * Saf fonksiyon: S'nin uid'sini [token] ile değiştirir; açık düelloyu iptal eder. S düelloda yoksa null
 * (zaten arındırılmış — idempotent). Dönüşte S'nin uid'si HİÇBİR alanda bulunmaz.
 */
export function scrubDuelState(
  d: DuelState,
  uid: string,
  token: string,
  now: number,
): (DuelState & { participantDeleted: true; participantDeletedAtMs: number; closedReason: string | null }) | null {
  if (!involves(d, uid)) return null;
  const sw = <T extends string | null>(x: T): T => (x === uid ? (token as T) : x);
  const rekey = <V>(m: Record<string, V>): Record<string, V> =>
    Object.fromEntries(Object.entries(m).map(([k, v]) => [sw(k), v]));
  // Silinen tarafın bölümü (ve varsa önceden silinmiş bir tarafın sadeleştirilmemiş bölümü) azaltılır.
  const legs = Object.fromEntries(
    Object.entries(d.legs).map(([k, v]) =>
      k === uid || k.startsWith(DELETED_PREFIX) ? [sw(k), reduceLeg(v)] : [k, v],
    ),
  ) as unknown as Record<string, DuelLeg>;
  const uidA = sw(d.uidA);
  const uidB = sw(d.uidB);
  const open = d.status === 'open';
  const prevReason = (d as { closedReason?: string | null }).closedReason ?? null;
  return {
    ...d,
    uidA,
    uidB,
    pairKey: pairKey(uidA, uidB),
    legs,
    result: d.result
      ? { winnerUid: sw(d.result.winnerUid), scores: rekey(d.result.scores), times: rekey(d.result.times) }
      : null,
    status: open ? 'cancelled' : d.status,
    cancelledBy: open ? null : sw(d.cancelledBy),
    resolvedAtMs: open ? now : d.resolvedAtMs,
    participantDeleted: true,
    // İlk silinme zamanı korunur (iki taraf da silinmişse ikinci silme oturumu zaten tamamen kaldırır).
    participantDeletedAtMs: firstDeletedAt(d) ?? now,
    closedReason: open ? 'participantDeleted' : prevReason,
  };
}

/**
 * S'nin tüm düellolarını işler. [reconcile]: duels.ts'deki uzlaştırma (24h/150sn) — açık düello doğal olarak
 * sonuçlanmışsa (ör. iki taraf da süreyi doldurmuş) sonuç ve istatistikler önce normal yoldan yazılır.
 * Düellolar, S'nin kartlarından VE oturum sorgularından (uidA/uidB) birleşik bulunur → kısmi bir silmeden sonra
 * tekrar denendiğinde de eksiksizdir. Her düello ayrı, küçük bir transaction (≤4 yazma; 500 sınırından uzak).
 */
export async function scrubUserDuels(
  uid: string,
  reconcile: (duelId: string) => Promise<void>,
): Promise<{ duels: number; scrubbed: number; cancelled: number; cardsUpdated: number; removed: number }> {
  const [cards, asA, asB, hold] = await Promise.all([
    userSub(uid, 'duels').get(),
    col.duelSessions().where('uidA', '==', uid).get(),
    col.duelSessions().where('uidB', '==', uid).get(),
    db.collection(LEGAL_HOLDS_COLLECTION).doc(uid).get(),
  ]);
  const onHold = hold.exists;
  /** duelId → S'nin kartındaki rakip uid (oturum yoksa kartı yine de arındırmak için). */
  const ids = new Map<string, string | null>();
  for (const c of cards.docs) ids.set(c.id, (c.data().opponentUid as string | null) ?? null);
  for (const s of [...asA.docs, ...asB.docs]) if (!ids.has(s.id)) ids.set(s.id, null);

  let scrubbed = 0;
  let cancelled = 0;
  let cardsUpdated = 0;
  let removed = 0;
  for (const [duelId, cardOpp] of ids) {
    const sessionRef = col.duelSessions().doc(duelId);
    const pre = await sessionRef.get();
    if (pre.exists && involves(pre.data() as DuelState, uid) && (pre.data() as DuelState).status === 'open') {
      await reconcile(duelId);
    }
    const r = await db.runTransaction(async (tx) => {
      const out = { scrubbed: false, cancelled: false, card: false, removed: false };
      const snap = await tx.get(sessionRef);
      const now = Date.now();
      const d = snap.exists ? (snap.data() as DuelState) : null;
      const inv = d != null && involves(d, uid);
      const opp = inv ? (d!.uidA === uid ? d!.uidB : d!.uidA) : cardOpp;
      const oppCardRef = opp && !opp.startsWith(DELETED_PREFIX) ? userSub(opp, 'duels').doc(duelId) : null;
      const oppCard = oppCardRef ? await tx.get(oppCardRef) : null;
      const wasOpen = inv && d!.status === 'open';
      if (inv) {
        const scrubbedState = scrubDuelState(d!, uid, newDeletedToken(), now)!;
        // İki oyuncu da silinmiş → ortak geçmiş HEMEN kaldırılır (yasal kilit yoksa); aksi hâlde arındırılmış kayıt.
        if (bothParticipantsDeleted(scrubbedState) && !onHold) {
          tx.delete(sessionRef);
          out.removed = true;
        } else tx.set(sessionRef, scrubbedState);
        // Kilit belgesinin kimliği S'nin uid'sini içerir; bu çift bir daha düello yapamaz → kilit silinir.
        tx.delete(col.duelLocks().doc(d!.pairKey));
        out.scrubbed = true;
        out.cancelled = wasOpen;
      }
      // Kart, oturum zaten arındırılmışken de (yalnızca kimlik alanları dolu ise) temizlenir.
      if (oppCard?.exists) {
        const c = oppCard.data()!;
        const needs = c.opponentUid === uid || c.opponentUsername != null || c.opponentDisplayName != null
          || c.opponentAvatarId != null || c.opponentDeleted !== true;
        if (needs && (c.opponentUid === uid || c.opponentUid == null)) {
          tx.update(oppCardRef!, deletedOpponentCardPatch(now, wasOpen && c.overallStatus === 'open', c.opponentDeletedAtMs));
          out.card = true;
        }
      }
      return out;
    });
    if (r.scrubbed) scrubbed++;
    if (r.cancelled) cancelled++;
    if (r.card) cardsUpdated++;
    if (r.removed) removed++;
  }
  return { duels: ids.size, scrubbed, cancelled, cardsUpdated, removed };
}
