/**
 * 2026-11-27 — yapısal içerik doğrulaması (src/lib/content.ts), havuz süzgeci ve salt-okunur denetim scripti.
 */
import { describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'fs';
import { resolve } from 'path';
import { hasText, Issue, isPlayableQuestion, playablePool, questionIssues, rewardIssues } from '../../src/lib/content';
import { DEFAULT_REWARDS } from '../../src/config';
import { SEED_QUESTIONS } from '../../scripts/seed-questions';
import { auditDocs } from '../../scripts/audit-content';

const SRC = (p: string) => readFileSync(resolve(process.cwd(), p), 'utf8');
const Q = {
  category: 'general', text: 'Geçerli bir soru metni?', options: ['Bir', 'İki', 'Üç', 'Dört'],
  text_en: 'A valid question?', options_en: ['One', 'Two', 'Three', 'Four'], correctIndex: 2, explanation: null, published: true,
};
const R = { name: 'Ayraç', description: 'Ahşap.', name_en: 'Bookmark', description_en: 'Wooden.', priceXp: 300, stock: 4, icon: 'bag', active: true, order: 1 };
const errors = (issues: Issue[]) => issues.filter((i) => i.level === 'error');

describe('Yapısal soru doğrulaması', () => {
  test('36 tohum soru (kalıcı veri biçimiyle) hatasız ve oynanabilir', () => {
    for (const s of SEED_QUESTIONS) {
      const d = { ...s, explanation: s.explanation ?? null, published: true };
      assert.deepEqual(questionIssues(d), [], s.text);
      assert.equal(isPlayableQuestion(d, s.category), true);
    }
  });

  test('yapısal olarak bozuk sorular oynanamaz', () => {
    const bad: Record<string, unknown>[] = [
      { ...Q, options: ['Bir', 'İki', 'Üç'] },
      { ...Q, options: ['Bir', 'İki', 'Üç', 'Dört', 'Beş'] },
      { ...Q, options: ['Bir', '', 'Üç', 'Dört'] },
      { ...Q, options: ['Bir', '   ', 'Üç', 'Dört'] },
      { ...Q, options: ['Bir', 2, 'Üç', 'Dört'] },
      { ...Q, options: 'Bir,İki,Üç,Dört' },
      { ...Q, options: undefined },
      { ...Q, text: '' },
      { ...Q, text: '      ' },
      { ...Q, text: 'Kısa' },
      { ...Q, text: 42 },
      { ...Q, text: 'x'.repeat(501) },
      { ...Q, correctIndex: 4 },
      { ...Q, correctIndex: -1 },
      { ...Q, correctIndex: '1' },
      { ...Q, correctIndex: 1.5 },
      { ...Q, correctIndex: undefined },
      { ...Q, category: 'sports' },
    ];
    for (const b of bad) assert.equal(isPlayableQuestion(b, 'general'), false, JSON.stringify(b).slice(0, 80));
    // başka kategorinin sorusu bu kategoride oynanmaz
    assert.equal(isPlayableQuestion(Q, 'literature'), false);
  });

  test('İngilizcesi eksik eski soru oynanabilir (Türkçe fallback); bozuk İngilizce de oyunu engellemez', () => {
    const { text_en: _t, options_en: _o, ...legacy } = Q;
    assert.equal(isPlayableQuestion(legacy, 'general'), true);
    assert.deepEqual(questionIssues(legacy).map((i) => [i.level, i.code]), [['warning', 'missingEnglish']]);
    const badEn = { ...Q, options_en: ['One', 'Two', 'Three'] };
    assert.equal(isPlayableQuestion(badEn, 'general'), true);
    assert.ok(errors(questionIssues(badEn)).some((i) => i.code === 'notFourOptions'));
  });

  test('hasText kurallardaki ölçütle aynı', () => {
    assert.equal(hasText('abcde', 5, 500), true);
    assert.equal(hasText('Satır bir\nsatır iki', 5, 500), true);
    assert.equal(hasText('     ', 1, 10), false);
    assert.equal(hasText('abcd', 5, 500), false);
    assert.equal(hasText(5, 1, 10), false);
  });

  test('playablePool sırayı korur, yalnızca bozukları eler (ek sorgu yok — saf süzgeç)', () => {
    const docs = [
      { id: 'a', data: () => Q },
      { id: 'b', data: () => ({ ...Q, options: ['x'] }) },
      { id: 'c', data: () => ({ ...Q, text: 'Başka geçerli soru?' }) },
      { id: 'd', data: () => ({ ...Q, correctIndex: 9 }) },
    ];
    const warn = console.warn;
    const logs: unknown[][] = [];
    console.warn = (...a: unknown[]) => logs.push(a);
    try {
      assert.deepEqual(playablePool(docs, 'general', 'test').map((d) => d.id), ['a', 'c']);
    } finally {
      console.warn = warn;
    }
    // log yalnızca kimlik içerir; soru metni / doğru cevap loglanmaz
    assert.equal(logs.length, 1);
    assert.deepEqual(logs[0][1], ['b', 'd']);
    assert.ok(!JSON.stringify(logs).includes('Geçerli bir soru'));
  });

  test('yarışma ve düello aynı TEK sorgunun süzülmüş sonucunu kullanır; seçim algoritması aynı', () => {
    // 2026-11-28 D2: tek sorgu + süzgeç ortak `questionPool.ts`'e taşındı (örnek belleği önbelleği); ilke aynı.
    const pool = SRC('src/lib/questionPool.ts');
    assert.equal((pool.match(/\.quizQuestions\(\)/g) ?? []).length, 1, 'questionPool.ts tek sorgu');
    assert.ok(pool.includes('playablePool(snap.docs, category'), 'süzgeç aynı');
    for (const [file, picker] of [['src/callable/quiz.ts', 'pickQuestions(docs.map'], ['src/callable/duels.ts', 'sample(docs.map']]) {
      const s = SRC(file);
      assert.equal((s.match(/\.quizQuestions\(\)/g) ?? []).length, 0, `${file}: doğrudan havuz sorgusu yok`);
      assert.ok(s.includes('await playableQuestions(category,'), file);
      assert.ok(s.includes(picker), file);
      assert.ok(!s.includes('pool.docs.map'), `${file}: süzülmemiş havuz kullanılmamalı`);
    }
  });
});

describe('Yapısal ödül doğrulaması', () => {
  test('3 varsayılan ödül (kalıcı veri biçimiyle) hatasız', () => {
    for (const r of DEFAULT_REWARDS) {
      assert.deepEqual(rewardIssues({ ...r, active: true }), [], r.id);
    }
  });
  test('bozuk ödüller hata, İngilizcesiz eski ödül uyarı', () => {
    const cases: [Record<string, unknown>, string][] = [
      [{ ...R, name: '' }, 'invalidName'],
      [{ ...R, description: undefined }, 'invalidDescription'],
      [{ ...R, priceXp: 0 }, 'invalidPrice'],
      [{ ...R, priceXp: 10.5 }, 'invalidPrice'],
      [{ ...R, active: 'yes' }, 'invalidActive'],
      [{ ...R, stock: -2 }, 'invalidStock'],
      [{ ...R, icon: 'x'.repeat(41) }, 'invalidIcon'],
      [{ ...R, order: 'a' }, 'invalidOrder'],
      [{ ...R, name_en: '  ' }, 'invalidNameEn'],
      [{ ...R, description_en: undefined }, 'invalidDescriptionEn'],
    ];
    for (const [r, code] of cases) assert.ok(errors(rewardIssues(r)).some((i) => i.code === code), code);
    const { name_en: _n, description_en: _d, ...legacy } = R;
    assert.deepEqual(rewardIssues(legacy).map((i) => [i.level, i.code]), [['warning', 'missingEnglish']]);
    assert.deepEqual(rewardIssues({ ...R, stock: null }), []);
  });
});

describe('Denetim scripti (salt okunur)', () => {
  test('kaynakta hiçbir yazma çağrısı yok', () => {
    const s = SRC('scripts/audit-content.ts');
    assert.ok(!/\.(set|update|delete|add|create|batch|runTransaction|bulkWriter|recursiveDelete)\(/.test(s));
    assert.ok(s.includes(".collection('quizQuestions').get()") && s.includes(".collection('rewards').get()"));
  });
  test('rapor sayıları ve havuz durumu', () => {
    const { text_en: _t, options_en: _o, ...legacy } = Q;
    const r = auditDocs(
      [
        { id: 'ok', data: Q },
        { id: 'legacy', data: legacy },
        { id: 'broken', data: { ...Q, options: ['a', 'b'] } },
        { id: 'draft', data: { ...Q, published: false } },
      ],
      [{ id: 'r1', data: R }, { id: 'r2', data: { ...R, priceXp: -1 } }],
    );
    assert.deepEqual(r.questions, { total: 4, published: 3, playablePublished: 2, errors: 1, warnings: 1 });
    assert.deepEqual(r.rewards, { total: 2, errors: 1, warnings: 0 });
    const broken = r.entries.find((e) => e.path === 'quizQuestions/broken')!;
    assert.equal(broken.playable, false);
    assert.equal(r.entries.find((e) => e.path === 'quizQuestions/legacy')!.playable, true);
    assert.equal(r.entries.some((e) => e.path === 'quizQuestions/ok'), false);
  });
});
