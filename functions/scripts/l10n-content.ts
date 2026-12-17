/**
 * L-Aşama 4 — mevcut soru ve ödül belgelerine geriye uyumlu İngilizce alanları ekler.
 *
 *   VARSAYILAN: DRY-RUN (hiçbir şey yazmaz, yalnızca rapor):
 *     node lib/scripts/l10n-content.js --emulator
 *   Uygulama (yalnızca açık onayla):
 *     node lib/scripts/l10n-content.js --emulator --apply
 *
 * Güvenlik:
 *  - YALNIZCA `quizQuestions/{seed_…}` → `text_en`, `options_en` ve `rewards/{id}` → `name_en`,
 *    `description_en` alanlarına `update()` ile yazar. Başka hiçbir alana/koleksiyona dokunmaz
 *    (Türkçe metin, seçenek sırası, correctIndex, stok, fiyat, talepler, kullanıcılar AYNEN kalır).
 *  - Belgenin Türkçe içeriği tohumla birebir eşleşmiyorsa (yönetici düzenlemiş olabilir) ATLANIR.
 *  - İngilizce alan zaten varsa ve farklıysa ÜZERİNE YAZMAZ (atlanır, raporlanır).
 *  - İdempotent: ikinci çalıştırmada "değişiklik yok" döner.
 */
import { createHash } from 'crypto';
import type { Firestore } from 'firebase-admin/firestore';
import { DEFAULT_REWARDS } from '../src/config';
import { SEED_QUESTIONS } from './seed-questions';

export type ItemStatus = 'update' | 'unchanged' | 'missing' | 'mismatch' | 'conflict';
export interface PlanItem {
  path: string;
  status: ItemStatus;
  /** Yalnızca status === 'update' iken yazılacak alanlar. */
  fields?: Record<string, unknown>;
  note?: string;
}

export function seedQuestionId(category: string, text: string): string {
  return 'seed_' + createHash('sha1').update(category + text).digest('hex').slice(0, 16);
}

const sameArray = (a: unknown, b: readonly string[]) =>
  Array.isArray(a) && a.length === b.length && a.every((x, i) => x === b[i]);

/** Hedef alanlar için durum: hepsi yoksa update, hepsi aynıysa unchanged, aksi hâlde conflict. */
function decide(data: Record<string, unknown>, want: Record<string, string | readonly string[]>): ItemStatus {
  const keys = Object.keys(want);
  const eq = (k: string) => (Array.isArray(want[k]) ? sameArray(data[k], want[k] as string[]) : data[k] === want[k]);
  if (keys.every(eq)) return 'unchanged';
  if (keys.every((k) => data[k] === undefined || data[k] === null)) return 'update';
  return 'conflict';
}

export async function planContentUpdates(db: Firestore): Promise<PlanItem[]> {
  const plan: PlanItem[] = [];
  for (const q of SEED_QUESTIONS) {
    const path = `quizQuestions/${seedQuestionId(q.category, q.text)}`;
    const snap = await db.doc(path).get();
    if (!snap.exists) {
      plan.push({ path, status: 'missing' });
      continue;
    }
    const d = snap.data()!;
    if (d.text !== q.text || d.category !== q.category || d.correctIndex !== q.correctIndex || !sameArray(d.options, q.options)) {
      plan.push({ path, status: 'mismatch', note: 'Türkçe içerik tohumdan farklı — dokunulmadı' });
      continue;
    }
    const want = { text_en: q.text_en, options_en: q.options_en };
    const status = decide(d, want);
    plan.push({ path, status, ...(status === 'update' ? { fields: { text_en: q.text_en, options_en: [...q.options_en] } } : {}) });
  }
  for (const r of DEFAULT_REWARDS) {
    const path = `rewards/${r.id}`;
    const snap = await db.doc(path).get();
    if (!snap.exists) {
      plan.push({ path, status: 'missing' });
      continue;
    }
    const d = snap.data()!;
    if (d.name !== r.name || d.description !== r.description) {
      plan.push({ path, status: 'mismatch', note: 'Türkçe ad/açıklama varsayılandan farklı — dokunulmadı' });
      continue;
    }
    const want = { name_en: r.name_en, description_en: r.description_en };
    const status = decide(d, want);
    plan.push({ path, status, ...(status === 'update' ? { fields: { ...want } } : {}) });
  }
  return plan;
}

/** Yalnızca 'update' maddelerini, yalnızca hedef alanlarla yazar. Yazılan belge sayısını döner. */
export async function applyContentUpdates(db: Firestore, plan: PlanItem[]): Promise<number> {
  let n = 0;
  for (const item of plan) {
    if (item.status !== 'update' || !item.fields) continue;
    const allowed = item.path.startsWith('quizQuestions/') ? ['text_en', 'options_en'] : ['name_en', 'description_en'];
    if (Object.keys(item.fields).some((k) => !allowed.includes(k))) throw new Error(`İzin verilmeyen alan: ${item.path}`);
    await db.doc(item.path).update(item.fields);
    n++;
  }
  return n;
}

export function summarize(plan: PlanItem[]): Record<ItemStatus, number> {
  const out: Record<ItemStatus, number> = { update: 0, unchanged: 0, missing: 0, mismatch: 0, conflict: 0 };
  for (const p of plan) out[p.status]++;
  return out;
}

async function main() {
  const { initScriptEnv } = await import('./env');
  const { getFirestore } = await import('firebase-admin/firestore');
  const env = initScriptEnv();
  const apply = process.argv.includes('--apply');
  const db = getFirestore();
  console.log(`Ortam: ${env.mode} (${env.projectId}) — ${apply ? 'UYGULA' : 'DRY-RUN (yazma yok)'}`);
  const plan = await planContentUpdates(db);
  for (const p of plan) if (p.status !== 'unchanged') console.log(`  ${p.status.padEnd(9)} ${p.path}${p.note ? ' — ' + p.note : ''}`);
  console.log('Özet:', JSON.stringify(summarize(plan)));
  if (!apply) {
    console.log('DRY-RUN: hiçbir belge değiştirilmedi. Uygulamak için --apply ekleyin (yalnızca onaydan sonra).');
    return;
  }
  const n = await applyContentUpdates(db, plan);
  console.log(`Güncellenen belge: ${n}`);
}

if (require.main === module) {
  main().then(
    () => process.exit(0),
    (e) => {
      console.error(e);
      process.exit(1);
    },
  );
}
