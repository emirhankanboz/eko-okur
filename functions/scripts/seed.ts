/**
 * Başlangıç verisini yükler: ödüller, emisyon katsayıları, soru bankası.
 * Mevcut belgelerin ÜZERİNE YAZMAZ (fiyatları yönetici değiştirdiyse korunur).
 *   npm run seed:emulator
 *   npm run seed:live -- --project <firebase-proje-id>
 */
import { getFirestore, FieldValue } from 'firebase-admin/firestore';
import { createHash } from 'crypto';
import { initScriptEnv } from './env';
import { DEFAULT_EMISSION_FACTORS, DEFAULT_REWARDS } from '../src/config';
import { SEED_QUESTIONS } from './seed-questions';

async function main() {
  const env = initScriptEnv();
  const db = getFirestore();
  console.log(`Ortam: ${env.mode} (${env.projectId})`);

  let created = 0;
  for (const r of DEFAULT_REWARDS) {
    const ref = db.collection('rewards').doc(r.id);
    if ((await ref.get()).exists) continue;
    await ref.set({
      name: r.name,
      description: r.description,
      name_en: r.name_en,
      description_en: r.description_en,
      priceXp: r.priceXp,
      icon: r.icon,
      stock: r.stock,
      order: r.order,
      active: true,
      createdAt: FieldValue.serverTimestamp(),
    });
    created++;
  }
  console.log(`Ödüller: ${created} yeni`);

  const fRef = db.collection('config').doc('emissionFactors');
  if (!(await fRef.get()).exists) {
    await fRef.set(DEFAULT_EMISSION_FACTORS);
    console.log('Emisyon katsayıları oluşturuldu');
  }

  created = 0;
  for (const q of SEED_QUESTIONS) {
    // Deterministik kimlik: script tekrar çalıştırılınca kopya oluşmaz.
    const id = 'seed_' + createHash('sha1').update(q.category + q.text).digest('hex').slice(0, 16);
    const ref = db.collection('quizQuestions').doc(id);
    if ((await ref.get()).exists) continue;
    await ref.set({ ...q, explanation: q.explanation ?? null, published: true, createdAt: FieldValue.serverTimestamp() });
    created++;
  }
  console.log(`Sorular: ${created} yeni (toplam tohum: ${SEED_QUESTIONS.length})`);
}

main().then(
  () => process.exit(0),
  (e) => {
    console.error(e);
    process.exit(1);
  },
);
