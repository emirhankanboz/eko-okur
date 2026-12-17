/**
 * Teslim kanıtı dosyalarının indirme erişim anahtarlarını kaldırır (2026-11-27). VARSAYILAN: DRY-RUN — hiçbir dosya
 * değiştirilmez. Değişiklik YALNIZCA açık `--apply` ile yapılır. İdempotent: anahtarı olmayan dosya atlanır. Anahtar
 * değerleri ve indirme adresleri HİÇBİR çıktıda gösterilmez. Dosya İÇERİĞİ değiştirilmez/silinmez.
 *
 * Yöntem (dosya başına, sırayla; her adım doğrulanır):
 *  1. `metadata`: özel meta verideki `firebaseStorageDownloadTokens` anahtarı silinir (Cloud Storage PATCH, null).
 *     Gerçek Cloud Storage'da belgelenmiş iptal yöntemi budur. Ardından yeniden okunur.
 *  2. `rewrite` (yalnızca 1. adımdan sonra anahtar hâlâ duruyorsa — ör. Firebase Storage EMULATOR'ü bu alanı değiştirmeye
 *     izin vermez): dosya birebir AYNI baytlarla, aynı içerik türü ve anahtar dışındaki aynı özel meta veriyle Admin SDK
 *     (Cloud Storage API) üzerinden yeniden yazılır; bu yolla yazılan nesnede Firebase anahtarı oluşmaz. Yazmadan önce
 *     ve sonra MD5 + boyut karşılaştırılır; uyuşmazlıkta hata verilir. (Nesne yeni bir "generation" alır; içerik aynıdır.)
 *
 *   npm run build && node lib/scripts/revoke-proof-tokens.js --emulator                (dry-run)
 *   node lib/scripts/revoke-proof-tokens.js --emulator --apply                         (YALNIZCA ayrı onayla)
 *   --bucket <ad> (varsayılan <proje>.appspot.com)   --verbose (dosya yolları)   --json
 */
import type { Bucket, File } from '@google-cloud/storage';
import { DOWNLOAD_TOKEN_KEY, hasDownloadToken, PROOF_PREFIX } from '../src/lib/proofs';

export interface RevokeReport {
  apply: boolean;
  bucket: string;
  scanned: number;
  withToken: string[];
  revoked: number;
  /** Kullanılan yöntem sayıları (yalnızca --apply). */
  methods: { metadata: number; rewrite: number };
}

async function customMeta(f: File): Promise<{ meta: Record<string, unknown>; custom: Record<string, unknown> }> {
  const [meta] = await f.getMetadata();
  return { meta: meta as Record<string, unknown>, custom: (meta.metadata as Record<string, unknown> | undefined) ?? {} };
}

async function revokeOne(f: File): Promise<'metadata' | 'rewrite'> {
  await f.setMetadata({ metadata: { [DOWNLOAD_TOKEN_KEY]: null } });
  const after1 = await customMeta(f);
  if (!hasDownloadToken(after1.custom)) return 'metadata';

  // 2) Birebir aynı içerikle yeniden yazma (doğrulamalı)
  const before = after1.meta;
  const [bytes] = await f.download();
  if (String(bytes.length) !== String(before.size)) throw new Error(`boyut uyuşmuyor: ${f.name}`);
  const keep = Object.fromEntries(Object.entries(after1.custom).filter(([k]) => k !== DOWNLOAD_TOKEN_KEY));
  const contentType = before.contentType as string | undefined;
  await f.save(bytes, {
    resumable: false,
    metadata: { ...(contentType ? { contentType } : {}), ...(Object.keys(keep).length ? { metadata: keep } : {}) },
  });
  const after2 = await customMeta(f);
  if (
    after2.meta.md5Hash !== before.md5Hash ||
    String(after2.meta.size) !== String(before.size) ||
    after2.meta.contentType !== before.contentType
  )
    throw new Error(`içerik doğrulaması başarısız: ${f.name}`);
  if (hasDownloadToken(after2.custom)) throw new Error(`anahtar kaldırılamadı: ${f.name}`);
  return 'rewrite';
}

export async function runRevokeProofTokens(bucket: Bucket, opts: { apply: boolean }): Promise<RevokeReport> {
  const [files] = await bucket.getFiles({ prefix: PROOF_PREFIX });
  const report: RevokeReport = {
    apply: opts.apply,
    bucket: bucket.name,
    scanned: files.length,
    withToken: [],
    revoked: 0,
    methods: { metadata: 0, rewrite: 0 },
  };
  for (const f of files) {
    const { custom } = await customMeta(f);
    if (!hasDownloadToken(custom)) continue;
    report.withToken.push(f.name);
    if (opts.apply) {
      report.methods[await revokeOne(f)]++;
      report.revoked++;
    }
  }
  return report;
}

async function main() {
  const { initScriptEnv, argValue } = await import('./env');
  const { getStorage } = await import('firebase-admin/storage');
  const env = initScriptEnv();
  const apply = process.argv.includes('--apply');
  const bucket = getStorage().bucket(argValue('--bucket') ?? `${env.projectId}.appspot.com`);
  const r = await runRevokeProofTokens(bucket, { apply });
  if (process.argv.includes('--json')) {
    console.log(JSON.stringify({ env, ...r }, null, 1));
    return;
  }
  console.log(`Ortam: ${env.mode} (${env.projectId}), bucket ${r.bucket} — ${apply ? 'UYGULAMA (--apply)' : 'DRY-RUN (hiçbir dosya değiştirilmedi)'}`);
  console.log(`Kanıt dosyası: ${r.scanned}; erişim anahtarı olan: ${r.withToken.length}`);
  if (apply) console.log(`Kaldırılan: ${r.revoked} (meta veri: ${r.methods.metadata}, birebir yeniden yazma: ${r.methods.rewrite})`);
  if (process.argv.includes('--verbose')) for (const p of r.withToken) console.log(`  ${p}`);
}

if (require.main === module) {
  main().catch((e) => {
    console.error(e);
    process.exit(1);
  });
}
