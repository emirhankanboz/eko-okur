/**
 * SALT-OKUNUR içerik denetimi (2026-11-27): tüm `quizQuestions` ve `rewards` belgelerini Firestore kuralları ve
 * admin paneliyle AYNI ölçütlerle (`src/lib/content.ts`) tarar ve rapor üretir.
 *
 * Hiçbir belgeyi DÜZELTMEZ, SİLMEZ, GÜNCELLEMEZ (yalnızca `get()`; birim testi bu dosyada yazma çağrısı olmadığını
 * denetler). Firebase Console / Admin SDK ile kuralları atlayan bozuk içeriği bulmak içindir.
 *
 *   npm run build && node lib/scripts/audit-content.js --emulator
 *   node lib/scripts/audit-content.js --live --project your-firebase-project-id   (yalnızca okuma; env.ts korumaları geçerli)
 *   --json   → makine okunur çıktı
 * Çıkış kodu: 0 = hata yok (uyarı olabilir), 2 = en az bir yapısal hata.
 */
import type { Firestore } from 'firebase-admin/firestore';
import { Issue, isPlayableQuestion, questionIssues, rewardIssues } from '../src/lib/content';

export interface AuditEntry {
  path: string;
  issues: Issue[];
  /** Yalnızca sorular: yarışma/düello havuzuna girebilir mi (yayında + kategorisi geçerli + oynanabilir). */
  playable?: boolean;
}
export interface AuditReport {
  questions: { total: number; published: number; playablePublished: number; errors: number; warnings: number };
  rewards: { total: number; errors: number; warnings: number };
  entries: AuditEntry[];
}

export function auditDocs(
  questions: { id: string; data: Record<string, unknown> }[],
  rewards: { id: string; data: Record<string, unknown> }[],
): AuditReport {
  const entries: AuditEntry[] = [];
  let qErr = 0, qWarn = 0, published = 0, playablePublished = 0, rErr = 0, rWarn = 0;
  for (const q of questions) {
    const issues = questionIssues(q.data);
    const isPub = q.data.published === true;
    const playable = isPub && typeof q.data.category === 'string' && isPlayableQuestion(q.data, q.data.category);
    if (isPub) published++;
    if (playable) playablePublished++;
    if (issues.some((i) => i.level === 'error')) qErr++;
    else if (issues.length) qWarn++;
    if (issues.length) entries.push({ path: `quizQuestions/${q.id}`, issues, playable });
  }
  for (const r of rewards) {
    const issues = rewardIssues(r.data);
    if (issues.some((i) => i.level === 'error')) rErr++;
    else if (issues.length) rWarn++;
    if (issues.length) entries.push({ path: `rewards/${r.id}`, issues });
  }
  return {
    questions: { total: questions.length, published, playablePublished, errors: qErr, warnings: qWarn },
    rewards: { total: rewards.length, errors: rErr, warnings: rWarn },
    entries,
  };
}

/** Yalnızca okur: iki koleksiyonun tamamı (yönetici içeriği; küçük koleksiyonlar). */
export async function auditFirestore(db: Firestore): Promise<AuditReport> {
  const [qs, rs] = await Promise.all([db.collection('quizQuestions').get(), db.collection('rewards').get()]);
  return auditDocs(
    qs.docs.map((d) => ({ id: d.id, data: d.data() })),
    rs.docs.map((d) => ({ id: d.id, data: d.data() })),
  );
}

async function main() {
  const { initScriptEnv } = await import('./env');
  const { getFirestore } = await import('firebase-admin/firestore');
  const env = initScriptEnv();
  const report = await auditFirestore(getFirestore());
  if (process.argv.includes('--json')) {
    console.log(JSON.stringify({ env, ...report }, null, 1));
  } else {
    console.log(`Ortam: ${env.mode} (${env.projectId}) — SALT OKUMA (hiçbir belge değiştirilmez)`);
    const q = report.questions, r = report.rewards;
    console.log(`Sorular: ${q.total} (yayında ${q.published}, oynanabilir yayında ${q.playablePublished}) — hata: ${q.errors}, yalnız uyarı: ${q.warnings}`);
    console.log(`Ödüller: ${r.total} — hata: ${r.errors}, yalnız uyarı: ${r.warnings}`);
    for (const e of report.entries) {
      const tag = e.issues.some((i) => i.level === 'error') ? 'HATA ' : 'UYARI';
      const play = e.playable === undefined ? '' : e.playable ? ' [havuzda]' : ' [havuz dışı]';
      console.log(`  ${tag} ${e.path}${play}: ${e.issues.map((i) => `${i.code}(${i.field})`).join(', ')}`);
    }
  }
  const hasErrors = report.questions.errors + report.rewards.errors > 0;
  process.exitCode = hasErrors ? 2 : 0;
}

if (require.main === module) {
  main().catch((e) => {
    console.error(e);
    process.exit(1);
  });
}
