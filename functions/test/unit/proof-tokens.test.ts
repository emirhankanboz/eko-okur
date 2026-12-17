/** Teslim kanıtı erişim anahtarları (2026-11-27) — saf yardımcılar ve kaynak denetimleri. */
import { describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { hasDownloadToken, matchesSignature, PROOF_MAX_BYTES, PROOF_TYPES, proofPathFor } from '../../src/lib/proofs';

const src = (p: string) => readFileSync(resolve(process.cwd(), p), 'utf8').replace(/\r\n/g, '\n');

describe('Kanıt yardımcıları', () => {
  test('dosya imzası beyan edilen türle uyuşmalı', () => {
    assert.equal(matchesSignature('image/png', new Uint8Array([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a])), true);
    assert.equal(matchesSignature('image/jpeg', new Uint8Array([0xff, 0xd8, 0xff, 0xe0])), true);
    assert.equal(matchesSignature('application/pdf', new TextEncoder().encode('%PDF-1.7')), true);
    assert.equal(matchesSignature('application/pdf', new Uint8Array([0x89, 0x50, 0x4e, 0x47])), false);
    assert.equal(matchesSignature('text/html', new TextEncoder().encode('<html>')), false);
    assert.deepEqual(Object.keys(PROOF_TYPES).sort(), ['application/pdf', 'image/jpeg', 'image/png']);
    assert.equal(PROOF_MAX_BYTES, 5 * 1024 * 1024);
  });

  test('yol biçimi ve anahtar algılama (değer döndürülmez)', () => {
    assert.equal(proofPathFor('abc123', 'image/jpeg', 42), 'claimProofs/abc123/42.jpg');
    assert.equal(hasDownloadToken({ firebaseStorageDownloadTokens: 'x-y' }), true);
    assert.equal(hasDownloadToken({ firebaseStorageDownloadTokens: '' }), false);
    assert.equal(hasDownloadToken({}), false);
    assert.equal(hasDownloadToken(undefined), false);
  });
});

describe('Kaynak denetimi', () => {
  test('iptal scripti: varsayılan dry-run; meta veri yalnızca --apply ile; içerik yazılmaz; anahtar değeri basılmaz', () => {
    const s = src('scripts/revoke-proof-tokens.ts');
    assert.match(s, /const apply = process\.argv\.includes\('--apply'\)/);
    const run = s.slice(s.indexOf('export async function runRevokeProofTokens'), s.indexOf('async function main'));
    const beforeApply = run.slice(0, run.indexOf('if (opts.apply)'));
    assert.ok(!/setMetadata|\.save\(|\.delete\(|createWriteStream|revokeOne/.test(beforeApply), 'apply dışında değişiklik yok');
    assert.ok(!/\.delete\(|createWriteStream|\.copy\(|\.move\(/.test(s), 'dosya silinmez/taşınmaz');
    const one = s.slice(s.indexOf('async function revokeOne'), s.indexOf('export async function runRevokeProofTokens'));
    // 1) önce meta veri silme; 2) yalnızca anahtar hâlâ duruyorsa birebir yeniden yazma + MD5/boyut/tür doğrulaması
    assert.ok(one.indexOf('f.setMetadata({ metadata: { [DOWNLOAD_TOKEN_KEY]: null } })') < one.indexOf('f.save(bytes'));
    assert.match(one, /if \(!hasDownloadToken\(after1\.custom\)\) return 'metadata';/);
    assert.match(one, /after2\.meta\.md5Hash !== before\.md5Hash/);
    assert.match(one, /after2\.meta\.contentType !== before\.contentType/);
    assert.equal((s.match(/\.save\(/g) ?? []).length, 1, 'tek yazma noktası (doğrulamalı yeniden yazma)');
    assert.ok(!/console\.(log|error)\([^)]*(custom|\.meta|DOWNLOAD_TOKEN_KEY|firebaseStorageDownloadTokens|getMetadata)/.test(s), 'meta veri/anahtar değeri basılmaz');
  });

  test('sunucu yüklemesi: yalnızca yönetici + bekleyen talep + tür/imza/boyut; Admin SDK ile (anahtarsız)', () => {
    const adm = src('src/callable/admin.ts');
    const fn = adm.slice(adm.indexOf('export const adminUploadClaimProof'), adm.indexOf('export const adminRecordOrphanProof'));
    assert.match(fn, /requireAdmin\(req\)/);
    assert.match(fn, /matchesSignature\(contentType, bytes\)/);
    assert.match(fn, /bytes\.length >= PROOF_MAX_BYTES/);
    assert.match(fn, /status !== 'pending'/);
    assert.match(fn, /storage\(\)\.bucket\(\)\.file\(proofPath\)\.save\(bytes, \{ contentType, resumable: false \}\)/);
    assert.ok(!/console\.|logger\./.test(fn), 'içerik/yol loglanmaz');
    assert.ok(!/getDownloadURL|getSignedUrl|DownloadTokens/.test(fn));
  });

  test('yönetici paneli istemci SDK ile yüklemez; sunucu fonksiyonunu kullanır', () => {
    const p = src('../admin/lib/pages/claims_page.dart');
    assert.ok(!/putData|putFile|SettableMetadata/.test(p));
    assert.match(p, /AdminApi\.call\('adminUploadClaimProof'/);
    assert.ok(p.indexOf("'adminUploadClaimProof'") < p.indexOf("'adminUpdateClaim'"));
  });

  test('aktif Storage kuralı kanıtlara istemci erişimini tamamen kapatır; başka izin yok', () => {
    const rules = src('../storage.rules');
    assert.match(rules, /match \/claimProofs\/\{claimId\}\/\{fileName\} \{\s*allow read, write: if false;\s*\}/);
    assert.match(rules, /match \/\{allPaths=\*\*\} \{\s*allow read, write: if false;\s*\}/);
    const allows = rules.split('\n').filter((l) => /^\s*allow /.test(l)).map((l) => l.trim());
    assert.deepEqual(allows, ['allow read, write: if false;', 'allow read, write: if false;'], 'hiçbir istemci izni yok');
    assert.ok(!/request\.auth/.test(rules.replace(/\/\/.*$/gm, '')), 'kimliğe bağlı istemci izni kalmadı');
    assert.match(src('../firebase.json'), /"rules": "storage\.rules"/);
  });

  test('kanıt görüntüleme: yalnızca yönetici, yalnızca talebin kendi yolu, denetim kaydı; Admin SDK okuması', () => {
    const adm = src('src/callable/admin.ts');
    const fn = adm.slice(adm.indexOf('export const adminGetClaimProof'), adm.indexOf('export const adminRecordOrphanProof'));
    assert.match(fn, /requireAdmin\(req\)/);
    assert.match(fn, /proofPath\.startsWith\(`claimProofs\/\$\{claimId\}\/`\)/);
    assert.match(fn, /audit\(adminUid, 'view_proof', claimId\)/);
    assert.match(fn, /file\.download\(\)/);
    assert.ok(!/getDownloadURL|getSignedUrl|proofPath \}/.test(fn), 'bağlantı/yol yanıtta veya denetimde yok');
  });
});
