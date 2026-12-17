/**
 * Soru havuzu önbelleği (D2, 2026-11-28). Önceden her `startQuiz`/`startDuel` çağrısı kategori havuzunu (≤500 belge)
 * baştan okuyordu. Artık her Functions ÖRNEĞİ kategori başına havuzu [POOL_TTL_MS] süre bellekte tutar.
 * - Önbellek örnekler arasında ORTAK DEĞİLDİR ve soğuk başlangıçta boştur: her örnek kategori başına en çok 5 dakikada
 *   bir okur (maxInstances 10 × 3 kategori = en kötü durumda 5 dakikada 30 havuz okuması).
 * - Yönetici panelinden soru ekleme/düzenleme/pasifleştirme en geç [POOL_TTL_MS] içinde yansır (istek başına sürüm
 *   denetimi için ek okuma YAPILMAZ). Başlamış quiz/düello etkilenmez: doğru cevaplar/sorular oturuma kopyalanır.
 * - Eşzamanlı ilk istekler tek yüklemede birleşir; başarısız yükleme önbelleğe alınmaz.
 * - Boyut sınırlı: anahtar yalnızca bilinen kategoriler (3); her kayıt ≤ poolLimit soru.
 * - Doğru cevaplar yalnızca sunucu belleğinde kalır; istemciye `toPublicQuestion` ile gönderilir (değişmedi).
 */
import { QUIZ_CATEGORIES } from '../config';
import { col } from './firebase';
import { playablePool } from './content';

export const POOL_TTL_MS = 5 * 60 * 1000;
/**
 * İzole test projesi (`demo-eko-okur-isolated-test`) yalnızca: testler soru ekleyip hemen başlattığından örnek önbelleği
 * kapalı (TTL 0). Önbellek davranışı süreç içi testlerle ayrıca doğrulanır. Diğer projelerde (geliştirme emulator'ı ve
 * canlı) [POOL_TTL_MS] geçerlidir.
 */
const ISOLATED_TEST = process.env.GCLOUD_PROJECT === 'demo-eko-okur-isolated-test';
const effectiveTtl = () => (ISOLATED_TEST && clock === Date.now ? 0 : POOL_TTL_MS);

export interface PoolQuestion {
  id: string;
  data: Readonly<Record<string, unknown>>;
}

const cache = new Map<string, { at: number; items: readonly PoolQuestion[]; limit: number }>();
const inflight = new Map<string, Promise<readonly PoolQuestion[]>>();
export const poolStats = { loads: 0, hits: 0 };
let clock: () => number = Date.now;

/** Yayında ve yapısal olarak geçerli sorular (playablePool süzgeci aynı). */
export async function playableQuestions(category: string, limit: number, where: string): Promise<readonly PoolQuestion[]> {
  if (!(QUIZ_CATEGORIES as readonly string[]).includes(category)) throw new Error(`bilinmeyen kategori: ${category}`);
  const hit = cache.get(category);
  if (hit && hit.limit >= limit && clock() - hit.at < effectiveTtl()) {
    poolStats.hits++;
    return hit.items;
  }
  const running = inflight.get(category);
  if (running) return running;
  const p = (async () => {
    poolStats.loads++;
    const snap = await col.quizQuestions().where('category', '==', category).where('published', '==', true).limit(limit).get();
    const items = Object.freeze(
      playablePool(snap.docs, category, where).map((d) => Object.freeze({ id: d.id, data: Object.freeze({ ...d.data() }) })),
    );
    cache.set(category, { at: clock(), items, limit });
    return items;
  })();
  inflight.set(category, p);
  try {
    return await p;
  } finally {
    inflight.delete(category);
  }
}

/** Yalnızca testler için. */
export function resetPoolCacheForTests(now?: () => number): void {
  cache.clear();
  inflight.clear();
  poolStats.loads = 0;
  poolStats.hits = 0;
  clock = now ?? Date.now;
}
