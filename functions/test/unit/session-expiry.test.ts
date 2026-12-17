/** Yarım oturum kapatma (2026-11-30): saf kural + kaynak denetimi (dry-run yazmaz, zamanlanmış görev yok, düello kapsam dışı). */
import { describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { Timestamp } from 'firebase-admin/firestore';
import { EXPIRY_GRACE_MS, expiryPatch, isExpiredActiveSession, SWEEP_COLLECTIONS } from '../../src/lib/sessionExpiry';
import { GAME, QUIZ } from '../../src/config';
import { retentionDeleteAtMs } from '../../src/lib/retention';

const read = (p: string) => readFileSync(resolve(process.cwd(), p), 'utf8').replace(/\r\n/g, '\n');
const T = Date.UTC(2026, 10, 30, 12);

describe('Yarım oturum kapatma — kural', () => {
  test('geçerlilik süreleri değişmedi (quiz 30 dk, oyun 10 dk); pay 5 dk', () => {
    assert.equal(QUIZ.sessionTtlMs, 30 * 60 * 1000);
    assert.equal(GAME.maxSubmitDelayMs, 10 * 60 * 1000);
    assert.equal(EXPIRY_GRACE_MS, 5 * 60 * 1000);
  });

  test('yalnızca aktif + süresi ve payı geçmiş oturum', () => {
    const exp = Timestamp.fromMillis(T);
    assert.equal(isExpiredActiveSession({ status: 'active', expiresAt: exp }, T + EXPIRY_GRACE_MS + 1), true);
    assert.equal(isExpiredActiveSession({ status: 'active', expiresAt: exp }, T + EXPIRY_GRACE_MS), false);
    assert.equal(isExpiredActiveSession({ status: 'active', expiresAt: exp }, T - 1), false);
    for (const status of ['completed', 'expired', 'rejected', undefined])
      assert.equal(isExpiredActiveSession({ status, expiresAt: exp }, T + 3_600_000), false, String(status));
    assert.equal(isExpiredActiveSession({ status: 'active' }, T + 3_600_000), false, 'expiresAt yoksa dokunulmaz');
    assert.equal(isExpiredActiveSession(undefined, T), false);
  });

  test('terminal durumlar mevcut modelle aynı; kapanan oturum 30 günlük taslak saklamaya girebilir (yazım KAPALI)', () => {
    assert.equal(expiryPatch('quiz').status, 'expired');
    const g = expiryPatch('game');
    assert.equal(g.status, 'rejected');
    assert.deepEqual(g.result, { rejected: true, reason: 'expired', points: 0, xpAwarded: 0 });
    assert.equal(retentionDeleteAtMs('quizSession', { status: 'expired', startMs: T }), T + 30 * 86_400_000);
    assert.equal(retentionDeleteAtMs('gameSession', { status: 'rejected', startMs: T }), T + 30 * 86_400_000);
    assert.equal(retentionDeleteAtMs('quizSession', { status: 'active', startMs: T }), null);
    // Mevcut gönderim kodu aynı terminal durumları yazıyor (modelle uyum).
    assert.match(read('src/callable/quiz.ts'), /tx\.update\(ref, \{ status: 'expired' \}\)/);
    assert.match(read('src/callable/game.ts'), /if \(elapsed > GAME\.maxSubmitDelayMs\) return reject\('expired'\);/);
  });
});

describe('Yarım oturum kapatma — kaynak denetimi', () => {
  test('dry-run betiği her zaman apply:false; yazma çağrısı ve --apply yok', () => {
    const s = read('scripts/expire-sessions-dry-run.ts').replace(/\/\*\*[\s\S]*?\*\//g, '');
    assert.match(s, /sweepExpiredSessions\(getFirestore\(\), \{ apply: false \}\)/);
    for (const bad of ['apply: true', '--apply', '.set(', '.update(', '.delete(', 'runTransaction']) assert.ok(!s.includes(bad), bad);
  });

  test('zamanlanmış görev ve yeni fonksiyon dışa aktarımı YOK; düello oturumları kapsam dışı', () => {
    const idx = read('src/index.ts');
    assert.ok(!/sweepExpiredSessions|onSchedule|pubsub\.schedule/.test(idx));
    assert.ok(!/onSchedule|pubsub/.test(read('src/lib/sessionExpiry.ts')));
    assert.deepEqual(Object.values(SWEEP_COLLECTIONS), ['quizSessions', 'gameSessions']);
    assert.ok(!read('src/lib/sessionExpiry.ts').includes("collection('duel"));
  });

  test('kapatma her oturumu kendi transaction\'ında yeniden denetler (yarış güvenliği)', () => {
    const s = read('src/lib/sessionExpiry.ts');
    assert.match(s, /const fresh = await tx\.get\(d\.ref\);\n\s+\/\/ Yarış[^\n]*\n\s+if \(!isExpiredActiveSession\(fresh\.data\(\), nowMs\)\) return false;/);
  });
});
