/**
 * Teslim kanıtı indirme erişim anahtarları (2026-11-27) — YALNIZCA izole emulator.
 * - İstemci SDK'sıyla yüklenen dosyada anahtar oluşur ve anahtarlı adres kimlik doğrulamasız açılır (sorun).
 * - revoke-proof-tokens: dry-run hiçbir şey değiştirmez; --apply anahtarı kaldırır → eski adres GEÇERSİZ; yönetici kimliğiyle
 *   okuma sürer; içerik birebir aynı; ikinci çalıştırma 0.
 * - adminUploadClaimProof: sunucu yüklemesinde anahtar OLUŞMAZ; yetki ve dosya doğrulaması.
 * - adminGetClaimProof: yönetici kanıtı SUNUCU üzerinden görür; bu okuma anahtarı YENİDEN OLUŞTURMAZ (istemci SDK okuması
 *   emulator'da oluşturuyordu), denetim kaydı yazılır.
 * - Aktif kural (storage.rules, 2026-11-27'de etkinleştirildi): kanıtlara istemci erişimi (okuma + yazma) tamamen kapalı;
 *   diğer tüm yollarda sonuç önceki kuralla AYNI (hepsi kapalı); sunucu fonksiyonları çalışmaya devam eder.
 */
import { after, before, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { adminDb, createTestUser, expectCallError, makeAdmin, makeMarketEligible, PROJECT_ID, rid } from './helpers';
import { getStorage } from 'firebase-admin/storage';
import { assertFails, initializeTestEnvironment, RulesTestEnvironment } from '@firebase/rules-unit-testing';
import { getBytes, ref, uploadBytes } from 'firebase/storage';
import { runRevokeProofTokens } from '../../scripts/revoke-proof-tokens';
import { DOWNLOAD_TOKEN_KEY, PROOF_MAX_BYTES } from '../../src/lib/proofs';
import { REGION } from '../../src/config';

const BUCKET = `${PROJECT_ID}.appspot.com`;
const STORAGE_HOST = process.env.FIREBASE_STORAGE_EMULATOR_HOST ?? process.env.STORAGE_EMULATOR_HOST ?? '127.0.0.1:19199';
if (STORAGE_HOST.endsWith(':9199')) throw new Error('GÜVENLİ OLMAYAN TEST: Storage canlı oturum portuna işaret ediyor.');
process.env.FIREBASE_STORAGE_EMULATOR_HOST = STORAGE_HOST;

const PNG = new Uint8Array([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 1, 2, 3, 4]);
const rulesOf = (f: string) => readFileSync(resolve(__dirname, `../../../../${f}`), 'utf8');
/** 2026-11-27 öncesi aktif kural (yönetici istemci okuma/yazma) — YALNIZCA eski yüklemeleri simüle etmek ve karşılaştırmak için. */
const LEGACY_RULES = `rules_version = '2';
service firebase.storage {
  match /b/{bucket}/o {
    match /claimProofs/{claimId}/{fileName} {
      allow read: if request.auth != null && request.auth.token.admin == true;
      allow write: if request.auth != null && request.auth.token.admin == true
        && request.resource.size < 5 * 1024 * 1024
        && (request.resource.contentType.matches('image/.*')
            || request.resource.contentType == 'application/pdf');
    }
    match /{allPaths=**} {
      allow read, write: if false;
    }
  }
}
`;
const tokenUrl = (path: string, token: string) =>
  `http://${STORAGE_HOST}/v0/b/${BUCKET}/o/${encodeURIComponent(path)}?alt=media&token=${token}`;
const plainUrl = (path: string) => `http://${STORAGE_HOST}/v0/b/${BUCKET}/o/${encodeURIComponent(path)}?alt=media`;
const bucket = () => getStorage().bucket(BUCKET);

async function rulesEnv(file: string | { text: string }) {
  const [host, port] = STORAGE_HOST.split(':');
  const rules = typeof file === 'string' ? rulesOf(file) : file.text;
  return initializeTestEnvironment({ projectId: PROJECT_ID, storage: { rules, host, port: Number(port) } });
}

async function pendingClaim(): Promise<string> {
  const u = await createTestUser();
  await makeMarketEligible(u, 10_000);
  await adminDb.doc('rewards/itest_proof_bag').set({
    name: 'Kanıt Çanta', description: 'Test.', name_en: 'Proof Bag', description_en: 'Test.', priceXp: 100, active: true, stock: 50,
  });
  const { claimId } = await u.call<any>('redeemReward', { rewardId: 'itest_proof_bag', requestId: rid() });
  return claimId as string;
}

describe('Eski (istemci SDK) yüklemeleri: erişim anahtarı iptali', () => {
  let env: RulesTestEnvironment;
  before(async () => {
    env = await rulesEnv({ text: LEGACY_RULES }); // eski kural altında yapılmış istemci yüklemesini simüle eder
  });
  after(async () => {
    await env?.cleanup();
    await (await rulesEnv('storage.rules')).cleanup(); // izole emulator'a aktif kuralı geri yükle
  });

  test('anahtarlı adres kimlik doğrulamasız açılıyordu; iptal sonrası açılmaz, yönetici okumaya devam eder, içerik aynı', async () => {
    const path = 'claimProofs/legacyClaimTok1/1700000000100.png';
    const admin = env.authenticatedContext('admin1', { admin: true });
    await uploadBytes(ref(admin.storage(`gs://${BUCKET}`), path), PNG, { contentType: 'image/png' });
    const [meta0] = await bucket().file(path).getMetadata();
    const token = String((meta0.metadata as Record<string, unknown> | undefined)?.[DOWNLOAD_TOKEN_KEY] ?? '');
    assert.ok(token, 'istemci SDK yüklemesinde emulator de anahtar üretmeli');
    const before = await fetch(tokenUrl(path, token));
    assert.equal(before.status, 200, 'iptal öncesi anahtarlı adres kimliksiz açılır (giderilen risk)');
    assert.notEqual((await fetch(plainUrl(path))).status, 200, 'anahtarsız kimliksiz erişim zaten yok');

    const dry = await runRevokeProofTokens(bucket(), { apply: false });
    assert.ok(dry.withToken.includes(path));
    assert.equal(dry.revoked, 0);
    const [metaDry] = await bucket().file(path).getMetadata();
    assert.equal((metaDry.metadata as Record<string, unknown>)[DOWNLOAD_TOKEN_KEY], token, 'dry-run hiçbir şey değiştirmemeli');
    assert.ok(!JSON.stringify(dry).includes(token), 'rapor anahtar değerini içermemeli');

    const applied = await runRevokeProofTokens(bucket(), { apply: true });
    assert.ok(applied.revoked >= 1);
    // Emulator anahtar meta verisini değiştirmeye izin vermez → doğrulamalı birebir yeniden yazma yolu kullanılır.
    assert.equal(applied.methods.metadata + applied.methods.rewrite, applied.revoked);
    assert.ok(!JSON.stringify(applied).includes(token));
    const [meta1] = await bucket().file(path).getMetadata();
    assert.ok(!(meta1.metadata as Record<string, unknown> | undefined)?.[DOWNLOAD_TOKEN_KEY], 'anahtar kaldırılmalı');
    assert.equal(meta1.md5Hash, meta0.md5Hash, 'içerik aynı');
    assert.equal(meta1.size, meta0.size);
    assert.equal(meta1.contentType, 'image/png');
    assert.notEqual((await fetch(tokenUrl(path, token))).status, 200, 'eski bağlantı artık GEÇERSİZ');
    // Yönetici dosyayı panelin yöntemiyle (sunucu fonksiyonu) açmaya devam eder; içerik aynı; denetim kaydı yazılır.
    await adminDb.doc('rewardClaims/legacyClaimTok1').set({ uid: null, status: 'completed', proofPath: path, rewardName: 'x', priceXp: 1 });
    const viewer = await createTestUser();
    await makeAdmin(viewer);
    const r = await viewer.call<any>('adminGetClaimProof', { claimId: 'legacyClaimTok1' });
    assert.deepEqual(new Uint8Array(Buffer.from(r.dataBase64, 'base64')), PNG, 'yönetici aynı içeriği okur');
    assert.equal(r.contentType, 'image/png');
    assert.ok(!JSON.stringify(r).includes('token') && !JSON.stringify(r).includes('http'));
    const views = await adminDb.collection('adminAudit').where('action', '==', 'view_proof').where('target', '==', 'legacyClaimTok1').get();
    assert.equal(views.size, 1);
    const [meta2] = await bucket().file(path).getMetadata();
    assert.ok(!(meta2.metadata as Record<string, unknown> | undefined)?.[DOWNLOAD_TOKEN_KEY], 'sunucu okuması anahtar oluşturmaz');
    await expectCallError((await createTestUser()).call('adminGetClaimProof', { claimId: 'legacyClaimTok1' }), 'permission-denied');
    await assertFails(getBytes(ref(env.authenticatedContext('normalUser').storage(`gs://${BUCKET}`), path)));
    await assertFails(getBytes(ref(env.unauthenticatedContext().storage(`gs://${BUCKET}`), path)));

    const again = await runRevokeProofTokens(bucket(), { apply: true });
    assert.deepEqual(again.withToken, [], 'idempotent');
    assert.equal(again.revoked, 0);
  });
});

describe('Yeni yüklemeler: sunucuda yazma (adminUploadClaimProof)', () => {
  test('anahtar OLUŞMAZ; dosya kimliksiz açılmaz; talep tamamlanabilir', async () => {
    const admin = await createTestUser();
    await makeAdmin(admin);
    const claimId = await pendingClaim();
    const { proofPath } = await admin.call<any>('adminUploadClaimProof', {
      claimId, contentType: 'image/png', dataBase64: Buffer.from(PNG).toString('base64'),
    });
    assert.match(proofPath, new RegExp(`^claimProofs/${claimId}/\\d+\\.png$`));
    const [meta] = await bucket().file(proofPath).getMetadata();
    assert.ok(!(meta.metadata as Record<string, unknown> | undefined)?.[DOWNLOAD_TOKEN_KEY], 'sunucu yüklemesinde anahtar olmamalı');
    assert.equal(meta.contentType, 'image/png');
    const [content] = await bucket().file(proofPath).download();
    assert.deepEqual(new Uint8Array(content), PNG);
    assert.notEqual((await fetch(plainUrl(proofPath))).status, 200);
    await admin.call('adminUpdateClaim', { claimId, status: 'completed', proofPath });
    assert.equal((await adminDb.doc(`rewardClaims/${claimId}`).get()).data()!.proofPath, proofPath);
  });

  test('yetki ve dosya doğrulaması: yönetici olmayan, bekleyen olmayan talep, sahte tür, büyük dosya reddedilir', async () => {
    const admin = await createTestUser();
    await makeAdmin(admin);
    const user = await createTestUser();
    const claimId = await pendingClaim();
    const ok = { claimId, contentType: 'image/png', dataBase64: Buffer.from(PNG).toString('base64') };
    await expectCallError(user.call('adminUploadClaimProof', ok), 'permission-denied');
    await expectCallError(admin.call('adminUploadClaimProof', { ...ok, contentType: 'text/html' }), 'invalid-argument');
    await expectCallError(admin.call('adminUploadClaimProof', { ...ok, contentType: 'application/pdf' }), 'invalid-argument'); // imza uyuşmuyor
    await expectCallError(admin.call('adminUploadClaimProof', { ...ok, dataBase64: '' }), 'invalid-argument');
    const big = Buffer.alloc(5 * 1024 * 1024 + 10);
    Buffer.from(PNG).copy(big);
    await expectCallError(admin.call('adminUploadClaimProof', { ...ok, dataBase64: big.toString('base64') }), 'invalid-argument');
    await expectCallError(admin.call('adminUploadClaimProof', { ...ok, claimId: 'yokBoyleTalep1' }), 'not-found');
    await admin.call('adminUpdateClaim', { claimId, status: 'rejected' });
    await expectCallError(admin.call('adminUploadClaimProof', ok), 'failed-precondition');
    const [files] = await bucket().getFiles({ prefix: `claimProofs/${claimId}/` });
    assert.equal(files.length, 0, 'reddedilen isteklerde dosya yazılmamalı');
  });
});

describe('Son doğrulama: boyut sınırı, yetki ve hata davranışı (yükleme + görüntüleme)', () => {
  const anonCall = async (name: string, data: unknown) => {
    const url = `http://${process.env.TEST_FUNCTIONS_EMULATOR_HOST}:${process.env.TEST_FUNCTIONS_EMULATOR_PORT}/${PROJECT_ID}/${REGION}/${name}`;
    const r = await fetch(url, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ data }) });
    return { status: r.status, body: await r.text() };
  };

  test('boyut sınırı: 5 MB − 1 bayt kabul, tam 5 MB ret; tür/imza her türde denetlenir', async () => {
    const admin = await createTestUser();
    await makeAdmin(admin);
    const claimId = await pendingClaim();
    const exact = Buffer.alloc(PROOF_MAX_BYTES);
    Buffer.from(PNG).copy(exact);
    await expectCallError(admin.call('adminUploadClaimProof', { claimId, contentType: 'image/png', dataBase64: exact.toString('base64') }), 'invalid-argument');
    const jpg = Buffer.alloc(PROOF_MAX_BYTES - 1);
    Buffer.from([0xff, 0xd8, 0xff, 0xe0]).copy(jpg);
    await expectCallError(admin.call('adminUploadClaimProof', { claimId, contentType: 'image/png', dataBase64: jpg.toString('base64') }), 'invalid-argument');
    await expectCallError(admin.call('adminUploadClaimProof', { claimId, contentType: 'image/gif', dataBase64: jpg.toString('base64') }), 'invalid-argument');
    await expectCallError(admin.call('adminUploadClaimProof', { claimId, contentType: 'image/jpeg', dataBase64: 123 }), 'invalid-argument');
    await expectCallError(admin.call('adminUploadClaimProof', { claimId: 'bad/../id1', contentType: 'image/jpeg', dataBase64: 'AA==' }), 'invalid-argument');
    const [none] = await bucket().getFiles({ prefix: `claimProofs/${claimId}/` });
    assert.equal(none.length, 0, 'reddedilen yüklemelerde dosya yok');
    const { proofPath } = await admin.call<any>('adminUploadClaimProof', { claimId, contentType: 'image/jpeg', dataBase64: jpg.toString('base64') });
    assert.match(proofPath, /\.jpg$/);
    const [meta] = await bucket().file(proofPath).getMetadata();
    assert.equal(Number(meta.size), PROOF_MAX_BYTES - 1);
    assert.equal(meta.contentType, 'image/jpeg');
    assert.ok(!(meta.metadata as Record<string, unknown> | undefined)?.[DOWNLOAD_TOKEN_KEY]);
    const pdfClaim = await pendingClaim();
    const pdf = await admin.call<any>('adminUploadClaimProof', { claimId: pdfClaim, contentType: 'application/pdf', dataBase64: Buffer.from('%PDF-1.4\n%test').toString('base64') });
    assert.match(pdf.proofPath, /\.pdf$/);
    // Görüntüleme büyük dosyayı da eksiksiz döndürür
    await admin.call('adminUpdateClaim', { claimId, status: 'completed', proofPath });
    const v = await admin.call<any>('adminGetClaimProof', { claimId });
    assert.equal(Buffer.from(v.dataBase64, 'base64').length, PROOF_MAX_BYTES - 1);
    assert.equal(v.contentType, 'image/jpeg');
  });

  test('yetki: oturumsuz ve yönetici olmayan reddedilir; denetim kaydı yalnızca başarılı görüntülemede', async () => {
    const admin = await createTestUser();
    await makeAdmin(admin);
    const user = await createTestUser();
    const claimId = await pendingClaim();
    const { proofPath } = await admin.call<any>('adminUploadClaimProof', { claimId, contentType: 'image/png', dataBase64: Buffer.from(PNG).toString('base64') });
    await admin.call('adminUpdateClaim', { claimId, status: 'completed', proofPath });
    for (const fn of ['adminUploadClaimProof', 'adminGetClaimProof']) {
      const r = await anonCall(fn, { claimId, contentType: 'image/png', dataBase64: Buffer.from(PNG).toString('base64') });
      assert.equal(r.status, 401, `${fn} oturumsuz`);
      assert.match(r.body, /UNAUTHENTICATED/);
    }
    await expectCallError(user.call('adminGetClaimProof', { claimId }), 'permission-denied');
    const audits = () => adminDb.collection('adminAudit').where('action', '==', 'view_proof').where('target', '==', claimId).get();
    assert.equal((await audits()).size, 0, 'reddedilen görüntülemede denetim kaydı yok');
    await admin.call('adminGetClaimProof', { claimId });
    assert.equal((await audits()).size, 1);
  });

  test('görüntüleme hataları: talep yok, kanıt yok, başka talebin yolu, dosya eksik — yol/anahtar sızdırılmaz', async () => {
    const admin = await createTestUser();
    await makeAdmin(admin);
    await expectCallError(admin.call('adminGetClaimProof', { claimId: 'yokBoyleTalep2' }), 'not-found');
    await expectCallError(admin.call('adminGetClaimProof', {}), 'invalid-argument');
    const noProof = await pendingClaim();
    await expectCallError(admin.call('adminGetClaimProof', { claimId: noProof }), 'not-found');
    const other = await pendingClaim();
    await adminDb.doc(`rewardClaims/${other}`).update({ proofPath: `claimProofs/${noProof}/1700000000300.png` });
    await expectCallError(admin.call('adminGetClaimProof', { claimId: other }), 'not-found');
    const missing = await pendingClaim();
    const missingPath = `claimProofs/${missing}/1700000000301.png`;
    await adminDb.doc(`rewardClaims/${missing}`).update({ proofPath: missingPath });
    let err: { code?: string; message?: string } = {};
    await admin.call('adminGetClaimProof', { claimId: missing }).catch((e) => (err = e));
    assert.ok(err.code, 'eksik dosya hata vermeli');
    assert.ok(!String(err.message).includes(missingPath) && !/token|http/i.test(String(err.message)), 'hata yol/bağlantı içermez');
    const views = await adminDb.collection('adminAudit').where('action', '==', 'view_proof').where('target', 'in', [noProof, other, missing]).get();
    assert.equal(views.size, 0, 'başarısız görüntülemede denetim kaydı yok');
  });
});

describe('Aktif kural storage.rules (2026-11-27\'de etkinleştirildi)', () => {
  let env: RulesTestEnvironment;
  before(async () => {
    env = await rulesEnv('storage.rules');
  });
  after(async () => env?.cleanup());

  test('istemci erişimi herkese kapalı (yönetici dahil: okuma ve yazma yalnızca sunucu fonksiyonlarıyla)', async () => {
    const path = 'claimProofs/candidateRules1/1700000000200.png';
    await bucket().file(path).save(Buffer.from(PNG), { contentType: 'image/png', resumable: false });
    const st = (c: { storage: (b?: string) => unknown }) => ref(c.storage(`gs://${BUCKET}`) as never, path);
    const admin = env.authenticatedContext('admin1', { admin: true });
    await assertFails(uploadBytes(st(admin), PNG, { contentType: 'image/png' }));
    await assertFails(uploadBytes(st(env.authenticatedContext('normalUser')), PNG, { contentType: 'image/png' }));
    await assertFails(getBytes(st(admin)));
    await assertFails(getBytes(st(env.authenticatedContext('normalUser'))));
    await assertFails(getBytes(st(env.unauthenticatedContext())));
  });

  test('diğer Storage işlemleri etkilenmez: kanıt dışı her yolda sonuç önceki kuralla aynı (hepsi kapalı)', async () => {
    const paths = ['avatars/u1/a.png', 'users/u1/photo.jpg', 'books/b1/cover.png', 'public/x.txt', 'claimProofs/c1', 'other/claimProofs/c1/1.png'];
    for (const p of paths) await bucket().file(p).save(Buffer.from(PNG), { contentType: 'image/png', resumable: false });
    const outcome = async (e: RulesTestEnvironment) => {
      const res: string[] = [];
      const ctxs = { anon: e.unauthenticatedContext(), user: e.authenticatedContext('normalUser'), admin: e.authenticatedContext('admin1', { admin: true }) };
      for (const p of paths)
        for (const [name, c] of Object.entries(ctxs)) {
          const r = ref(c.storage(`gs://${BUCKET}`) as never, p);
          const read = await getBytes(r).then(() => 'ok', () => 'deny');
          const write = await uploadBytes(r, PNG, { contentType: 'image/png' }).then(() => 'ok', () => 'deny');
          res.push(`${p}|${name}|${read}|${write}`);
        }
      return res;
    };
    const now = await outcome(env);
    await env.cleanup();
    const legacy = await rulesEnv({ text: LEGACY_RULES });
    const before = await outcome(legacy);
    await legacy.cleanup();
    env = await rulesEnv('storage.rules');
    assert.deepEqual(now, before, 'kanıt dışı yollarda davranış değişmemeli');
    assert.ok(now.every((l) => l.endsWith('|deny|deny')), 'kanıt dışı yollar istemciye kapalı');
    // Sunucu fonksiyonları aktif kural altında çalışır (Admin SDK kuralları atlar)
    const admin = await createTestUser();
    await makeAdmin(admin);
    const claimId = await pendingClaim();
    const { proofPath } = await admin.call<any>('adminUploadClaimProof', { claimId, contentType: 'image/png', dataBase64: Buffer.from(PNG).toString('base64') });
    await admin.call('adminUpdateClaim', { claimId, status: 'completed', proofPath });
    const v = await admin.call<any>('adminGetClaimProof', { claimId });
    assert.deepEqual(new Uint8Array(Buffer.from(v.dataBase64, 'base64')), PNG);
    await assertFails(getBytes(ref(env.authenticatedContext('admin1', { admin: true }).storage(`gs://${BUCKET}`), proofPath)));
  });
});
