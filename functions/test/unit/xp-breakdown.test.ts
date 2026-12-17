/** D9 (2026-11-28): XP kaynak dağılımı — saf hesaplama. */
import { describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { computeXpBreakdown, earnSource, LedgerRow } from '../../src/lib/xpBreakdown';
import { DAILY_CAPS } from '../../src/config';

const base = { todayKey: '2026-11-28', last7FromKey: '2026-11-22', last30FromKey: '2026-10-30', caps: DAILY_CAPS, cap: 1500 };
const ms = (day: string) => Date.parse(`${day}T12:00:00Z`);
const row = (day: string, category: string, amount: number, reason: string, extra: Partial<LedgerRow> = {}): LedgerRow => ({
  amount, category, reason, affectsTotal: category !== 'market', dayKey: day, createdAtMs: ms(day), ...extra,
});

describe('D9 — XP kaynak dağılımı', () => {
  test('gerçek ledger türleri doğru kaynağa ayrılır; düello/rozet kategorisi yoktur', () => {
    assert.equal(earnSource({ amount: 40, category: 'book', reason: 'book' }), 'book');
    assert.equal(earnSource({ amount: 10, category: 'eco', reason: 'eco:walk' }), 'eco');
    assert.equal(earnSource({ amount: 20, category: 'quiz', reason: 'quiz' }), 'quiz');
    assert.equal(earnSource({ amount: 30, category: 'game', reason: 'game' }), 'game');
    assert.equal(earnSource({ amount: 5, category: 'quest', reason: 'quest:daily:open' }), 'questDaily');
    assert.equal(earnSource({ amount: 30, category: 'quest', reason: 'quest:weekly:books' }), 'questWeekly');
    assert.equal(earnSource({ amount: 1, category: 'bilinmeyen', reason: 'x' }), 'other');
    const src = readFileSync(resolve(process.cwd(), 'src/config.ts'), 'utf8');
    assert.match(src, /export type XpCategory = 'book' \| 'eco' \| 'quiz' \| 'game' \| 'quest' \| 'market';/,
      'yeni XP kategorisi eklenirse D9 sınıflandırması da güncellenmeli');
  });

  test('tam geçmiş: kazanç/harcama/iade/geri alma ayrı; bakiye uyumu; pencereler; sınır günleri', () => {
    const rows: LedgerRow[] = [
      row('2026-11-28', 'quiz', 100, 'quiz'),
      row('2026-11-28', 'quest', 5, 'quest:daily:open'),
      row('2026-11-27', 'game', 60, 'game'),
      row('2026-11-25', 'eco', 10, 'eco:walk'),
      row('2026-11-20', 'book', 60, 'book'),
      row('2026-11-20', 'book', -60, 'revoke:admin', { spendableDelta: -40, unrecovered: 20 }),
      row('2026-11-10', 'book', 100, 'book'),
      row('2026-11-10', 'quest', 30, 'quest:weekly:books'),
      row('2026-11-12', 'market', -100, 'reward:tree'),
      row('2026-11-13', 'market', 100, 'refund:tree'),
      row('2026-11-14', 'market', -80, 'reward:bag'),
      row('2026-09-01', 'eco', 5, 'eco:water'), // 30 günden eski
    ];
    // toplam = 100+5+60+10+60-60+100+30+5 = 310; harcanabilir = 310 + 20 (unrecovered: 60 yerine 40 düşüldü) - 100 + 100 - 80 = 250
    const r = computeXpBreakdown({ ...base, rows, ledgerCount: rows.length, profile: { totalXp: 310, spendableXp: 250 } });
    assert.equal(r.coverage.complete, true);
    assert.deepEqual(r.earned, { book: 160, eco: 15, quiz: 100, game: 60, questDaily: 5, questWeekly: 30, other: 0 });
    assert.equal(r.earnedTotal, 370);
    assert.equal(r.revoked, 60);
    assert.equal(r.revokeUnrecovered, 20);
    assert.equal(r.spent, 180);
    assert.equal(r.refunded, 100);
    assert.deepEqual(r.reconciliation, { ledgerTotalXp: 310, profileTotalXp: 310, totalDiff: 0, ledgerSpendableXp: 250, profileSpendableXp: 250, spendableDiff: 0 });
    assert.equal(r.windows.last7.earnedTotal, 100 + 5 + 60 + 10);
    assert.equal(r.windows.last7.activeDays, 3);
    assert.equal(r.windows.last30.earned.book, 160);
    assert.equal(r.windows.last30.earned.eco, 10);
    assert.equal(r.windows.last7.complete, true);
    assert.deepEqual(r.capDaysLast30, { book: 1, eco: 0, quiz: 1, game: 0 });
    assert.equal(r.coverage.oldestDayKey, '2026-09-01');
  });

  test('profil ile uyumsuzluk tarafsız fark olarak verilir (otomatik karar yok)', () => {
    const rows = [row('2026-11-28', 'quiz', 20, 'quiz')];
    const r = computeXpBreakdown({ ...base, rows, ledgerCount: 1, profile: { totalXp: 25, spendableXp: 25 } });
    assert.equal(r.reconciliation?.totalDiff, 5);
    assert.equal(r.reconciliation?.spendableDiff, 5);
  });

  test('KISMİ geçmiş: kesin toplam/uyum üretilmez; pencere yalnızca tamamen tarandıysa tam sayılır', () => {
    const rows = [row('2026-11-28', 'quiz', 20, 'quiz'), row('2026-11-27', 'game', 20, 'game')];
    const r = computeXpBreakdown({ ...base, rows, ledgerCount: 5000, cap: 2, profile: { totalXp: 9999, spendableXp: 9999 } });
    assert.equal(r.coverage.complete, false);
    assert.equal(r.reconciliation, null);
    assert.equal(r.windows.last7.complete, false, 'taranan en eski kayıt pencere içinde → daha eski kayıtlar pencereye ait olabilir');
    // Taranan en eski kayıt 30 günlük pencereden önceyse pencere tam.
    const r2 = computeXpBreakdown({
      ...base, rows: [...rows, row('2026-10-01', 'eco', 5, 'eco:walk')], ledgerCount: 5000, cap: 3, profile: { totalXp: 0, spendableXp: 0 },
    });
    assert.equal(r2.windows.last30.complete, true);
    assert.equal(r2.windows.last7.complete, true);
    assert.equal(r2.reconciliation, null);
  });

  test('onaydan geç gelen kitap: gün anahtarı (gönderim) pencereye göre sayılır', () => {
    const r = computeXpBreakdown({
      ...base,
      rows: [{ ...row('2026-11-20', 'book', 40, 'book'), createdAtMs: ms('2026-11-28') }],
      ledgerCount: 1,
      profile: { totalXp: 40, spendableXp: 40 },
    });
    assert.equal(r.windows.last7.earned.book, 0);
    assert.equal(r.windows.last30.earned.book, 40);
  });

  test('boş geçmiş', () => {
    const r = computeXpBreakdown({ ...base, rows: [], ledgerCount: 0, profile: { totalXp: 0, spendableXp: 0 } });
    assert.equal(r.coverage.complete, true);
    assert.equal(r.earnedTotal, 0);
    assert.equal(r.reconciliation?.totalDiff, 0);
  });

  test('sunucu fonksiyonu: requireAdmin, sınırlı sayfalı okuma, denetim kaydı, yazma yok', () => {
    const src = readFileSync(resolve(process.cwd(), 'src/callable/admin.ts'), 'utf8').replace(/\r\n/g, '\n');
    const fn = src.slice(src.indexOf('export const adminXpBreakdown'));
    assert.match(fn, /const adminUid = await requireAdmin\(req\);/);
    assert.match(src, /export const XP_BREAKDOWN_CAP = 1500;/);
    assert.match(fn, /while \(rows\.length < XP_BREAKDOWN_CAP\)/);
    assert.match(fn, /\.limit\(Math\.min\(XP_BREAKDOWN_PAGE, XP_BREAKDOWN_CAP - rows\.length\)\)/);
    assert.match(fn, /audit\(adminUid, 'view_xp_breakdown', uid/);
    assert.ok(!/\.(set|update|delete)\(/.test(fn.replace(/audit\([^)]*\)/g, '')), 'analiz veri yazmaz');
  });
});
