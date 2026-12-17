import { FieldValue, Timestamp } from 'firebase-admin/firestore';
import { QUIZ, QUIZ_CATEGORIES } from '../config';
import { col, db, userRef, userSub } from '../lib/firebase';
import { obj, oneOf, requireAuth, str } from '../lib/http';
import { userCallable } from '../lib/access';
import { englishQuestionFields, gradeQuiz, pickQuestions, toPublicQuestion } from '../lib/rules';
import { assertActiveProfile, UserTx } from '../lib/userTx';
import { appError } from '../lib/errors';
import { playableQuestions } from '../lib/questionPool';
import { readStartRate } from '../lib/startRate';
import { sessionTtlField } from '../lib/ttl';

/**
 * Yarışma başlatır. Doğru cevaplar YALNIZCA sunucudaki oturum belgesinde tutulur;
 * istemciye soru metni ve seçenekler gönderilir.
 */
export const startQuiz = userCallable(async (req) => {
  const uid = requireAuth(req);
  const category = oneOf(obj(req.data).category, 'Kategori', QUIZ_CATEGORIES);

  // D2 (2026-11-28): yayında + yapısal olarak geçerli havuz örnek belleğinden (≤5 dk); süzgeç ve sorgu aynı.
  const docs = await playableQuestions(category, QUIZ.poolLimit, 'startQuiz');
  if (docs.length < QUIZ.questionsPerQuiz)
    throw appError('failed-precondition', 'quizNotEnoughQuestions');

  const seenRef = userSub(uid, 'quizSeen').doc(category);
  const byId = new Map(docs.map((d) => [d.id, d.data]));
  const sessionRef = col.quizSessions().doc();

  // Oturum ve "görülen sorular" kaydı, kullanıcı profilini okuyan TEK bir transaction'da yazılır (2026-11-27):
  // profili olmayan veya hesap silme süreci başlamış kullanıcı için sahipsiz oturum/kayıt OLUŞAMAZ.
  // Soru havuzu sorgusu, pickQuestions (tekrar azaltma), soru içeriği ve oturum alanları ÖNCEKİYLE AYNI;
  // tek fark profil belgesinin okunmasıdır (+1 okuma). seen ile aynı belge okunduğu için davranış birebir korunur.
  const questions = await db.runTransaction(async (tx) => {
    const [userSnap, seenSnap] = await tx.getAll(userRef(uid), seenRef);
    assertActiveProfile(userSnap);
    const recordStart = await readStartRate(tx, uid, 'quiz');
    const seen: string[] = seenSnap.exists ? (seenSnap.data()!.ids ?? []) : [];
    const ids = pickQuestions(docs.map((d) => d.id), seen, QUIZ.questionsPerQuiz);
    const picked = ids.map((id) => {
      const q = byId.get(id)!;
      return {
        id,
        text: q.text as string,
        options: q.options as string[],
        ...englishQuestionFields(q),
        correctIndex: q.correctIndex as number,
        explanation: (q.explanation as string) ?? null,
      };
    });
    const now = Date.now();
    const newSeen = [...seen.filter((s) => !ids.includes(s)), ...ids].slice(-QUIZ.seenMemory);
    tx.set(sessionRef, {
      uid,
      category,
      questionIds: ids,
      correct: picked.map((q) => q.correctIndex),
      explanations: picked.map((q) => q.explanation),
      status: 'active',
      startedAt: FieldValue.serverTimestamp(),
      expiresAt: Timestamp.fromMillis(now + QUIZ.sessionTtlMs),
      ...sessionTtlField(now), // D3: TTL alanı — varsayılan KAPALI (lib/ttl.ts); kapalıyken hiçbir alan yazılmaz
    });
    tx.set(seenRef, { ids: newSeen, updatedAt: FieldValue.serverTimestamp() });
    recordStart();
    return picked;
  });

  return {
    sessionId: sessionRef.id,
    category,
    questions: questions.map((q) => ({ id: q.id, ...toPublicQuestion(q) })),
    xpPerCorrect: QUIZ.xpPerCorrect,
  };
});

/**
 * Cevapları sunucuda puanlar. Aynı oturum ikinci kez gönderilirse
 * kayıtlı sonuç döner, ek XP verilmez.
 */
export const submitQuiz = userCallable(async (req) => {
  const uid = requireAuth(req);
  const d = obj(req.data);
  const sessionId = str(d.sessionId, 'Oturum', 10, 40);
  if (!Array.isArray(d.answers) || d.answers.length !== QUIZ.questionsPerQuiz)
    throw appError('invalid-argument', 'quizInvalidAnswers');
  const answers = (d.answers as unknown[]).map((a) =>
    Number.isInteger(a) && (a as number) >= 0 && (a as number) < QUIZ.optionsPerQuestion ? (a as number) : null,
  );

  return db.runTransaction(async (tx) => {
    const ref = col.quizSessions().doc(sessionId);
    const snap = await tx.get(ref);
    if (!snap.exists || snap.data()!.uid !== uid) throw appError('not-found', 'quizSessionNotFound');
    const s = snap.data()!;
    if (s.status === 'completed') return s.result;
    if (s.status !== 'active') throw appError('failed-precondition', 'quizSessionClosed');
    if ((s.expiresAt as Timestamp).toMillis() < Date.now()) {
      tx.update(ref, { status: 'expired' });
      return { expired: true };
    }

    const ctx = await new UserTx(tx, uid).load();
    const results = gradeQuiz(s.correct as number[], answers);
    const correctCount = results.filter(Boolean).length;
    const baseXp = correctCount * QUIZ.xpPerCorrect;
    const xpAwarded = ctx.grant('quiz', baseXp, 'quiz', sessionId);
    ctx.user.counters.correctAnswers += correctCount;
    ctx.user.counters.quizzesCompleted += 1;
    ctx.day.quizCompleted = true;
    ctx.settleQuests();
    ctx.refreshBadges();
    ctx.commit();

    const result = {
      sessionId,
      correctCount,
      total: results.length,
      results,
      correctIndexes: s.correct,
      explanations: s.explanations ?? [],
      baseXp,
      xpAwarded,
      capReached: xpAwarded < baseXp,
      ...ctx.summary(),
    };
    tx.update(ref, { status: 'completed', answers, result, completedAt: FieldValue.serverTimestamp() });
    return result;
  });
});
