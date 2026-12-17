/**
 * ÖRNEK soru bankası (her kategoride 12 soru) — yalnızca geliştirme ve testler içindir.
 * Gerçek yarışma soruları ve doğru cevapları bu depoda BİLEREK yer almaz: cevaplar herkese açık olursa yarışma ve
 * düello XP'si anlamını yitirir. Kendi sorularınızı yönetici panelinden (Firestore `quizQuestions`) ekleyin;
 * gerçek soruları bu dosyaya yazıp herkese açık depoya göndermeyin.
 * Belge kimliği yalnızca kategori + Türkçe metinden türetilir (bkz. seed.ts).
 */
import { QuizCategory } from '../src/config';

export interface SeedQuestion {
  category: QuizCategory;
  text: string;
  options: [string, string, string, string];
  /** İngilizce (en-GB) çeviri — seçenek SIRASI Türkçe ile birebir aynıdır (correctIndex ortak). */
  text_en: string;
  options_en: [string, string, string, string];
  correctIndex: 0 | 1 | 2 | 3;
  explanation?: string;
}

const LABELS: Record<QuizCategory, { tr: string; en: string }> = {
  environment: { tr: 'çevre', en: 'environment' },
  literature: { tr: 'edebiyat', en: 'literature' },
  general: { tr: 'genel kültür', en: 'general knowledge' },
};

/** Basit toplama sorusu: içerik değil, biçim örneğidir (iki dil, 4 farklı seçenek, değişen doğru sıra). */
function sample(category: QuizCategory, n: number): SeedQuestion {
  const correctIndex = (n % 4) as 0 | 1 | 2 | 3;
  const sum = n + 10;
  const option = (i: number) => sum + i - correctIndex;
  const { tr, en } = LABELS[category];
  return {
    category,
    text: `Örnek ${tr} sorusu ${n}: ${n} + 10 kaç eder?`,
    options: [`Sonuç ${option(0)}`, `Sonuç ${option(1)}`, `Sonuç ${option(2)}`, `Sonuç ${option(3)}`],
    text_en: `Sample ${en} question ${n}: what is ${n} + 10?`,
    options_en: [`Result ${option(0)}`, `Result ${option(1)}`, `Result ${option(2)}`, `Result ${option(3)}`],
    correctIndex,
  };
}

export const SEED_QUESTIONS: SeedQuestion[] = (['environment', 'literature', 'general'] as const).flatMap((category) =>
  Array.from({ length: 12 }, (_, i) => sample(category, i + 1)),
);
