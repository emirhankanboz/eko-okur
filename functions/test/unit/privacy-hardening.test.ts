/**
 * Gizlilik sıkılaştırmaları (2026-11-27, 6 konu) — saf mantık ve kaynak düzeyi denetimler.
 * Uçtan uca: test/integration/privacy-hardening.test.ts (izole emulator).
 */
import { describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import {
  isReducedLeg,
  newDeletedToken,
  REDUCED_LEG_KEYS,
  reduceDeletedLegs,
  reduceLeg,
  scrubDuelState,
} from '../../src/lib/accountDeletion';
import { PUBLIC_PROFILE_FIELDS, REMOVED_PUBLIC_PROFILE_FIELDS } from '../../src/lib/publicProfile';
import { duelLegsToReduce, profileFieldsToRemove } from '../../scripts/privacy-cleanup';
import { assertActiveProfile } from '../../src/lib/userTx';
import { DuelLeg, DuelState, pairKey } from '../../src/lib/rules';

const src = (p: string) => readFileSync(resolve(process.cwd(), p), 'utf8').replace(/\r\n/g, '\n');
const slice = (s: string, from: string, to: string) => s.slice(s.indexOf(from), s.indexOf(to, s.indexOf(from) + 1));

const fullLeg = (score: number): DuelLeg => ({
  status: 'done',
  startedAtMs: 1_700_000_000_000,
  answeredCount: 10,
  answers: [0, 1, 2, 3, 0, 1, 2, 3, 0, 1],
  score,
  timeMs: 42_000,
  finishReason: 'completed',
});

describe('1) Quiz / Atık Avcısı başlatma: profil ve silme işareti transaction içinde', () => {
  test('assertActiveProfile: profil yok → profileIncomplete; silme başlamış → profileNotFound; aksi hâlde geçer', () => {
    const err = (reason: string) => (e: { code?: string; details?: { reason?: string } }) =>
      e.code === 'failed-precondition' && e.details?.reason === reason;
    assert.throws(() => assertActiveProfile({ exists: false, data: () => undefined }), err('profileIncomplete'));
    assert.throws(() => assertActiveProfile({ exists: true, data: () => ({ accountDeletion: { startedAt: 1 } }) }), err('profileNotFound'));
    assert.doesNotThrow(() => assertActiveProfile({ exists: true, data: () => ({ username: 'a' }) }));
  });

  test('startQuiz: oturum + görülen sorular tek transaction; soru seçimi ve oturum alanları aynı', () => {
    const fn = slice(src('src/callable/quiz.ts'), 'export const startQuiz', 'export const submitQuiz');
    assert.match(fn, /db\.runTransaction/);
    assert.match(fn, /tx\.getAll\(userRef\(uid\), seenRef\)/);
    assert.match(fn, /assertActiveProfile\(userSnap\)/);
    // Oyun mekaniği: havuz sorgusu, süzgeç, seçim fonksiyonu ve tekrar azaltma birebir
    assert.match(fn, /playableQuestions\(category, QUIZ\.poolLimit, 'startQuiz'\)/); // D2: aynı süzgeç, örnek önbelleğinden
    assert.match(fn, /pickQuestions\(docs\.map\(\(d\) => d\.id\), seen, QUIZ\.questionsPerQuiz\)/);
    assert.match(fn, /\.slice\(-QUIZ\.seenMemory\)/);
    for (const f of ['questionIds: ids', "status: 'active'", 'expiresAt: Timestamp.fromMillis(now + QUIZ.sessionTtlMs)', 'xpPerCorrect: QUIZ.xpPerCorrect'])
      assert.ok(fn.includes(f), f);
    assert.ok(!/batch\./.test(fn), 'transaction dışı toplu yazma kalmamalı');
  });

  test('startGame: atık dizisi, süreler ve oturum alanları aynı; yazma profil okuyan transaction içinde', () => {
    const fn = slice(src('src/callable/game.ts'), 'export const startGame', 'export const submitGame');
    assert.match(fn, /Array\.from\(\{ length: GAME\.sequenceLength \}, \(\) => randomInt\(WASTE_ITEMS\.length\)\)/);
    assert.match(fn, /assertActiveProfile\(await tx\.get\(userRef\(uid\)\)\)/);
    for (const f of ['durationMs: GAME.durationMs', 'spawnIntervalMs: GAME.spawnIntervalMs', 'pointsPerCorrect: GAME.pointsPerCorrect', 'GAME.maxSubmitDelayMs'])
      assert.ok(fn.includes(f), f);
    assert.ok(!/await ref\.set\(/.test(fn), 'transaction dışı yazma kalmamalı');
  });
});

describe('3) Silinen tarafın düello bölümü sadeleştirilir', () => {
  test('reduceLeg yalnızca izinli 5 alanı bırakır; isReducedLeg bunu tanır', () => {
    const r = reduceLeg(fullLeg(7));
    assert.deepEqual(Object.keys(r).sort(), [...REDUCED_LEG_KEYS].sort());
    assert.deepEqual(r, { status: 'done', score: 7, timeMs: 42_000, finishReason: 'completed', answeredCount: 10 });
    assert.equal(isReducedLeg(r as unknown as Record<string, unknown>), true);
    assert.equal(isReducedLeg(fullLeg(1) as unknown as Record<string, unknown>), false);
  });

  test('scrubDuelState: rakibin bölümü (cevaplar dahil) ve sonuç değişmez', () => {
    const S = 'uidSilinen00000000000001', R = 'uidRakip0000000000000002';
    const d: DuelState = {
      pairKey: pairKey(S, R), uidA: S, uidB: R, category: 'general', status: 'completed',
      createdAtMs: 1, expiresAtMs: 2, questions: [], legs: { [S]: fullLeg(9), [R]: fullLeg(4) },
      result: { winnerUid: S, scores: { [S]: 9, [R]: 4 }, times: { [S]: 40_000, [R]: 50_000 } },
      cancelledBy: null, resolvedAtMs: 3,
    };
    const t = newDeletedToken();
    const out = scrubDuelState(d, S, t, 9)!;
    assert.deepEqual(out.legs[R], d.legs[R]);
    assert.deepEqual(out.result!.scores, { [t]: 9, [R]: 4 });
    assert.ok(!('answers' in out.legs[t]) && !('startedAtMs' in out.legs[t]));
  });

  test('önceden arındırılmış (eski biçim) oturum: yalnızca deleted_ bölümü sadeleşir; idempotent', () => {
    const t = newDeletedToken();
    const old = { legs: { [t]: fullLeg(3), uidRakip: fullLeg(8) }, other: 'x' };
    const once = reduceDeletedLegs(old)!;
    assert.deepEqual(once.legs.uidRakip, old.legs.uidRakip);
    assert.equal(isReducedLeg(once.legs[t] as unknown as Record<string, unknown>), true);
    assert.equal(once.other, 'x');
    assert.equal(reduceDeletedLegs(once), null);
    assert.deepEqual(Object.keys(duelLegsToReduce(old)), [t]);
    assert.deepEqual(duelLegsToReduce(once), {});
    assert.deepEqual(duelLegsToReduce({}), {});
  });
});

describe('4) Herkese açık profil zaman alanları', () => {
  test('izinli alan listesi zaman alanı içermez; geçiş yalnızca 3 alanı hedefler', () => {
    for (const f of REMOVED_PUBLIC_PROFILE_FIELDS) assert.ok(!(PUBLIC_PROFILE_FIELDS as readonly string[]).includes(f));
    assert.deepEqual([...REMOVED_PUBLIC_PROFILE_FIELDS], ['createdAt', 'updatedAt', 'streakDay']);
    assert.deepEqual(profileFieldsToRemove({ username: 'a', createdAt: 1, updatedAt: 2, streakDay: '3', totalXp: 5 }), ['createdAt', 'updatedAt', 'streakDay']);
    assert.deepEqual(profileFieldsToRemove({ username: 'a', totalXp: 5 }), []);
  });

  test('kayıt ve XP yazımı herkese açık profile zaman alanı yazmaz; özel kayıtta tarih korunur', () => {
    const acc = src('src/callable/account.ts');
    const reg = slice(acc, 'export const completeRegistration', 'export const updateProfile');
    const pub = reg.slice(reg.indexOf('tx.set(col.publicProfiles()'));
    const pubBlock = pub.slice(0, pub.indexOf('});'));
    for (const f of REMOVED_PUBLIC_PROFILE_FIELDS) assert.ok(!new RegExp(`\\b${f}:`).test(pubBlock), `kayıt: ${f}`);
    const priv = reg.slice(reg.indexOf('tx.set(uRef'), reg.indexOf('tx.set(col.publicProfiles()'));
    assert.match(priv, /createdAt: ts/);
    const utx = src('src/lib/userTx.ts');
    const p2 = utx.slice(utx.indexOf('col.publicProfiles().doc(this.uid)'));
    const block2 = p2.slice(0, p2.indexOf('{ merge: true }'));
    for (const f of REMOVED_PUBLIC_PROFILE_FIELDS) assert.ok(!new RegExp(`\\b${f}:`).test(block2), `UserTx: ${f}`);
    assert.match(block2, /streak: this\.user\.streak\.current/);
  });

  test('hiçbir istemci, sorgu veya indeks kaldırılan alanları kullanmaz', () => {
    const repo = src('../app/lib/services/repo.dart');
    for (const f of REMOVED_PUBLIC_PROFILE_FIELDS) {
      const uses = [...repo.matchAll(/collection\('publicProfiles'\)[^;]*;/g)].filter((m) => m[0].includes(`'${f}'`));
      assert.equal(uses.length, 0, f);
    }
    const idx = src('../firestore.indexes.json');
    const pp = JSON.parse(idx).indexes.filter((i: { collectionGroup: string }) => i.collectionGroup === 'publicProfiles');
    for (const i of pp) for (const f of i.fields) assert.ok(!(REMOVED_PUBLIC_PROFILE_FIELDS as readonly string[]).includes(f.fieldPath));
  });

  test('geçiş scripti: varsayılan dry-run; yazma yalnızca opts.apply ile ve yalnızca update', () => {
    const s = src('scripts/privacy-cleanup.ts');
    const main = s.slice(s.indexOf('async function main'));
    assert.match(main, /const apply = process\.argv\.includes\('--apply'\)/);
    const run = slice(s, 'export async function runPrivacyCleanup', 'async function main');
    const applyBlock = run.slice(run.indexOf('if (opts.apply)'));
    assert.match(applyBlock, /batch\.update\(w\.ref, w\.patch\)/);
    const beforeApply = run.slice(0, run.indexOf('if (opts.apply)'));
    assert.ok(!/\.(set|update|delete|create|commit)\(/.test(beforeApply.replace(/FieldValue\.delete\(\)/g, '')), 'apply dışında yazma yok');
    assert.ok(!/\.delete\(\)\s*;/.test(s.replace(/FieldValue\.delete\(\)/g, '')), 'belge silme yok');
  });
});

describe('5) Teslim kanıtları ve 6) denetim kayıtları', () => {
  test('silmede talebe silinme tarihi + kanıt saklama işareti; dosya silinmez; Storage çağrısı yok', () => {
    const acc = src('src/callable/account.ts');
    const del = acc.slice(acc.indexOf('export const deleteAccount'));
    assert.match(del, /userDeletedAt: FieldValue\.serverTimestamp\(\)/);
    assert.match(del, /proofRetentionReview: 'pendingLegalDecision'/);
    assert.ok(!/storage\(\)|\.bucket\(|\.file\(/.test(del), 'hesap silme Storage dosyasına dokunmamalı');
  });

  test('denetim kayıtları değiştirilmez/silinmez; ayrı not uid içermez ve tekrar denemede korunur', () => {
    const acc = src('src/callable/account.ts');
    const del = acc.slice(acc.indexOf('export const deleteAccount'));
    assert.match(del, /col\.adminAudit\(\)\.where\('target', '==', uid\)\.get\(\)/);
    assert.ok(!/adminAudit\(\)[^;]*\.(update|set|delete)\(/.test(del), 'adminAudit yazılmamalı');
    assert.match(del, /\.create\(\{ auditId: a\.id, subjectDeleted: true, at: FieldValue\.serverTimestamp\(\) \}\)/);
    assert.match(del, /e\?\.code !== 6/);
  });

  test('sahipsiz kanıt kaydı: yalnızca yönetici, yalnızca geçerli yol; bağlantı/anahtar yazılmaz', () => {
    const adm = src('src/callable/admin.ts');
    const fn = slice(adm, 'export const adminRecordOrphanProof', 'export const adminUpdateClaim');
    assert.match(fn, /requireAdmin\(req\)/);
    assert.match(fn, /audit\(adminUid, 'orphan_proof', claimId, \{ proofPath \}\)/);
    const all = ['src/callable/admin.ts', 'src/callable/account.ts'].map(src).join('\n');
    assert.ok(!/getDownloadURL|getSignedUrl|downloadTokens|alt=media/.test(all));
  });

  test('gerekçe sınırı sunucuda 3–200 (yönetici paneliyle aynı)', () => {
    assert.match(src('src/callable/admin.ts'), /str\(d\.reason, 'Erişim gerekçesi', 3, 200\)/);
    assert.match(src('../admin/lib/access_reason.dart'), /accessReasonMin = 3;[\s\S]*accessReasonMax = 200;/);
  });
});
