/** D3 (2026-11-30): TTL altyapısı — varsayılan KAPALI, yalnızca quiz/oyun oturumları. */
import { describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { existsSync, readdirSync, readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { SESSION_TTL_FIELD, sessionTtlDays, sessionTtlField } from '../../src/lib/ttl';

const read = (p: string) => readFileSync(resolve(process.cwd(), p), 'utf8').replace(/\r\n/g, '\n');

describe('D3 — oturum TTL altyapısı', () => {
  test('varsayılan ve geçersiz yapılandırma KAPALI (alan yazılmaz)', () => {
    for (const raw of [undefined, '', ' ', '0', '-1', '1.5', 'abc', '3651', '99999', '7d']) {
      assert.equal(sessionTtlDays(raw), null, String(raw));
    }
    assert.deepEqual(sessionTtlField(0, ''), {});
  });

  test('geçerli gün sayısında deleteAt = şimdi + gün (en az 1 gün: geçerli oturum asla silinemez)', () => {
    assert.equal(sessionTtlDays('1'), 1);
    assert.equal(sessionTtlDays(' 30 '), 30);
    assert.equal(sessionTtlDays('3650'), 3650);
    const f = sessionTtlField(1_000_000, '7');
    assert.deepEqual(Object.keys(f), [SESSION_TTL_FIELD]);
    assert.equal(f[SESSION_TTL_FIELD].toMillis(), 1_000_000 + 7 * 86_400_000);
    assert.ok(86_400_000 > 30 * 60_000, '1 gün > en uzun oturum geçerliliği (30 dk)');
  });

  test('TTL alanı YALNIZCA quiz/oyun oturumu oluşturulurken kullanılır; mevcut expiresAt anlamı değişmez', () => {
    const files = readdirSync(resolve(process.cwd(), 'src/callable')).filter((f) => f.endsWith('.ts'));
    const users = files.filter((f) => read(`src/callable/${f}`).includes('sessionTtlField('));
    assert.deepEqual(users.sort(), ['game.ts', 'quiz.ts']);
    assert.match(read('src/callable/quiz.ts'), /expiresAt: Timestamp\.fromMillis\(now \+ QUIZ\.sessionTtlMs\),\n\s+\.\.\.sessionTtlField\(now\)/);
    assert.match(read('src/callable/game.ts'), /expiresAt: Timestamp\.fromMillis\(Date\.now\(\) \+ GAME\.maxSubmitDelayMs\),\n\s+\.\.\.sessionTtlField\(Date\.now\(\)\)/);
    for (const lib of readdirSync(resolve(process.cwd(), 'src/lib')).filter((f) => f.endsWith('.ts') && f !== 'ttl.ts')) {
      assert.ok(!read(`src/lib/${lib}`).includes('sessionTtlField('), lib);
    }
  });

  test('hiçbir ortam dosyası TTL\'yi etkinleştirmez; TTL politikası/indeks tanımı yok', () => {
    for (const f of ['.env', '.env.local', '.env.demo-eko-okur', '.env.your-firebase-project-id', '.env.prod']) {
      if (existsSync(resolve(process.cwd(), f))) assert.ok(!read(f).includes('EKO_SESSION_TTL_DAYS'), f);
    }
    const idx = read('../firestore.indexes.json');
    assert.ok(!/ttl/i.test(idx), 'TTL yapılandırması indeks dosyasında yok');
    assert.ok(!read('../firebase.json').includes('EKO_SESSION_TTL_DAYS'));
  });
});
