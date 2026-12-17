/** T-3 (2026-11-30): saklama süresi altyapısı — ETKİN DEĞİL; dry-run salt okunur. */
import { describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import {
  DELETION_AUDIT_ACTIONS,
  OUT_OF_FIRESTORE_RETENTION,
  RETENTION_FIELD,
  RETENTION_RULES,
  RETENTION_WRITE_ENABLED,
  retentionDeleteAtMs,
  retentionField,
} from '../../src/lib/retention';

const read = (p: string) => readFileSync(resolve(process.cwd(), p), 'utf8').replace(/\r\n/g, '\n');
const DAY = 86_400_000;
const T0 = Date.UTC(2026, 10, 30);

describe('T-3 — saklama süreleri (taslak) ve kapalı yazım', () => {
  test('onaylanan taslak süreler; hukukçu onayı gerekenler işaretli', () => {
    const days = Object.fromEntries(Object.entries(RETENTION_RULES).map(([k, r]) => [k, r.days]));
    // 2026-12-03: imha/redaksiyon kayıtları (3 yıl) ve silinen kullanıcının düello kayıtları (1 yıl) eklendi; yıl kuralları
    // takvim yılıyla hesaplanır (nominal gün gösterim içindir).
    assert.deepEqual(days, {
      quizSession: 30,
      gameSession: 30,
      userReport: 365,
      adminAudit: 365,
      deletionRecord: 1095,
      auditRedaction: 1095,
      destructionLog: 1095,
      rewardClaim: 730,
      deletedDuelSession: 365,
      deletedDuelCard: 365,
    });
    for (const k of ['userReport', 'adminAudit', 'deletionRecord', 'auditRedaction', 'destructionLog', 'rewardClaim', 'deletedDuelSession', 'deletedDuelCard'] as const)
      assert.equal(RETENTION_RULES[k].legalReview, true, k);
    assert.deepEqual(OUT_OF_FIRESTORE_RETENTION, { securityLogsDays: 90, productionBackupsDays: 30 });
  });

  test('hesap ömrü boyunca tutulan veriler süreli DEĞİL (ledger, bookKeys, kitaplar, profil, arkadaşlık, dönemler)', () => {
    const cols = Object.values(RETENTION_RULES).map((r) => r.collection);
    // 2026-12-03 (K11): duelSessions artık YALNIZCA silinmiş katılımcılı kayıtlarda (requiredFlag) süreli; diğer düellolar
    // ve tekrar-istek kayıtları (K18) hesap ömrü boyunca.
    for (const c of ['ledger', 'bookKeys', 'books', 'users', 'publicProfiles', 'friends', 'periods', 'requests', 'usernames'])
      assert.ok(!cols.includes(c), c);
    assert.equal(RETENTION_RULES.deletedDuelSession.requiredFlag, 'participantDeleted');
  });

  test('OTOMATİK SİLME KAPALI: varsayılan yazım kapalı → hiçbir alan yazılmaz', () => {
    assert.equal(RETENTION_WRITE_ENABLED, false);
    assert.deepEqual(retentionField('quizSession', { status: 'completed', startMs: T0 }), {});
    // Saf davranış (yalnızca test): açık olsaydı tamamlanmış oturum 30 gün sonra.
    assert.deepEqual(retentionField('quizSession', { status: 'completed', startMs: T0 }, true), { [RETENTION_FIELD]: T0 + 30 * DAY });
  });

  test('aktif/bekleyen kayıt, zaman olmayan kayıt ve yasal kilit HİÇBİR ZAMAN silinebilir sayılmaz', () => {
    for (const status of ['active', undefined, 'expired_unknown']) assert.equal(retentionDeleteAtMs('quizSession', { status, startMs: T0 }), null);
    assert.equal(retentionDeleteAtMs('gameSession', { status: 'active', startMs: T0 }), null);
    assert.equal(retentionDeleteAtMs('gameSession', { status: 'rejected', startMs: T0 }), T0 + 30 * DAY);
    assert.equal(retentionDeleteAtMs('rewardClaim', { status: 'pending', startMs: T0 }), null);
    assert.equal(retentionDeleteAtMs('userReport', { status: 'open', startMs: T0 }), null);
    assert.equal(retentionDeleteAtMs('userReport', { status: 'resolved', startMs: T0 }), T0 + 365 * DAY);
    assert.equal(retentionDeleteAtMs('quizSession', { status: 'completed', startMs: null }), null);
    assert.equal(retentionDeleteAtMs('rewardClaim', { status: 'completed', startMs: T0, onHold: true }), null);
    assert.equal(retentionDeleteAtMs('adminAudit', { startMs: T0, onHold: true }), null);
  });

  test('hesap silme denetim kayıtları genel denetim süresine TABİ DEĞİL (ayrı, ≥3 yıl politika)', () => {
    assert.deepEqual(DELETION_AUDIT_ACTIONS, ['delete_user']);
    assert.equal(retentionDeleteAtMs('adminAudit', { startMs: T0, action: 'delete_user' }), null);
    assert.equal(retentionDeleteAtMs('adminAudit', { startMs: T0, action: 'delete_book' }), T0 + 365 * DAY);
    assert.ok(RETENTION_RULES.deletionRecord.days >= 3 * 365);
  });
});

describe('T-3 — kaynak denetimi: etkinleştirme ve silme kodu yok', () => {
  test('dry-run aracında yazma/silme çağrısı ve --apply YOK', () => {
    const s = read('scripts/retention-dry-run.ts').replace(/\/\*\*[\s\S]*?\*\//g, '');
    for (const bad of ['.set(', '.update(', '.delete(', '.create(', 'recursiveDelete', 'batch(', 'bulkWriter', 'runTransaction', '--apply'])
      assert.ok(!s.includes(bad), bad);
  });

  test('saklama alanı hiçbir fonksiyonda yazılmıyor; TTL politikası/indeks alanı tanımlı değil', () => {
    for (const f of ['src/callable/quiz.ts', 'src/callable/game.ts', 'src/callable/market.ts', 'src/callable/social.ts', 'src/callable/admin.ts'])
      assert.ok(!read(f).includes('retentionField('), f);
    const idx = JSON.parse(read('../firestore.indexes.json')) as { fieldOverrides?: Array<{ ttl?: boolean }> };
    assert.ok(!(idx.fieldOverrides ?? []).some((o) => o.ttl), 'TTL alanı tanımlı olmamalı');
  });

  test('legalHolds koleksiyonu istemciye kapalı (kural eşleşmesi yok → varsayılan red)', () => {
    assert.ok(!read('../firestore.rules').includes('legalHolds'));
  });
});
