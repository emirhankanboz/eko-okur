/**
 * Yetim düello kayıtlarının kimlikten arındırılması (T5, 2026-11-28). VARSAYILAN: DRY-RUN — hiçbir belge değiştirilmez.
 *
 * "Yetim" = düello kayıtlarında geçen ama artık Auth hesabı da `users/{uid}` profili de OLMAYAN kullanıcı kimliği
 * (hesap silme akışı yerine eski bir veri geri yüklemesi/elle temizlikle kaybolmuş hesaplar). Bu kayıtlar güncel hesap
 * silme davranışıyla uyumlu hâle getirilir: uygulama, hesap silmede kullanılan AYNI `scrubUserDuels` mantığını çağırır
 * (accountDeletion.ts): oturumdaki uid takma kimlikle (`deleted_<rastgele>`) değişir, rakip kartlarında kimlik alanları
 * (uid, kullanıcı adı, görünen ad, avatar) kaldırılır + `opponentDeleted: true` ("Silinmiş kullanıcı"/"Deleted user"),
 * çift kilidi silinir. Skorlar, süreler, sonuç ve rakibin `duelStats` sayaçları DEĞİŞMEZ; düello XP vermez.
 * Bu TAM ANONİMLEŞTİRME DEĞİLDİR: takma kimlikli (pseudonymised) kayıt kalır; rakip kiminle oynadığını kendi bilgisiyle
 * ilişkilendirebilir.
 *
 *   npm run build && node lib/scripts/anonymize-orphan-duels.js --emulator            (dry-run)
 *   node lib/scripts/anonymize-orphan-duels.js --emulator --apply                    (YALNIZCA ayrı kullanıcı onayıyla)
 * Tekrar çalıştırılabilir: ikinci çalıştırma 0 yetim bulur.
 */
import { getAuth } from 'firebase-admin/auth';
import { getFirestore, type Firestore } from 'firebase-admin/firestore';
import { DELETED_PREFIX } from '../src/lib/duelPrivacy';

export interface OrphanDuelPlan {
  orphanUid: string;
  sessions: { path: string; status: string; orphanSide: 'uidA' | 'uidB'; keptScores: unknown; keptTimes: unknown; winner: string }[];
  cards: { path: string; owner: string; removeFields: Record<string, unknown>; kept: Record<string, unknown> }[];
  locks: string[];
}

const ID_FIELDS = ['opponentUid', 'opponentUsername', 'opponentDisplayName', 'opponentAvatarId'] as const;

/** Salt okunur plan: yetim uid'leri ve etkilenecek belgeleri listeler. [existing] = var olan hesap uid'leri. */
export async function planOrphanDuels(db: Firestore, existing: Set<string>): Promise<OrphanDuelPlan[]> {
  const [sessions, cards, locks] = await Promise.all([
    db.collection('duelSessions').get(),
    db.collectionGroup('duels').get(),
    db.collection('duelLocks').get(),
  ]);
  const isOrphan = (u: unknown): u is string =>
    typeof u === 'string' && u.length > 0 && !u.startsWith(DELETED_PREFIX) && !existing.has(u);
  const orphans = new Set<string>();
  for (const s of sessions.docs) for (const k of ['uidA', 'uidB'] as const) if (isOrphan(s.get(k))) orphans.add(s.get(k));
  for (const c of cards.docs) if (isOrphan(c.get('opponentUid'))) orphans.add(c.get('opponentUid'));
  const plans: OrphanDuelPlan[] = [];
  for (const uid of orphans) {
    const sess = sessions.docs.filter((s) => s.get('uidA') === uid || s.get('uidB') === uid);
    const sessIds = new Set(sess.map((s) => s.id));
    const winnerUid = (s: FirebaseFirestore.QueryDocumentSnapshot) => s.get('result')?.winnerUid ?? null;
    plans.push({
      orphanUid: uid,
      sessions: sess.map((s) => ({
        path: s.ref.path,
        status: s.get('status'),
        orphanSide: s.get('uidA') === uid ? 'uidA' : 'uidB',
        keptScores: s.get('result')?.scores ?? null,
        keptTimes: s.get('result')?.times ?? null,
        winner: winnerUid(s) === uid ? 'silinen taraf' : winnerUid(s) == null ? 'berabere/yok' : 'rakip',
      })),
      cards: cards.docs
        .filter((c) => c.get('opponentUid') === uid || (sessIds.has(c.id) && c.ref.parent.parent?.id !== uid))
        .map((c) => ({
          path: c.ref.path,
          owner: c.ref.parent.parent!.id,
          removeFields: Object.fromEntries(ID_FIELDS.map((f) => [f, c.get(f) ?? null])),
          kept: { myScore: c.get('myScore'), oppScore: c.get('oppScore'), outcome: c.get('outcome'), overallStatus: c.get('overallStatus') },
        })),
      locks: locks.docs.filter((l) => l.id.split('_').includes(uid)).map((l) => l.ref.path),
    });
  }
  return plans;
}

/** Var olan hesap uid'leri: Auth hesapları ∪ `users/*` profilleri (ikisinden birinde varsa yetim sayılmaz). */
export async function existingUids(db: Firestore): Promise<Set<string>> {
  const out = new Set<string>();
  let token: string | undefined;
  do {
    const page = await getAuth().listUsers(1000, token);
    page.users.forEach((u) => out.add(u.uid));
    token = page.pageToken;
  } while (token);
  (await db.collection('users').select().get()).docs.forEach((d) => out.add(d.id));
  return out;
}

const mask = (s: string) => s.replace(/([A-Za-z0-9]{6})[A-Za-z0-9]{8,}/g, '$1…');

async function main() {
  const { initScriptEnv } = await import('./env');
  const env = initScriptEnv();
  const apply = process.argv.includes('--apply');
  const db = getFirestore();
  const plans = await planOrphanDuels(db, await existingUids(db));
  console.log(`Ortam: ${env.mode} (${env.projectId}) · Mod: ${apply ? 'APPLY' : 'DRY-RUN (yazma yok)'} · Yetim kimlik: ${plans.length}`);
  for (const p of plans) {
    console.log(`\n■ Yetim uid ${mask(p.orphanUid)} — ${p.sessions.length} düello, ${p.cards.length} rakip kartı, ${p.locks.length} kilit`);
    for (const s of p.sessions) {
      console.log(`  oturum ${mask(s.path)} [${s.status}] silinen taraf=${s.orphanSide}; kazanan: ${s.winner}`);
      console.log(`    → uid alanları/anahtarları takma kimlikle (deleted_<rastgele>) değişir; KORUNUR: skorlar ${JSON.stringify(s.keptScores ? Object.values(s.keptScores) : null)}, süreler ${JSON.stringify(s.keptTimes ? Object.values(s.keptTimes) : null)}, sonuç, sorular`);
    }
    for (const c of p.cards) {
      console.log(`  kart ${mask(c.path)} (sahibi ${mask(c.owner)}): kaldırılacak ${JSON.stringify(Object.fromEntries(Object.entries(c.removeFields).map(([k, v]) => [k, typeof v === 'string' ? mask(v) : v])))}`);
      console.log(`    → yeni görünüm: rakip "Silinmiş kullanıcı" / "Deleted user" (opponentDeleted: true); KORUNUR: ${JSON.stringify(c.kept)}`);
    }
    for (const l of p.locks) console.log(`  kilit ${mask(l)} → silinir (silinen hesapla yeni düello açılamaz; diğer çiftleri etkilemez)`);
  }
  console.log('\nDiğer kullanıcılara etki: yalnızca listelenen rakip kartlarında kimlik alanları; duelStats, XP, rozet, görev DEĞİŞMEZ.');
  if (!apply) return;
  const { scrubUserDuels } = await import('../src/lib/accountDeletion');
  const { reconcileStoredDuel } = await import('../src/callable/duels');
  for (const p of plans) console.log(mask(p.orphanUid), JSON.stringify(await scrubUserDuels(p.orphanUid, reconcileStoredDuel)));
}

if (require.main === module) {
  main().then(() => process.exit(0)).catch((e) => {
    console.error(e);
    process.exit(1);
  });
}
