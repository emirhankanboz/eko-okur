/** Aşama 2.5 kalan teknik işler (2026-12-03, 4. oturum) — birim/kaynak denetimleri. */
import { describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { SCHEDULED_RETENTION_CRON, SCHEDULED_RETENTION_ENABLED, SCHEDULED_RETENTION_TZ } from '../../src/lib/scheduledRetention';

const read = (p: string) => readFileSync(resolve(process.cwd(), p), 'utf8').replace(/\r\n/g, '\n');

describe('Zamanlanmış saklama görevi — KAPALI ve dağıtılmaz', () => {
  test('bayrak kapalı; aylık zamanlama; index.ts dışa aktarmaz; zamanlama tanımı başka yerde kullanılmaz', () => {
    assert.equal(SCHEDULED_RETENTION_ENABLED, false);
    assert.equal(SCHEDULED_RETENTION_CRON, '0 3 1 * *');
    assert.equal(SCHEDULED_RETENTION_TZ, 'Europe/Istanbul');
    const idx = read('src/index.ts');
    assert.ok(!idx.includes('scheduledRetention'), 'index.ts zamanlanmış görevi dışa aktarmamalı');
    assert.ok(!/onSchedule|pubsub\.schedule/.test(idx));
    const s = read('src/lib/scheduledRetention.ts');
    assert.ok(s.includes('if (!SCHEDULED_RETENTION_ENABLED) return;'));
  });
});

describe('Salt okunur araçlar', () => {
  test('koşul etkinleştirme dry-run\'ında yazma/silme yok', () => {
    const s = read('scripts/terms-activation-dry-run.ts').replace(/\/\*\*[\s\S]*?\*\//g, '');
    for (const bad of ['.set(', '.update(', '.delete(', '.create(', 'recursiveDelete', 'batch(', 'bulkWriter', 'runTransaction', '--apply', 'writeFile'])
      assert.ok(!s.includes(bad), bad);
  });
});

describe('Aday dizin yapılandırması', () => {
  test('aktif dosyayla aynı + yalnızca duels/opponentDeleted istisnası; firebase.json aktif dosyayı kullanır', () => {
    const active = JSON.parse(read('../firestore.indexes.json'));
    const cand = JSON.parse(read('../firestore.indexes.candidate.json'));
    assert.deepEqual(cand.indexes, active.indexes);
    const extra = cand.fieldOverrides.filter((o: any) => !active.fieldOverrides.some((a: any) => JSON.stringify(a) === JSON.stringify(o)));
    assert.deepEqual(extra, [
      { collectionGroup: 'duels', fieldPath: 'opponentDeleted', indexes: [{ order: 'ASCENDING', queryScope: 'COLLECTION' }, { order: 'ASCENDING', queryScope: 'COLLECTION_GROUP' }] },
    ]);
    assert.equal(cand.fieldOverrides.length, active.fieldOverrides.length + 1);
    assert.ok(!cand.fieldOverrides.some((o: any) => o.ttl), 'TTL yok');
    assert.equal(JSON.parse(read('../firebase.json')).firestore.indexes, 'firestore.indexes.json');
  });
});

describe('Kitap reddi — sunucu kaynağı', () => {
  test('ret açıklaması kategori kuralıyla doğrulanır; kategori belgeye yazılır', () => {
    const a = read('src/callable/admin.ts');
    assert.ok(a.includes("const reason = decision === 'reject' ? optionalReason(d.reason, reasonCode) : null;"));
    assert.ok(read('src/callable/books.ts').includes('rejectReasonCode: reasonCode'));
  });
});
