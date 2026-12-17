/**
 * K11 (2026-12-03): süresi dolan silinmiş-kullanıcı düello kayıtlarının temizliği — ALTYAPI HAZIR, ETKİN DEĞİL.
 *
 * Zamanlanmış görev, TTL veya callable YOKTUR. `purgeExpiredDeletedDuels` yalnızca İZOLE test projesinde
 * (`demo-eko-okur-isolated-test`) ve emulator'a bağlıyken çalışır; başka her ortamda (kalıcı geliştirme emulator'ı
 * `demo-eko-okur`, üretim eşdeğeri test projesi, gerçek Firebase) HATA verir ve hiçbir şey silmez. Gerçek ortamda
 * etkinleştirme ayrı onay + gerçek Firebase aşaması (T-6) gerektirir.
 *
 * Kurallar (`retention.ts` `deletedDuelSession` / `deletedDuelCard`): kayıt silinmiş katılımcı işaretini taşımalı ve
 * GÜVENİLİR silinme zamanı (`participantDeletedAtMs` / `opponentDeletedAtMs`) bulunmalı; tarihsiz eski kayıtlar silinmez
 * (dry-run'da "inceleme gerekli"). Hayattaki katılımcı / kart sahibi için yasal kilit varsa kayıt korunur. Rakibin XP,
 * rozet, görev, `duelStats` ve liderlik değerleri AYRI belgelerdedir ve bu işlem onlara DOKUNMAZ. Her silme küçük bir
 * transaction'da koşullar yeniden okunarak yapılır (idempotent). Sonuç `destructionLog`'a sayısal olarak yazılır.
 */
import { DocumentReference } from 'firebase-admin/firestore';
import { DELETED_PREFIX } from './duelPrivacy';
import { recordDestruction } from './destruction';
import { col, db } from './firebase';
import { holdActive } from './auditRedaction';
import { LEGAL_HOLDS_COLLECTION, retentionDeleteAtMs } from './retention';

/** Süreli temizliğin çalışabileceği TEK proje (izole test). */
export const PURGE_ALLOWED_PROJECTS: readonly string[] = ['demo-eko-okur-isolated-test'];

export function purgeAllowed(projectId: string | undefined, emulatorHost: string | undefined = process.env.FIRESTORE_EMULATOR_HOST): boolean {
  return !!projectId && PURGE_ALLOWED_PROJECTS.includes(projectId) && !!emulatorHost;
}

async function activeHolds(uids: string[]): Promise<Set<string>> {
  const ids = [...new Set(uids.filter((u) => u && !u.startsWith(DELETED_PREFIX)))];
  if (!ids.length) return new Set();
  const snaps = await db.getAll(...ids.map((u) => db.collection(LEGAL_HOLDS_COLLECTION).doc(u)));
  return new Set(snaps.filter((s) => s.exists && holdActive(s.data())).map((s) => s.id));
}

async function deleteIf(ref: DocumentReference, check: (d: Record<string, unknown>) => boolean): Promise<boolean> {
  return db.runTransaction(async (tx) => {
    const s = await tx.get(ref);
    if (!s.exists || !check(s.data()!)) return false;
    tx.delete(ref);
    return true;
  });
}

export async function purgeExpiredDeletedDuels(
  nowMs: number,
  projectId: string | undefined,
): Promise<{ sessions: number; cards: number; skippedHold: number }> {
  if (!purgeAllowed(projectId)) throw new Error('Süreli temizlik bu ortamda DEVRE DIŞI (yalnızca izole test projesi).');
  let skippedHold = 0;
  const expired = (kind: 'deletedDuelSession' | 'deletedDuelCard', d: Record<string, unknown>) => {
    const startMs = kind === 'deletedDuelSession' ? d.participantDeletedAtMs : d.opponentDeletedAtMs;
    const flag = kind === 'deletedDuelSession' ? d.participantDeleted : d.opponentDeleted;
    const at = retentionDeleteAtMs(kind, { startMs: typeof startMs === 'number' ? startMs : null, flag });
    return at !== null && at <= nowMs;
  };

  const sessions = await col.duelSessions().where('participantDeleted', '==', true).get();
  const sHolds = await activeHolds(sessions.docs.flatMap((s) => [String(s.data().uidA), String(s.data().uidB)]));
  let sDone = 0;
  for (const s of sessions.docs) {
    const d = s.data();
    if (!expired('deletedDuelSession', d)) continue;
    if (sHolds.has(String(d.uidA)) || sHolds.has(String(d.uidB))) {
      skippedHold++;
      continue;
    }
    if (await deleteIf(s.ref, (x) => expired('deletedDuelSession', x))) sDone++;
  }

  const cards = await db.collectionGroup('duels').where('opponentDeleted', '==', true).get();
  const owners = cards.docs.map((c) => c.ref.parent.parent?.id ?? '');
  const cHolds = await activeHolds(owners);
  let cDone = 0;
  for (const c of cards.docs) {
    if (!expired('deletedDuelCard', c.data())) continue;
    if (cHolds.has(c.ref.parent.parent?.id ?? '')) {
      skippedHold++;
      continue;
    }
    if (await deleteIf(c.ref, (x) => expired('deletedDuelCard', x))) cDone++;
  }
  const actor = { type: 'system', process: 'retentionPurge:deletedDuels' } as const;
  await recordDestruction({ category: 'expiredDeletedDuel', method: 'deletion', count: sDone + cDone, actor, result: 'completed' });
  return { sessions: sDone, cards: cDone, skippedHold };
}
