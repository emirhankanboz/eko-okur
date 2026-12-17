/**
 * Hesap silme (düello kimlik arındırma) ve onay dili — saf mantık + kaynak düzeyi denetimler (2026-11-27).
 * Uçtan uca davranış: test/integration/account-deletion.test.ts (izole emulator).
 */
import { describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import {
  DELETED_PREFIX,
  deletedOpponentCardPatch,
  involves,
  newDeletedToken,
  scrubDuelState,
} from '../../src/lib/accountDeletion';
import { LEGAL_TEXT_LANGUAGES, parseLegalLanguage } from '../../src/lib/legal';
import { DuelLeg, DuelState, pairKey } from '../../src/lib/rules';

// content-guard.test.ts ile aynı: testler functions/ klasöründen çalıştırılır.
const src = (p: string) => readFileSync(resolve(process.cwd(), 'src', p), 'utf8').replace(/\r\n/g, '\n');

const S = 'uidSilinecekKullanici01';
const R = 'uidRakipKullanici000002';

function leg(status: DuelLeg['status'], score = 0, timeMs: number | null = null): DuelLeg {
  return {
    status,
    startedAtMs: status === 'not_started' ? null : 1_000,
    answeredCount: status === 'done' ? 10 : 0,
    answers: Array(10).fill(status === 'done' ? 0 : null),
    score,
    timeMs,
    finishReason: status === 'done' ? 'completed' : null,
  };
}

function duel(over: Partial<DuelState> = {}): DuelState {
  return {
    pairKey: pairKey(S, R),
    uidA: S,
    uidB: R,
    category: 'general',
    status: 'open',
    createdAtMs: 1_000,
    expiresAtMs: 9_999_999_999_999,
    questions: [],
    legs: { [S]: leg('not_started'), [R]: leg('not_started') },
    result: null,
    cancelledBy: null,
    resolvedAtMs: null,
    ...over,
  };
}

const completed = () =>
  duel({
    status: 'completed',
    legs: { [S]: leg('done', 9, 40_000), [R]: leg('done', 4, 50_000) },
    result: { winnerUid: S, scores: { [S]: 9, [R]: 4 }, times: { [S]: 40_000, [R]: 50_000 } },
    resolvedAtMs: 2_000,
  });

describe('scrubDuelState: silinen kullanıcının kimliği her alandan kaldırılır', () => {
  for (const [name, make] of [
    ['tamamlanmış', completed],
    ['bekleyen (iki bölüm de başlamamış)', () => duel()],
    ['aktif (rakip bölümünü bitirmiş)', () => duel({ legs: { [S]: leg('not_started'), [R]: leg('done', 7, 30_000) } })],
    ['iptal edilmiş (silinen kullanıcı iptal etmiş)', () => duel({ status: 'cancelled', cancelledBy: S, resolvedAtMs: 3_000 })],
    ['süresi dolmuş (voided)', () => duel({ status: 'voided', resolvedAtMs: 4_000 })],
  ] as const) {
    test(`${name}: uid hiçbir yerde kalmaz, rakip uid'si ve verileri korunur`, () => {
      const d = make();
      const token = newDeletedToken();
      const out = scrubDuelState(d, S, token, 5_000)!;
      const json = JSON.stringify(out);
      assert.ok(!json.includes(S), 'silinen uid kalmamalı');
      assert.ok(json.includes(R), 'rakip uid korunmalı');
      assert.equal(involves(out, S), false);
      assert.equal(out.uidA, token);
      assert.equal(out.uidB, R);
      assert.equal(out.pairKey, pairKey(token, R));
      assert.deepEqual(out.legs[R], d.legs[R], 'rakibin bölümü aynen kalır');
      // 2026-11-27 veri azaltma: silinen tarafın bölümünde YALNIZCA durum/puan/süre/bitiş nedeni/cevap sayısı kalır.
      const s0 = d.legs[S];
      assert.deepEqual(out.legs[token], {
        status: s0.status,
        score: s0.score,
        timeMs: s0.timeMs,
        finishReason: s0.finishReason,
        answeredCount: s0.answeredCount,
      }, 'silinen tarafın puan/süresi takma kimlikle, cevapları ve başlama zamanı OLMADAN kalır');
      assert.ok(!('answers' in out.legs[token]) && !('startedAtMs' in out.legs[token]));
      assert.deepEqual(out.questions, d.questions);
      assert.equal(out.participantDeleted, true);
    });
  }

  test('tamamlanmış düello: sonuç, skorlar ve süreler değişmez; kazanan takma kimliğe taşınır', () => {
    const token = newDeletedToken();
    const out = scrubDuelState(completed(), S, token, 5_000)!;
    assert.equal(out.status, 'completed');
    assert.equal(out.result!.winnerUid, token);
    assert.deepEqual(out.result!.scores, { [token]: 9, [R]: 4 });
    assert.deepEqual(out.result!.times, { [token]: 40_000, [R]: 50_000 });
    assert.equal(out.resolvedAtMs, 2_000);
    assert.equal(out.closedReason, null);
    // Rakip kazandıysa kazanan uid aynen kalır
    const c2 = completed();
    c2.result!.winnerUid = R;
    assert.equal(scrubDuelState(c2, S, token, 5_000)!.result!.winnerUid, R);
    // Berabere (null) aynen kalır
    const c3 = completed();
    c3.result!.winnerUid = null;
    assert.equal(scrubDuelState(c3, S, token, 5_000)!.result!.winnerUid, null);
  });

  test("açık düello iptal edilir (participantDeleted); kapalı düellonun durumu değişmez", () => {
    const open = scrubDuelState(duel({ legs: { [S]: leg('in_progress'), [R]: leg('done', 7, 1) } }), S, newDeletedToken(), 7_000)!;
    assert.equal(open.status, 'cancelled');
    assert.equal(open.closedReason, 'participantDeleted');
    assert.equal(open.cancelledBy, null);
    assert.equal(open.resolvedAtMs, 7_000);
    assert.equal(open.result, null, 'iptal → sonuç/istatistik üretmez');
    const t = newDeletedToken();
    const cancelled = scrubDuelState(duel({ status: 'cancelled', cancelledBy: S, resolvedAtMs: 3_000 }), S, t, 7_000)!;
    assert.equal(cancelled.status, 'cancelled');
    assert.equal(cancelled.cancelledBy, t);
    assert.equal(cancelled.resolvedAtMs, 3_000);
    const rCancelled = scrubDuelState(duel({ status: 'cancelled', cancelledBy: R, resolvedAtMs: 3_000 }), S, t, 7_000)!;
    assert.equal(rCancelled.cancelledBy, R);
    const voided = scrubDuelState(duel({ status: 'voided', resolvedAtMs: 4_000 }), S, t, 7_000)!;
    assert.equal(voided.status, 'voided');
    assert.equal(voided.resolvedAtMs, 4_000);
  });

  test('idempotent: zaten arındırılmış (uid içermeyen) düello için null döner', () => {
    const once = scrubDuelState(completed(), S, newDeletedToken(), 1)!;
    assert.equal(scrubDuelState(once, S, newDeletedToken(), 2), null);
  });

  test('takma kimlik rastgeledir, uid içermez ve her çağrıda farklıdır', () => {
    const a = newDeletedToken();
    const b = newDeletedToken();
    assert.ok(a.startsWith(DELETED_PREFIX) && b.startsWith(DELETED_PREFIX));
    assert.notEqual(a, b);
    assert.match(a, /^deleted_[0-9a-f]{24}$/);
    assert.ok(!a.includes(S));
  });

  test('rakip kartı yaması: kimlik alanları null + opponentDeleted; skor/sonuç alanlarına dokunmaz', () => {
    const p = deletedOpponentCardPatch(123, false);
    assert.deepEqual(p, {
      opponentUid: null,
      opponentUsername: null,
      opponentDisplayName: null,
      opponentAvatarId: null,
      opponentDeleted: true,
      opponentDeletedAtMs: 123, // K11: ilk silinme zamanı (2026-12-03)
      updatedAtMs: 123,
    });
    for (const k of ['myScore', 'oppScore', 'outcome', 'myTimeMs', 'oppTimeMs', 'myLegStatus'])
      assert.ok(!(k in p), `${k} yamada olmamalı`);
    assert.equal(deletedOpponentCardPatch(1, true).overallStatus, 'cancelled');
  });
});

describe('Onay dili doğrulaması (parseLegalLanguage)', () => {
  test("yalnızca 'tr' ve 'en' kabul edilir; gönderilmeyen dil undefined kalır (uydurulmaz)", () => {
    assert.deepEqual([...LEGAL_TEXT_LANGUAGES], ['tr', 'en']);
    assert.equal(parseLegalLanguage('tr'), 'tr');
    assert.equal(parseLegalLanguage('en'), 'en');
    assert.equal(parseLegalLanguage(undefined), undefined);
    assert.equal(parseLegalLanguage(null), undefined);
  });

  test('geçersiz değerler invalid-argument (fieldInvalid, alan textLanguage) ile reddedilir', () => {
    for (const v of ['', 'TR', 'EN', 'en_GB', 'de', ' tr', 1, true, {}, ['tr']]) {
      assert.throws(
        () => parseLegalLanguage(v),
        (e: { code?: string; details?: { reason?: string; params?: { field?: string } } }) =>
          e.code === 'invalid-argument' && e.details?.reason === 'fieldInvalid' && e.details?.params?.field === 'textLanguage',
        `${JSON.stringify(v)} reddedilmeli`,
      );
    }
  });
});

describe('Kaynak denetimi: silinmekte olan kullanıcı için veri yeniden oluşmaz', () => {
  test('startDuel herkese açık profilleri transaction İÇİNDE okur (silme ile yarış güvenli)', () => {
    const s = src('callable/duels.ts');
    const start = s.slice(s.indexOf('export const startDuel'), s.indexOf('export const cancelDuel'));
    const tx = start.slice(start.indexOf('db.runTransaction'));
    assert.match(tx, /tx\.getAll\(\s*lockRef,\s*col\.publicProfiles\(\)\.doc\(uid\),\s*col\.publicProfiles\(\)\.doc\(toUid\)/);
    assert.ok(!/publicProfiles\(\)\.doc\(uid\)\.get\(\)/.test(start), 'transaction dışı profil okuması kalmamalı');
  });

  test('silme yolundaki uzlaştırma, aynı çiftin önceden silinmiş kilidine rağmen çalışır (normal akış değişmez)', () => {
    const s = src('callable/duels.ts');
    const fn = s.slice(s.indexOf('export async function reconcileStoredDuel'), s.indexOf('export const startDuel'));
    assert.match(fn, /tx\.get\(col\.duelLocks\(\)\.doc\(d\.pairKey\)\)/);
    assert.match(fn, /persistReconciled\(tx, duelId, d, r\.state, now, lock\.exists\)/);
    assert.match(s, /lockExists = true,/);
    assert.match(s, /if \(state\.status !== 'open' && lockExists\)/);
  });

  test('respondFriendRequest iki tarafın herkese açık profilini transaction içinde doğrular', () => {
    const s = src('callable/friends.ts');
    const fn = s.slice(s.indexOf('export const respondFriendRequest'), s.indexOf('export const cancelFriendRequest'));
    assert.match(fn, /tx\.getAll\(col\.publicProfiles\(\)\.doc\(r\.from\), col\.publicProfiles\(\)\.doc\(uid\)\)/);
  });

  test('UserTx, updateProfile ve updateConsent silme işaretli profile yazmaz', () => {
    assert.match(src('lib/userTx.ts'), /if \(data\.accountDeletion\) throw appError\('failed-precondition', 'profileNotFound'\)/);
    const acc = src('callable/account.ts');
    const up = acc.slice(acc.indexOf('export const updateProfile'), acc.indexOf('export const updateConsent'));
    assert.match(up, /uSnap\.data\(\)!\.accountDeletion/);
    const uc = acc.slice(acc.indexOf('export const updateConsent'), acc.indexOf('export const dailyCheckIn'));
    assert.match(uc, /u\.data\(\)!\.accountDeletion/);
    assert.ok(!/\.set\(/.test(uc), 'updateConsent birleştirme (set merge) ile belge OLUŞTURMAMALI');
  });

  test('updateConsent KVKK aydınlatma kaydına dokunmaz; dil gönderilmezse eski dil yeni karara bağlanmaz', () => {
    const acc = src('callable/account.ts');
    const uc = acc.slice(acc.indexOf('export const updateConsent'), acc.indexOf('export const dailyCheckIn'));
    assert.ok(!/kvkkNotice/.test(uc.replace(/\/\*\*[\s\S]*?\*\//, '')), 'aydınlatma alanları güncellenmemeli');
    assert.match(uc, /'consents\.explicitConsentLanguage': explicitConsentLanguage \?\? FieldValue\.delete\(\)/);
  });

  test('deleteAccount sırası: işaretleme → talepler → düellolar → silme → Auth; Auth hatası tekrar denemede tolere edilir', () => {
    const acc = src('callable/account.ts');
    const fn = acc.slice(acc.indexOf('export const deleteAccount'));
    const order = [
      'accountDeletion: { startedAt',
      'col.rewardClaims().where',
      'scrubUserDuels(uid, reconcileStoredDuel)',
      "col.friendRequests().where('from'",
      'db.recursiveDelete(userRef(uid))',
      'auth.deleteUser(uid)',
    ].map((m) => fn.indexOf(m));
    assert.ok(order.every((i) => i >= 0), `eksik adım: ${order}`);
    assert.deepEqual([...order].sort((a, b) => a - b), order);
    assert.match(fn, /auth\/user-not-found/);
    // Kullanıcı adı rezervasyonu yalnızca hâlâ bu kullanıcıya aitse silinir (tekrar denemede başkasınınki silinmez)
    assert.match(fn, /nameSnap\.data\(\)!\.uid === uid/);
  });

  test('completeRegistration Auth hesabı silinmiş kullanıcının profilini yeniden oluşturmaz', () => {
    const acc = src('callable/account.ts');
    const fn = acc.slice(acc.indexOf('export const completeRegistration'), acc.indexOf('export const updateProfile'));
    assert.match(fn, /auth\.getUser\(uid\)/);
  });
});
