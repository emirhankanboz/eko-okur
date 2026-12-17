/**
 * K10 (2026-12-03): GEÇMİŞ denetim kayıtları için redaksiyon DRY-RUN aracı — YALNIZCA OKUR. Bu dosyada yazma/silme kodu
 * YOKTUR (birim test kaynak düzeyinde denetler); `--apply` seçeneği de yoktur. Migration planı: docs/legal/
 * HUKUKI_KARARLAR_TEKNIK_UYUMLULUK_RAPORU.md §3.2. Kalıcı emulator'da veya gerçek Firebase'de redaksiyon UYGULANMAZ.
 *
 * Sayar: redakte edilmemiş ve hesabı silinmiş bir kullanıcıya bağlı görünen `adminAudit` kayıtları —
 *  (a) `adminAuditAnnotations/{id}.subjectDeleted == true` notu olanlar (kesin: hesap silmede not düşülmüş),
 *  (b) hedefi ne mevcut bir kullanıcı ne ödül talebi ne de bilinen sistem hedefi olan kayıtlar (olası; elle inceleme).
 * Serbest metin (`reason`/`note`) taşıyanlar ve yasal kilitliler ayrıca sayılır. Kişisel değer YAZDIRILMAZ (yalnızca sayılar
 * ve eylem türleri).
 *
 *   npm run build && node lib/scripts/audit-redaction-dry-run.js --emulator [--json]
 */
import { getFirestore, type Firestore } from 'firebase-admin/firestore';
import { LEGAL_HOLDS_COLLECTION } from '../src/lib/retention';
import { initScriptEnv } from './env';

export interface AuditRedactionReport {
  scanned: number;
  alreadyRedacted: number;
  annotatedDeleted: number;
  possiblyDeleted: number;
  withFreeText: number;
  onLegalHold: number;
  byAction: Record<string, number>;
}

const SYSTEM_TARGETS = new Set(['config']);

export async function scanAuditRedaction(db: Firestore): Promise<AuditRedactionReport> {
  const [audits, notes, users, claims, holds] = await Promise.all([
    db.collection('adminAudit').get(),
    db.collection('adminAuditAnnotations').get(),
    db.collection('users').select().get(),
    db.collection('rewardClaims').select().get(),
    db.collection(LEGAL_HOLDS_COLLECTION).get(),
  ]);
  const annotated = new Set(notes.docs.filter((n) => n.data().subjectDeleted === true).map((n) => n.id));
  const userIds = new Set(users.docs.map((u) => u.id));
  const claimIds = new Set(claims.docs.map((c) => c.id));
  const held = new Set(holds.docs.filter((h) => h.data().active !== false).map((h) => h.id));
  const r: AuditRedactionReport = { scanned: 0, alreadyRedacted: 0, annotatedDeleted: 0, possiblyDeleted: 0, withFreeText: 0, onLegalHold: 0, byAction: {} };
  for (const a of audits.docs) {
    const d = a.data();
    r.scanned++;
    if (d.redacted === true) {
      r.alreadyRedacted++;
      continue;
    }
    const target = typeof d.target === 'string' ? d.target : '';
    const isAnnotated = annotated.has(a.id);
    const unknownTarget = !isAnnotated && !userIds.has(target) && !claimIds.has(target) && !SYSTEM_TARGETS.has(target);
    if (!isAnnotated && !unknownTarget) continue;
    if (held.has(target)) {
      r.onLegalHold++;
      continue;
    }
    if (isAnnotated) r.annotatedDeleted++;
    else r.possiblyDeleted++;
    if ('reason' in d || 'note' in d) r.withFreeText++;
    const action = typeof d.action === 'string' ? d.action : '(yok)';
    r.byAction[action] = (r.byAction[action] ?? 0) + 1;
  }
  return r;
}

async function main() {
  const env = initScriptEnv();
  const report = await scanAuditRedaction(getFirestore());
  if (process.argv.includes('--json')) {
    console.log(JSON.stringify({ mode: env.mode, projectId: env.projectId, dryRun: true, report }, null, 2));
    return;
  }
  console.log(`Denetim redaksiyonu DRY-RUN (${env.mode}: ${env.projectId}) — HİÇBİR KAYIT DEĞİŞTİRİLMEZ`);
  console.log(
    `  taranan ${report.scanned}, zaten redakte ${report.alreadyRedacted}, kesin silinmiş (not var) ${report.annotatedDeleted}, ` +
      `olası silinmiş (elle inceleme) ${report.possiblyDeleted}, serbest metinli ${report.withFreeText}, yasal kilit ${report.onLegalHold}`,
  );
  for (const [k, v] of Object.entries(report.byAction)) console.log(`    ${k}: ${v}`);
}

if (require.main === module) {
  main().catch((e) => {
    console.error(e);
    process.exit(1);
  });
}
