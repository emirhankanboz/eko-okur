import { FieldValue } from 'firebase-admin/firestore';
import type { Transaction } from 'firebase-admin/firestore';
import { DUEL, QUIZ_CATEGORIES } from '../config';
import { col, db, userSub } from '../lib/firebase';
import { int, obj, oneOf, requireAuth, str } from '../lib/http';
import { userCallable } from '../lib/access';
import {
  DuelLeg,
  DuelQuestionSnapshot,
  DuelState,
  englishQuestionFields,
  isDuplicateSameAnswer,
  maybeFinalizeDuel,
  pairKey,
  PublicQuestion,
  reconcileDuelState,
  sample,
  toPublicQuestion,
} from '../lib/rules';
import { appError } from '../lib/errors';
import { playableQuestions } from '../lib/questionPool';
import { readStartRate } from '../lib/startRate';
import { isBlockedEitherWay } from '../lib/blocks';

function newLeg(): DuelLeg {
  return {
    status: 'not_started',
    startedAtMs: null,
    answeredCount: 0,
    answers: Array(DUEL.questionsPerDuel).fill(null),
    score: 0,
    timeMs: null,
    finishReason: null,
  };
}

function publicQuestions(questions: DuelQuestionSnapshot[]): PublicQuestion[] {
  return questions.map(toPublicQuestion);
}

/**
 * Uzlaştırma (reconcile) sonucu oluşan YENİ durumu kalıcı hale getirir: düello belgesinin
 * tamamını yazar, her iki oyuncunun kartını günceller, düello artık açık değilse kilidi
 * serbest bırakır ve — düello BU işlemde 'open'dan 'completed'e geçtiyse — her iki oyuncunun
 * `users/{uid}.duelStats` sayaçlarını (wins/losses/draws) tam olarak BİR KEZ artırır.
 *
 * Çifte sayım KORUNUR: bu fonksiyon her zaman, aynı Firestore transaction'ının o denemede
 * TAZE okuduğu `previous` durumuna göre karar verir. İki eşzamanlı istek aynı anda
 * 'open' durumu görse de, Firestore aynı belgeye çakışan yazan iki transaction'dan yalnızca
 * birini commit eder; diğeri otomatik olarak TAZE veriyle yeniden denenir ve o yeniden
 * denemede `previous.status` artık 'completed' olduğundan bu blok bir daha çalışmaz.
 *
 * İptal edilen/süresi dolan düellolar asla 'completed'e geçmediğinden (yalnızca
 * maybeFinalizeDuel bu geçişi üretir) istatistikleri hiçbir zaman etkilemez.
 *
 * Gizlilik kuralı tam olarak şudur: bir oyuncu KENDİ bölümünü bitirir bitirmez (rakibi henüz
 * bitirmemiş olsa bile) kendi `myScore`/`myTimeMs`'ini KENDİ kartında görebilir — bu, kendi
 * performansını bilmektir, rakibinkini değil. Rakibin skoru (`oppScore`/`oppTimeMs`) ve nihai
 * `outcome` ise düello TAMAMEN 'completed' olana kadar hiçbir kartta asla yazılmaz.
 */
function persistReconciled(
  tx: Transaction,
  duelId: string,
  previous: DuelState,
  state: DuelState,
  now: number,
  /** Yalnızca hesap silme yolu false verir: kilit belgesi aynı çiftin başka bir düellosu arındırılırken silinmiş olabilir. */
  lockExists = true,
): void {
  tx.set(col.duelSessions().doc(duelId), state);
  const justCompleted = previous.status === 'open' && state.status === 'completed' && state.result != null;
  for (const uid of [state.uidA, state.uidB]) {
    const leg = state.legs[uid];
    const cardUpdate: Record<string, unknown> = {
      overallStatus: state.status,
      myLegStatus: leg.status,
      updatedAtMs: now,
    };
    if (leg.status === 'done') {
      cardUpdate.myScore = leg.score;
      cardUpdate.myTimeMs = leg.timeMs;
    }
    if (state.status === 'completed' && state.result) {
      const oppUid = uid === state.uidA ? state.uidB : state.uidA;
      cardUpdate.oppScore = state.result.scores[oppUid];
      cardUpdate.oppTimeMs = state.result.times[oppUid];
      cardUpdate.outcome = state.result.winnerUid == null ? 'draw' : state.result.winnerUid === uid ? 'win' : 'loss';
    }
    tx.update(userSub(uid, 'duels').doc(duelId), cardUpdate);
    if (justCompleted) {
      const field = state.result!.winnerUid == null ? 'draws' : state.result!.winnerUid === uid ? 'wins' : 'losses';
      tx.update(col.users().doc(uid), { [`duelStats.${field}`]: FieldValue.increment(1) });
    }
  }
  if (state.status !== 'open' && lockExists) {
    tx.update(col.duelLocks().doc(state.pairKey), { activeDuelId: null, updatedAtMs: now });
  }
}

/**
 * Her düello-dokunan çağrının ilk adımı: 24h/150sn durumunu güncel `now`'a göre uzlaştırır
 * ve kendi (ufak) işlemi içinde kalıcı hale getirir. Değişiklik yoksa hiçbir yazma yapılmaz.
 * Çağıran, dönen (güncel) durumu kullanarak kendi işlemini AYRI bir transaction'da yapar —
 * böylece "transaction içinde yaz, sonra hata fırlat" (yazmayı geri alan) hatasından kaçınılır.
 */
async function reconcileAndGet(duelId: string): Promise<DuelState> {
  const duelRef = col.duelSessions().doc(duelId);
  return db.runTransaction(async (tx) => {
    const snap = await tx.get(duelRef);
    if (!snap.exists) throw appError('not-found', 'duelNotFound');
    const d = snap.data() as DuelState;
    const now = Date.now();
    const r = reconcileDuelState(d, now, DUEL.totalTimeMs);
    if (r.changed) persistReconciled(tx, duelId, d, r.state, now);
    return r.state;
  });
}

/**
 * Hesap silme (accountDeletion.ts) için: saklı düelloyu güncel `now`'a göre uzlaştırır ve kalıcı yapar
 * (doğal olarak sonuçlanan düellonun sonucu ve istatistikleri normal yoldan yazılır). Belge yoksa hiçbir şey yapmaz.
 */
export async function reconcileStoredDuel(duelId: string): Promise<void> {
  const duelRef = col.duelSessions().doc(duelId);
  await db.runTransaction(async (tx) => {
    const snap = await tx.get(duelRef);
    if (!snap.exists) return;
    const d = snap.data() as DuelState;
    // Aynı çiftin daha önce arındırılan bir düellosu ortak kilidi silmiş olabilir (kilit kimliği iki uid'yi içerir).
    const lock = await tx.get(col.duelLocks().doc(d.pairKey));
    const now = Date.now();
    const r = reconcileDuelState(d, now, DUEL.totalTimeMs);
    if (r.changed) persistReconciled(tx, duelId, d, r.state, now, lock.exists);
  });
}

/** Arkadaşa düello daveti gönderir ve 10 soruyu o anki soru havuzundan sabitler. */
export const startDuel = userCallable(async (req) => {
  const uid = requireAuth(req);
  const d = obj(req.data);
  const toUid = str(d.toUid, 'Arkadaş', 1, 128);
  const category = oneOf(d.category, 'Kategori', QUIZ_CATEGORIES);
  if (toUid === uid) throw appError('invalid-argument', 'duelSelf');

  const friendSnap = await userSub(uid, 'friends').doc(toUid).get();
  if (!friendSnap.exists) throw appError('failed-precondition', 'duelFriendsOnly');

  // D2 (2026-11-28): yayında + yapısal olarak geçerli havuz örnek belleğinden (≤5 dk); soru anlık görüntüsü oturuma kopyalanır.
  const docs = await playableQuestions(category, DUEL.poolLimit, 'startDuel');
  if (docs.length < DUEL.questionsPerDuel)
    throw appError('failed-precondition', 'duelNotEnoughQuestions');
  const ids = sample(docs.map((doc) => doc.id), DUEL.questionsPerDuel);
  const byId = new Map(docs.map((doc) => [doc.id, doc.data]));
  const questions: DuelQuestionSnapshot[] = ids.map((id) => {
    const q = byId.get(id)!;
    return {
      text: q.text as string,
      options: q.options as string[],
      correctIndex: q.correctIndex as number,
      explanation: (q.explanation as string) ?? null,
      ...englishQuestionFields(q),
    };
  });

  const key = pairKey(uid, toUid);
  const lockRef = col.duelLocks().doc(key);
  const now = Date.now();

  return db.runTransaction(async (tx) => {
    // Profiller transaction İÇİNDE okunur: hesap silme, silmenin ilk adımında herkese açık profili aynı
    // şekilde transaction ile kaldırır → silinmekte olan bir kullanıcı için yeni düello kartı (ve rakip
    // kartında silinen kullanıcının adı/avatarı) yeniden OLUŞAMAZ.
    const [lockSnap, meSnap, themSnap] = await tx.getAll(
      lockRef,
      col.publicProfiles().doc(uid),
      col.publicProfiles().doc(toUid),
    );
    if (!meSnap.exists || !themSnap.exists) throw appError('failed-precondition', 'profileNotFound');
    // Engelleme (2026-11-28): iki yönde de yeni düello daveti oluşamaz.
    if (await isBlockedEitherWay(tx, uid, toUid)) throw appError('failed-precondition', 'socialBlocked');
    const me = meSnap.data()!;
    const them = themSnap.data()!;
    if (lockSnap.exists) {
      const activeDuelId = lockSnap.data()!.activeDuelId as string | null;
      if (activeDuelId) {
        const activeSnap = await tx.get(col.duelSessions().doc(activeDuelId));
        if (activeSnap.exists) {
          const a = activeSnap.data() as DuelState;
          if (a.status === 'open' && a.expiresAtMs > now) {
            throw appError('already-exists', 'duelAlreadyOpen');
          }
        }
      }
    }

    const recordStart = await readStartRate(tx, uid, 'duel'); // D2: teknik kötüye kullanım koruması (yazmalardan önce)
    recordStart();
    const duelRef = col.duelSessions().doc();
    const expiresAtMs = now + DUEL.inviteTtlMs;
    const state: DuelState = {
      pairKey: key,
      uidA: uid,
      uidB: toUid,
      category,
      status: 'open',
      createdAtMs: now,
      expiresAtMs,
      questions,
      legs: { [uid]: newLeg(), [toUid]: newLeg() },
      result: null,
      cancelledBy: null,
      resolvedAtMs: null,
    };
    tx.set(duelRef, state);
    tx.set(lockRef, { activeDuelId: duelRef.id, updatedAtMs: now });
    tx.set(userSub(uid, 'duels').doc(duelRef.id), {
      opponentUid: toUid,
      opponentUsername: them.username,
      opponentDisplayName: them.displayName,
      opponentAvatarId: them.avatarId ?? null,
      category,
      // İstemci, kendi kartından uidA/uidB'yi göremediği için (duelSessions tamamen kapalı):
      // yalnızca daveti gönderen kişi iptal edebildiğinden (bkz. cancelDuel), bu alan arayüzün
      // "İptal et" düğmesini doğru tarafa göstermesi için gereklidir.
      invitedByMe: true,
      createdAtMs: now,
      expiresAtMs,
      overallStatus: 'open',
      myLegStatus: 'not_started',
      outcome: null,
      updatedAtMs: now,
    });
    tx.set(userSub(toUid, 'duels').doc(duelRef.id), {
      opponentUid: uid,
      opponentUsername: me.username,
      opponentDisplayName: me.displayName,
      opponentAvatarId: me.avatarId ?? null,
      category,
      invitedByMe: false,
      createdAtMs: now,
      expiresAtMs,
      overallStatus: 'open',
      myLegStatus: 'not_started',
      outcome: null,
      updatedAtMs: now,
    });
    return { duelId: duelRef.id, category, expiresAtMs };
  });
});

/**
 * Daveti iptal eder. Sadece İKİ oyuncunun da bölümü henüz başlamamışken mümkündür —
 * bu, tamamlanmış/devam eden bir düellonun iptal edilerek sonucun bozulması riskini
 * tasarım düzeyinde ortadan kaldırır.
 */
export const cancelDuel = userCallable(async (req) => {
  const uid = requireAuth(req);
  const duelId = str(obj(req.data).duelId, 'Düello', 10, 60);
  const reconciled = await reconcileAndGet(duelId);
  if (reconciled.uidA !== uid && reconciled.uidB !== uid) throw appError('permission-denied', 'duelNotYours');

  const duelRef = col.duelSessions().doc(duelId);
  return db.runTransaction(async (tx) => {
    const snap = await tx.get(duelRef);
    const d = snap.data() as DuelState;
    if (d.status !== 'open') return { ok: false, reason: 'not_open' as const };
    if (d.legs[d.uidA].status !== 'not_started' || d.legs[d.uidB].status !== 'not_started')
      return { ok: false, reason: 'already_started' as const };

    const now = Date.now();
    tx.set(duelRef, { ...d, status: 'cancelled', cancelledBy: uid, resolvedAtMs: now });
    tx.update(col.duelLocks().doc(d.pairKey), { activeDuelId: null, updatedAtMs: now });
    tx.update(userSub(d.uidA, 'duels').doc(duelId), { overallStatus: 'cancelled', updatedAtMs: now });
    tx.update(userSub(d.uidB, 'duels').doc(duelId), { overallStatus: 'cancelled', updatedAtMs: now });
    return { ok: true as const };
  });
});

/**
 * Kendi bölümünü başlatır (veya devam ediyorsa aynı bilgiyi idempotent döndürür — uygulama
 * kapanıp yeniden açıldığında güvenle tekrar çağrılabilir). Doğru cevaplar asla dönmez.
 */
export const startDuelLeg = userCallable(async (req) => {
  const uid = requireAuth(req);
  const duelId = str(obj(req.data).duelId, 'Düello', 10, 60);
  const reconciled = await reconcileAndGet(duelId);
  if (reconciled.uidA !== uid && reconciled.uidB !== uid) throw appError('permission-denied', 'duelNotYours');

  const duelRef = col.duelSessions().doc(duelId);
  return db.runTransaction(async (tx) => {
    const snap = await tx.get(duelRef);
    const d = snap.data() as DuelState;
    if (d.status !== 'open') return { started: false, reason: 'not_open' as const };

    const leg = d.legs[uid];
    if (leg.status === 'done') return { started: false, reason: 'already_done' as const };

    const now = Date.now();
    if (leg.status === 'in_progress') {
      // Uygulama kapanıp yeniden açılmış olabilir: istemciye TOPLAM bütçeyi değil, bu anda
      // KALAN süreyi döneriz — aksi halde istemci geri sayımı sıfırdan başlatır (süre
      // istemcide "sıfırlanır"), ki bu açıkça yasaktır. Hem kişisel 150sn'den hem de 24h
      // sınırından kalan süre dikkate alınır (hangisi daha kısaysa o geçerlidir).
      const startedAtMs = leg.startedAtMs ?? now;
      const elapsed = now - startedAtMs;
      const remainingMs = Math.max(0, Math.min(DUEL.totalTimeMs - elapsed, d.expiresAtMs - now));
      return {
        started: true,
        resumed: true,
        questions: publicQuestions(d.questions),
        remainingMs,
        answeredCount: leg.answeredCount,
      };
    }

    const remainingMs = Math.max(0, Math.min(DUEL.totalTimeMs, d.expiresAtMs - now));
    if (remainingMs <= 0) return { started: false, reason: 'expired' as const };

    tx.update(duelRef, { [`legs.${uid}.status`]: 'in_progress', [`legs.${uid}.startedAtMs`]: now });
    tx.update(userSub(uid, 'duels').doc(duelId), { myLegStatus: 'in_progress', updatedAtMs: now });
    return { started: true, resumed: false, questions: publicQuestions(d.questions), remainingMs, answeredCount: 0 };
  });
});

/**
 * Bir cevabı kaydeder. Üç kademeli doğrulama:
 *  1) Bölüm zaten bittiyse (zaman aşımı dahil) — istek koşulsuz reddedilir; TEK istisna,
 *     aynı indekse aynı değerle gelen güvenli bir tekrar gönderimdir (ağ hatası sonrası
 *     retry). Bu, zaman aşımından SONRA gelen gecikmeli isteklerin asla durum
 *     değiştirmemesini garanti eder.
 *  2) Sıradaki indeksten büyük bir indeks (atlama) reddedilir.
 *  3) Sıradaki indeksten küçük bir indeks (tekrar gönderim): aynı değer güvenli kabul,
 *     farklı değer reddedilir.
 * Sunucu tarafından doğrulanmamış hiçbir puan kalıcı olarak yazılmaz; her zaman bu
 * fonksiyonun kendisi sorunun doğru cevabına göre puanlar.
 */
export const submitDuelAnswer = userCallable(async (req) => {
  const uid = requireAuth(req);
  const d0 = obj(req.data);
  const duelId = str(d0.duelId, 'Düello', 10, 60);
  const questionIndex = int(d0.questionIndex, 'Soru sırası', 0, DUEL.questionsPerDuel - 1);
  const answerIndex = int(d0.answerIndex, 'Cevap', 0, DUEL.optionsPerQuestion - 1);

  const reconciled = await reconcileAndGet(duelId);
  if (reconciled.uidA !== uid && reconciled.uidB !== uid) throw appError('permission-denied', 'duelNotYours');

  const duelRef = col.duelSessions().doc(duelId);
  return db.runTransaction(async (tx) => {
    const snap = await tx.get(duelRef);
    const d = snap.data() as DuelState;
    if (d.status !== 'open')
      return { accepted: false, reason: 'duel_closed' as const, answeredCount: d.legs[uid]?.answeredCount ?? 0 };

    const leg = d.legs[uid];
    if (leg.status === 'done') {
      if (isDuplicateSameAnswer(leg, questionIndex, answerIndex))
        return { accepted: true, reason: 'duplicate_same' as const, answeredCount: leg.answeredCount };
      return { accepted: false, reason: 'leg_done' as const, answeredCount: leg.answeredCount };
    }
    if (leg.status !== 'in_progress' || leg.startedAtMs == null)
      return { accepted: false, reason: 'not_started' as const, answeredCount: 0 };
    if (questionIndex > leg.answeredCount)
      return { accepted: false, reason: 'skip_rejected' as const, answeredCount: leg.answeredCount };
    if (questionIndex < leg.answeredCount) {
      if (isDuplicateSameAnswer(leg, questionIndex, answerIndex))
        return { accepted: true, reason: 'duplicate_same' as const, answeredCount: leg.answeredCount };
      return { accepted: false, reason: 'duplicate_mismatch' as const, answeredCount: leg.answeredCount };
    }

    // questionIndex === leg.answeredCount: sırada beklenen soru.
    const now = Date.now();
    const budgetMs = Math.min(DUEL.totalTimeMs, d.expiresAtMs - leg.startedAtMs);
    const elapsed = now - leg.startedAtMs;
    const correct = d.questions[questionIndex].correctIndex === answerIndex;
    const newAnswers = [...leg.answers];
    newAnswers[questionIndex] = answerIndex;
    const newAnsweredCount = leg.answeredCount + 1;
    const finishingNow = newAnsweredCount >= DUEL.questionsPerDuel;
    const newLeg: DuelLeg = {
      ...leg,
      answers: newAnswers,
      score: leg.score + (correct ? 1 : 0),
      answeredCount: newAnsweredCount,
      status: finishingNow ? 'done' : 'in_progress',
      timeMs: finishingNow ? Math.max(0, Math.min(elapsed, budgetMs)) : leg.timeMs,
      finishReason: finishingNow ? 'completed' : leg.finishReason,
    };
    const nextState: DuelState = { ...d, legs: { ...d.legs, [uid]: newLeg } };
    const finalState = maybeFinalizeDuel(nextState, now);
    persistReconciled(tx, duelId, d, finalState, now);
    return { accepted: true, reason: 'recorded' as const, correct, answeredCount: newAnsweredCount, finished: finishingNow };
  });
});

/**
 * Kullanıcının hâlâ 'açık' görünen düellolarını tembel biçimde uzlaştırır (24h/150sn).
 * Maliyet, kullanıcının o anki AÇIK düello sayısıyla sınırlıdır — geçmiş düello sayısından
 * tamamen bağımsızdır (tek alanlı eşitlik sorgusu, ek composite index gerektirmez).
 */
export const syncMyDuels = userCallable(async (req) => {
  const uid = requireAuth(req);
  const now = Date.now();
  const openCards = await userSub(uid, 'duels')
    .where('overallStatus', '==', 'open')
    .limit(DUEL.maxOpenDuelsPerSync)
    .get();
  if (openCards.empty) return { reconciled: 0 };

  let reconciled = 0;
  for (const cardDoc of openCards.docs) {
    const duelId = cardDoc.id;
    const duelRef = col.duelSessions().doc(duelId);
    await db.runTransaction(async (tx) => {
      const snap = await tx.get(duelRef);
      if (!snap.exists) return;
      const d = snap.data() as DuelState;
      const r = reconcileDuelState(d, now, DUEL.totalTimeMs);
      if (r.changed) {
        persistReconciled(tx, duelId, d, r.state, now);
        reconciled++;
      }
    });
  }
  return { reconciled };
});
