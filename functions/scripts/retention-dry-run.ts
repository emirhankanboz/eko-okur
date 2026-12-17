/**
 * T-3 (2026-11-30): saklama süresi DRY-RUN aracı — YALNIZCA OKUR. Bu dosyada yazma/silme kodu YOKTUR (birim test bunu
 * kaynak düzeyinde denetler); `--apply` gibi bir seçenek de yoktur. Taslak sürelere göre "bugün silinebilir sayılacak"
 * kayıtları SAYAR; aktif/bekleyen kayıtlar, başlangıç zamanı olmayanlar, yasal saklama kilidi (`legalHolds/{uid}`) altındaki
 * kullanıcılar ve hesap silme denetim kayıtları (genel denetim kuralıyla) silinebilir SAYILMAZ.
 * 2026-12-03: koleksiyon grubu kuralları (rakip düello kartları), silinmiş katılımcı işareti, takvim yılı hesabı ve
 * "inceleme gerekli" sayacı (kapsamdaki ama güvenilir başlangıç zamanı OLMAYAN eski kayıtlar — tarih UYDURULMAZ; ör.
 * silinme zamanı kaydedilmemiş eski düello kayıtları, sonuçlanma zamanı olmayan eski ödül iptalleri). Yasal kilit:
 * `legalHolds/{uid}` belgesi var ve `active !== false`.
 *
 *   npm run build && node lib/scripts/retention-dry-run.js --emulator            (varsayılan: emulator)
 *   node lib/scripts/retention-dry-run.js --emulator --now 2027-12-31 --json     (ileri tarih simülasyonu)
 * Canlı ortam (gerçek Firebase aşaması): --live --project <id>; yine yalnızca okur.
 */
import { getFirestore, Timestamp, type Firestore } from 'firebase-admin/firestore';
import { LEGAL_HOLDS_COLLECTION, RETENTION_RULES, RetentionKind, retentionDeleteAtMs } from '../src/lib/retention';
import { argValue, initScriptEnv } from './env';

export interface KindReport {
  collection: string;
  days: number;
  legalReview: boolean;
  scanned: number;
  /** Taslak süreye göre bugün silinebilir sayılacak kayıt sayısı (hiçbiri SİLİNMEZ). */
  wouldExpire: number;
  notYetDue: number;
  skippedNotEligible: number;
  skippedNoStart: number;
  skippedLegalHold: number;
  skippedDeletionRecord: number;
  /** Kapsamda (uygun durum/işaret) ama güvenilir başlangıç zamanı yok → elle inceleme gerekli (silinmez). */
  needsReview: number;
}

const ms = (v: unknown): number | null => (v instanceof Timestamp ? v.toMillis() : typeof v === 'number' ? v : null);

/** Kaydın ilgilileri (yasal kilit denetimi için; şikâyette şikâyet eden VE edilen). */
function ownersOf(kind: RetentionKind, d: Record<string, unknown>, path: string): string[] {
  const v =
    kind === 'userReport'
      ? [d.reporterUid, d.targetUid]
      : kind === 'adminAudit'
        ? [d.target]
        : kind === 'deletedDuelSession'
          ? [d.uidA, d.uidB]
          : kind === 'deletedDuelCard'
            ? [path.split('/')[1]]
            : [d.uid];
  return v.filter((x): x is string => typeof x === 'string');
}

export async function scanRetention(db: Firestore, nowMs: number): Promise<Record<RetentionKind, KindReport>> {
  const holds = new Set((await db.collection(LEGAL_HOLDS_COLLECTION).get()).docs.filter((d) => d.data().active !== false).map((d) => d.id));
  const out = {} as Record<RetentionKind, KindReport>;
  for (const kind of Object.keys(RETENTION_RULES) as RetentionKind[]) {
    const rule = RETENTION_RULES[kind];
    const r: KindReport = {
      collection: rule.collection,
      days: rule.days,
      legalReview: rule.legalReview,
      scanned: 0,
      wouldExpire: 0,
      notYetDue: 0,
      skippedNotEligible: 0,
      skippedNoStart: 0,
      skippedLegalHold: 0,
      skippedDeletionRecord: 0,
      needsReview: 0,
    };
    const docs = (await (rule.collectionGroup ? db.collectionGroup(rule.collection) : db.collection(rule.collection)).get()).docs;
    for (const doc of docs) {
      const d = doc.data();
      if (rule.requiredFlag && d[rule.requiredFlag] !== true) continue; // kapsam dışı (ör. iki tarafı da yaşayan düello)
      r.scanned++;
      const onHold = ownersOf(kind, d, doc.ref.path).some((o) => holds.has(o));
      const startMs = ms(d[rule.startField]) ?? (rule.fallbackStartField ? ms(d[rule.fallbackStartField]) : null);
      const at = retentionDeleteAtMs(kind, { status: d.status, startMs, onHold, action: d.action, flag: rule.requiredFlag ? d[rule.requiredFlag] : undefined });
      if (at !== null) {
        if (at <= nowMs) r.wouldExpire++;
        else r.notYetDue++;
      } else if (onHold) r.skippedLegalHold++;
      else if (kind === 'adminAudit' && d.action === 'delete_user') r.skippedDeletionRecord++;
      else if (
        (rule.eligibleStatuses && !rule.eligibleStatuses.includes(String(d.status))) ||
        (rule.ineligibleStatuses && rule.ineligibleStatuses.includes(String(d.status)))
      )
        r.skippedNotEligible++;
      else if (rule.requiredFlag || kind === 'rewardClaim') r.needsReview++;
      else r.skippedNoStart++;
    }
    out[kind] = r;
  }
  return out;
}

async function main() {
  const env = initScriptEnv();
  const nowArg = argValue('--now');
  const nowMs = nowArg ? Date.parse(nowArg) : Date.now();
  if (!Number.isFinite(nowMs)) throw new Error(`Geçersiz --now: ${nowArg}`);
  const report = await scanRetention(getFirestore(), nowMs);
  if (process.argv.includes('--json')) {
    console.log(JSON.stringify({ mode: env.mode, projectId: env.projectId, now: new Date(nowMs).toISOString(), dryRun: true, report }, null, 2));
    return;
  }
  console.log(`Saklama DRY-RUN (${env.mode}: ${env.projectId}) — tarih ${new Date(nowMs).toISOString()} — HİÇBİR KAYIT SİLİNMEZ`);
  for (const [kind, r] of Object.entries(report)) {
    console.log(
      `  ${kind.padEnd(15)} ${r.collection.padEnd(22)} ${String(r.days).padStart(4)} gün${r.legalReview ? ' (hukukçu onayı gerekli)' : ''}: ` +
        `taranan ${r.scanned}, süresi dolmuş sayılacak ${r.wouldExpire}, henüz değil ${r.notYetDue}, ` +
        `uygun değil (aktif/bekleyen) ${r.skippedNotEligible}, zaman yok ${r.skippedNoStart}, yasal kilit ${r.skippedLegalHold}, ` +
        `silme kaydı (ayrı politika) ${r.skippedDeletionRecord}, inceleme gerekli (tarih yok) ${r.needsReview}`,
    );
  }
}

if (require.main === module) {
  main().catch((e) => {
    console.error(e);
    process.exit(1);
  });
}
