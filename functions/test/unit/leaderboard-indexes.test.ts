/**
 * Haftalık sıralama dizinleri (2026-12-05): canlıda "Herkes > Haftalık" paylaşımı "Güncel sıran şu an doğrulanamadı"
 * hatası veriyordu. Sebep: paylaşım öncesi sıra doğrulaması (`LeaderboardCache.verifyRank`) `weekKey ==` + `weeklyXp >`
 * COUNT sorgusu çalıştırır ve `weekKey ASC + weeklyXp ASC` bileşik dizini ister; yalnızca listeleme sorgusunun
 * `weekKey ASC + weeklyXp DESC` dizini vardı. Emulator bileşik dizin zorlamadığı için entegrasyon testleri bunu
 * yakalayamaz → bu kaynak denetimi her iki sorgu biçimini ve gerektirdiği dizini birlikte doğrular.
 */
import { describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';

const root = resolve(process.cwd(), '..');
const read = (p: string) => readFileSync(resolve(root, p), 'utf8').replace(/\r\n/g, '\n').replace(/^﻿/, '');

type Field = { fieldPath: string; order?: string };
type Index = { collectionGroup: string; queryScope: string; fields: Field[] };

const sig = (i: Index) =>
  `${i.collectionGroup}|${i.queryScope}|${i.fields.map((f) => `${f.fieldPath}:${f.order}`).join(',')}`;

function indexes(file: string): Index[] {
  return (JSON.parse(read(file)) as { indexes: Index[] }).indexes;
}

const WEEKLY_LIST = 'publicProfiles|COLLECTION|weekKey:ASCENDING,weeklyXp:DESCENDING';
const WEEKLY_COUNT = 'publicProfiles|COLLECTION|weekKey:ASCENDING,weeklyXp:ASCENDING';

describe('Haftalık sıralama bileşik dizinleri', () => {
  test('listeleme (DESC) ve sıra doğrulama sayımı (ASC) dizinleri aktif ve aday dosyada var', () => {
    for (const f of ['firestore.indexes.json', 'firestore.indexes.candidate.json']) {
      const s = indexes(f).map(sig);
      assert.ok(s.includes(WEEKLY_LIST), `${f}: listeleme dizini (weekKey ASC + weeklyXp DESC)`);
      assert.ok(s.includes(WEEKLY_COUNT), `${f}: sıra doğrulama dizini (weekKey ASC + weeklyXp ASC)`);
      assert.equal(new Set(s).size, s.length, `${f}: yinelenen dizin yok`);
    }
  });

  test('uygulama kaynağı bu iki sorgu biçimini kullanıyor (sorgu değişirse dizin de gözden geçirilir)', () => {
    const src = read('app/lib/services/leaderboard_cache.dart');
    // Listeleme: weekKey eşitliği + weeklyXp azalan sıralama → DESC dizini.
    assert.match(src, /where\('weekKey', isEqualTo: weekKey\)\.orderBy\('weeklyXp', descending: true\)/);
    // Paylaşım öncesi sıra doğrulama: weekKey eşitliği + weeklyXp aralık filtresi (örtük ASC) → ASC dizini.
    const verify = src.slice(src.indexOf('static Future<int> verifyRank'), src.indexOf('static void clear'));
    assert.match(verify, /where\('weekKey', isEqualTo: weekKey\)\.where\('weeklyXp', isGreaterThan: xp\)/);
    assert.match(verify, /\.count\(\)\.get\(\)/);
    // Genel sıra doğrulaması tek alanlı (otomatik dizin) kalır.
    assert.match(verify, /where\('totalXp', isGreaterThan: xp\)/);
  });

  test('önceden var olan dizinler korunur (yalnızca ekleme yapılmıştır)', () => {
    const before = [
      WEEKLY_LIST,
      'rewardClaims|COLLECTION|uid:ASCENDING,createdAt:DESCENDING',
      'rewardClaims|COLLECTION|status:ASCENDING,createdAt:DESCENDING',
      'quizQuestions|COLLECTION|category:ASCENDING,createdAt:DESCENDING',
      'books|COLLECTION_GROUP|status:ASCENDING,submittedAt:ASCENDING',
      'books|COLLECTION_GROUP|status:ASCENDING,submittedAt:DESCENDING',
    ];
    const s = indexes('firestore.indexes.json').map(sig);
    for (const b of before) assert.ok(s.includes(b), b);
    assert.equal(s.length, before.length + 1);
  });
});
