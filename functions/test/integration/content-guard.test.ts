/**
 * 2026-11-27 — Console/Admin SDK kaynaklı bozuk soru koruması: İZOLE emulator entegrasyon testleri
 * (helpers.ts fail-closed korumasıyla). Bozuk belgeler Admin SDK ile yazılır (Console gibi kuralları atlar).
 * Testler 'environment' kategorisini kullanır ve eklediklerini siler (dosyalar alfabetik çalışır).
 */
import { after, before, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { createHash } from 'crypto';
import { auditFirestore } from '../../scripts/audit-content';
import { adminDb, createTestUser, TestUser } from './helpers';

const CAT = 'environment';
const created: string[] = [];
const validIds: string[] = [];
const brokenIds: string[] = [];

async function add(data: Record<string, unknown>) {
  const ref = await adminDb.collection('quizQuestions').add({ category: CAT, published: true, explanation: null, ...data });
  created.push(ref.id);
  return ref.id;
}
async function makeFriends(a: TestUser, b: TestUser) {
  await a.call('sendFriendRequest', { username: b.username });
  const incoming = await adminDb.collection('friendRequests').where('to', '==', b.uid).where('from', '==', a.uid).get();
  await b.call('respondFriendRequest', { requestId: incoming.docs[0].id, accept: true });
}
async function callError(p: Promise<unknown>): Promise<any> {
  try {
    await p;
  } catch (e) {
    return e;
  }
  throw new Error('Hata bekleniyordu');
}
const dumpHash = async () => {
  const [q, r] = await Promise.all([adminDb.collection('quizQuestions').get(), adminDb.collection('rewards').get()]);
  const rows = [...q.docs, ...r.docs].map((d) => `${d.ref.path}|${JSON.stringify(d.data())}`).sort();
  return createHash('sha256').update(rows.join('\n')).digest('hex');
};

describe('İçerik koruması: bozuk sorular havuza girmez', () => {
  before(async () => {
    const old = await adminDb.collection('quizQuestions').where('category', '==', CAT).get();
    await Promise.all(old.docs.map((d) => d.ref.delete()));
    // 9 geçerli iki dilli + 1 geçerli İngilizcesiz eski soru = 10 oynanabilir
    for (let i = 0; i < 9; i++) {
      validIds.push(await add({
        text: `Geçerli soru ${i}?`, options: [`a${i}`, `b${i}`, `c${i}`, `d${i}`], correctIndex: i % 4,
        text_en: `Valid question ${i}?`, options_en: [`A${i}`, `B${i}`, `C${i}`, `D${i}`],
      }));
    }
    validIds.push(await add({ text: 'Eski soru 9?', options: ['a9', 'b9', 'c9', 'd9'], correctIndex: 1 }));
    // Console ile bozulmuş gibi: yapısal olarak geçersiz 6 soru (hepsi yayında, aynı kategoride)
    for (const data of [
      { text: 'Bozuk 1?', options: ['x', 'y', 'z'], correctIndex: 0 },
      { text: 'Bozuk 2?', options: ['x', 'y', 'z', 'w'], correctIndex: 7 },
      { text: '     ', options: ['x', 'y', 'z', 'w'], correctIndex: 0 },
      { text: 'Bozuk 4?', options: ['x', '', 'z', 'w'], correctIndex: 0 },
      { text: 'Bozuk 5?', options: ['x', 'y', 'z', 'w'], correctIndex: '1' },
      { text: 'Bozuk 6?', options: 'x,y,z,w', correctIndex: 0 },
    ]) brokenIds.push(await add(data));
  });
  after(async () => {
    await Promise.all(created.map((id) => adminDb.doc(`quizQuestions/${id}`).delete()));
  });

  test('yarışma yalnızca geçerli soruları seçer; puanlama ve XP aynı; doğru cevap sızmaz', async () => {
    const u = await createTestUser();
    const s = await u.call<any>('startQuiz', { category: CAT });
    assert.equal(s.questions.length, 10);
    assert.deepEqual(s.questions.map((q: any) => q.id).sort(), [...validIds].sort());
    for (const q of s.questions) {
      assert.equal(q.correctIndex, undefined);
      assert.equal(q.options.length, 4);
    }
    const legacy = s.questions.find((q: any) => q.text === 'Eski soru 9?');
    assert.deepEqual(Object.keys(legacy).sort(), ['id', 'options', 'text']); // Türkçe fallback korunur
    const answers = s.questions.map((q: any) => (q.text === 'Eski soru 9?' ? 1 : Number(/(\d+)\?/.exec(q.text)![1]) % 4));
    const r = await u.call<any>('submitQuiz', { sessionId: s.sessionId, answers });
    assert.equal(r.correctCount, 10);
    assert.equal(r.baseXp, s.xpPerCorrect * 10);
  });

  test('düello yalnızca geçerli soruları seçer; iki oyuncu aynı soruları görür', async () => {
    const a = await createTestUser();
    const b = await createTestUser();
    await makeFriends(a, b);
    const { duelId } = await a.call<any>('startDuel', { toUid: b.uid, category: CAT });
    const legA = await a.call<any>('startDuelLeg', { duelId });
    const legB = await b.call<any>('startDuelLeg', { duelId });
    assert.deepEqual(legA.questions, legB.questions);
    const texts = legA.questions.map((q: any) => q.text);
    assert.equal(texts.length, 10);
    assert.ok(texts.every((t: string) => /^Geçerli soru \d\?$|^Eski soru 9\?$/.test(t)), texts.join(' | '));
    assert.ok(legA.questions.every((q: any) => q.correctIndex === undefined));
    const snap = (await adminDb.doc(`duelSessions/${duelId}`).get()).data()!;
    assert.ok(snap.questions.every((q: any) => q.options.length === 4 && Number.isInteger(q.correctIndex)));
  });

  test('salt-okunur denetim bozukları raporlar ve hiçbir belgeyi değiştirmez', async () => {
    const before = await dumpHash();
    const report = await auditFirestore(adminDb);
    assert.equal(await dumpHash(), before);
    for (const id of brokenIds) {
      const e = report.entries.find((x) => x.path === `quizQuestions/${id}`);
      assert.ok(e, id);
      assert.equal(e!.playable, false);
      assert.ok(e!.issues.some((i) => i.level === 'error'));
    }
    const legacy = report.entries.find((x) => x.path === `quizQuestions/${validIds[9]}`)!;
    assert.equal(legacy.playable, true);
    assert.deepEqual(legacy.issues.map((i) => i.code), ['missingEnglish']);
  });

  test('geçerli soru 10\'un altına düşerse: anlaşılır hata (yarışma + düello), düello kartı oluşmaz', async () => {
    await adminDb.doc(`quizQuestions/${validIds[0]}`).delete(); // 9 geçerli + 6 bozuk = 15 belge
    const u = await createTestUser();
    const e1 = await callError(u.call('startQuiz', { category: CAT }));
    assert.equal(e1.code, 'functions/failed-precondition');
    assert.equal(e1.details.reason, 'quizNotEnoughQuestions');
    const a = await createTestUser();
    const b = await createTestUser();
    await makeFriends(a, b);
    const e2 = await callError(a.call('startDuel', { toUid: b.uid, category: CAT }));
    assert.equal(e2.code, 'functions/failed-precondition');
    assert.equal(e2.details.reason, 'duelNotEnoughQuestions');
    assert.equal((await adminDb.collection(`users/${b.uid}/duels`).get()).size, 0);
    assert.equal((await adminDb.collection(`users/${a.uid}/duels`).get()).size, 0);
  });
});
