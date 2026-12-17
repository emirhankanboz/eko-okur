/**
 * Android yayın imzalama hazırlığı + yedeklerde gizli bilgi koruması (2026-12-05).
 * - Gradle: parolalar YALNIZCA geçici ortam değişkenlerinden; key.properties'te parola alanı yasak; anahtar proje DIŞINDA;
 *   anahtar/parola yoksa release durur (debug imzasına düşülmez); debug/profile etkilenmez.
 * - scripts/build-android-release.ps1: gizli giriş, -storepass:env, ortam temizliği, Gradle/Kotlin daemon durdurma.
 * - scripts/backup-project.py: önceki yedek özellikleri aynen + anahtar/parola/kimlik bilgisi içeren dosyalar yedeğe giremez.
 * Not: bu dosya da yedek taramasından geçer; gizli bilgi işaretleri bu yüzden parça parça birleştirilerek üretilir.
 */
import { describe, test, before, after } from 'node:test';
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { existsSync, mkdirSync, mkdtempSync, readdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, resolve } from 'node:path';

const repoRoot = resolve(process.cwd(), '..');
const read = (p: string) => readFileSync(resolve(repoRoot, p), 'utf8').replace(/^\uFEFF/, '').replace(/\r\n/g, '\n');
const gradle = () => read('app/android/app/build.gradle.kts');
const backupScript = resolve(repoRoot, 'scripts/backup-project.py');

// ---------------- Gradle imzalama yapılandırması ----------------
describe('Android release imzalama (Gradle)', () => {
  test('parolalar yalnızca ortam değişkenlerinden okunur; dosyadan parola okunmaz', () => {
    const g = gradle();
    assert.match(g, /val releaseStorePasswordEnv = "EKO_UPLOAD_STORE_PASSWORD"/);
    assert.match(g, /val releaseKeyPasswordEnv = "EKO_UPLOAD_KEY_PASSWORD"/);
    assert.match(g, /fun envSecret\(name: String\): String\? = System\.getenv\(name\)/);
    assert.match(g, /storePassword = envSecret\(releaseStorePasswordEnv\)/);
    assert.match(g, /keyPassword = envSecret\(releaseKeyPasswordEnv\) \?: envSecret\(releaseStorePasswordEnv\)/);
    assert.ok(!/getProperty\("(storePassword|keyPassword)"\)/.test(g), 'key.properties içinden parola okunmaz');
    assert.ok(!/keystoreProp\(/.test(g), 'eski dosyadan-parola yardımcısı kaldırıldı');
  });

  test('key.properties içinde parola alanı varsa HER derleme durur', () => {
    const g = gradle();
    assert.match(g, /stringPropertyNames\(\)\.filter \{ it\.lowercase\(\)\.contains\("pass"\) \}/);
    assert.match(g, /if \(plaintext\.isNotEmpty\(\)\) \{\n\s+throw GradleException\(/);
  });

  test('anahtar mutlak yolda ve proje klasörünün DIŞINDA olmalı', () => {
    const g = gradle();
    assert.match(g, /val repoRootDir: File = rootProject\.projectDir\.parentFile\.parentFile\.canonicalFile/);
    assert.match(g, /!store\.isAbsolute -> problems \+=/);
    assert.match(g, /store\.canonicalFile\.toPath\(\)\.startsWith\(repoRootDir\.toPath\(\)\) ->/);
    assert.match(g, /!store\.isFile -> problems \+=/);
  });

  test('release görevi imzalama hazır değilse durur; debug imzasına düşülmez; configuration cache reddedilir', () => {
    const g = gradle();
    assert.match(g, /gradle\.taskGraph\.whenReady \{/);
    assert.match(g, /val wantsRelease = allTasks\.any \{ it\.project == appProject && it\.name\.contains\("Release"\) \}/);
    assert.match(g, /if \(!wantsRelease\) return@whenReady/);
    assert.match(g, /val problems = releaseSigningProblems\(\)\.toMutableList\(\)/);
    assert.match(g, /isConfigurationCacheRequested/);
    assert.match(g, /if \(envSecret\(releaseStorePasswordEnv\) == null\)/);
    assert.match(g, /signingConfigs\.findByName\("release"\)\?\.let \{ signingConfig = it \}/);
    assert.ok(!/signingConfigs\.getByName\("debug"\)/.test(g), 'release debug anahtarıyla imzalanmaz');
    assert.ok(!/signingConfig\s*=\s*signingConfigs\.debug/.test(g));
    // Hata iletisi sorunları listeler ama parola DEĞERİ içermez (yalnızca değişken ADI).
    assert.ok(!/\$\{?envSecret/.test(g), 'parola değeri iletilere gömülmez');
  });

  test('key.properties.example yalnızca gizli olmayan alanları içerir', () => {
    const ex = read('app/android/key.properties.example');
    const keys = ex.split('\n').filter((l) => l.trim() && !l.trim().startsWith('#')).map((l) => l.split('=')[0].trim());
    assert.deepEqual(keys.sort(), ['keyAlias', 'storeFile']);
    assert.match(ex, /^storeFile=C:\/Users\/KULLANICI\/\.eko-okur-imza\/upload-keystore\.jks$/m);
    assert.ok(!/^\s*[^#\n]*pass/im.test(ex), 'şablonda parola alanı yok');
  });

  test('key.properties, jks, keystore, p12 git tarafından yok sayılır', () => {
    for (const p of ['app/android/key.properties', 'app/android/app/upload-keystore.jks', 'x/upload.keystore', 'x/a.p12', '.env']) {
      const r = spawnSync('git', ['-C', repoRoot, 'check-ignore', '-q', p]);
      assert.equal(r.status, 0, `${p} yok sayılmalı`);
    }
    const r = spawnSync('git', ['-C', repoRoot, 'ls-files', '-z'], { encoding: 'utf8' });
    const tracked = r.stdout.split('\0').filter((f) => /(\.jks|\.keystore|\.p12|\.pfx|(^|\/)key\.properties)$/i.test(f));
    assert.deepEqual(tracked, [], 'depoda izlenen anahtar/imza yapılandırması yok');
  });
});

describe('scripts/build-android-release.ps1', () => {
  const ps = () => read('scripts/build-android-release.ps1');

  test('parola gizli girişle alınır, keytool\'a ortam değişkeniyle verilir; dosyaya/loga yazılmaz', () => {
    const s = ps();
    assert.match(s, /Read-Host -AsSecureString/);
    assert.match(s, /ZeroFreeBSTR/);
    assert.match(s, /"-storepass:env", \$StoreEnv/);
    assert.ok(!/-storepass\s+\$|-storepass'|-keypass/.test(s), 'parola komut satırı argümanı olarak verilmez');
    assert.ok(!/Start-Transcript|Out-File|Set-Content|Add-Content|Export-Clixml|ConvertFrom-SecureString/.test(s));
    assert.ok(!/Write-Host[^\n]*\$env:/.test(s), 'ortam değişkeni değeri yazdırılmaz');
    const code = s.split('\n').filter((l) => !/^\s*#/.test(l)).join('\n'); // yorum satırları hariç
    const defines = code.match(/--dart-define=[A-Z_]+=\w+/g) ?? [];
    assert.deepEqual(defines, ['--dart-define=APP_CHECK=true'],
      'release bayraksız (canlı); yalnızca isteğe bağlı -AppCheck bayrağı var; emulator/debug token bayrağı yok');
    assert.ok(!/USE_EMULATOR=|EMULATOR_HOST=|APP_CHECK_DEBUG_TOKEN|ALLOW_LIVE_FIREBASE=/.test(s));
    assert.match(s, /param\(\[switch\]\$CheckOnly, \[switch\]\$AppCheck\)/);
  });

  test('bitince parola değişkenleri silinir, Gradle ve bu derlemede başlayan Kotlin daemonları durdurulur', () => {
    const s = ps();
    const fin = s.slice(s.indexOf('\n} finally {\n'));
    assert.ok(fin.length > 20, 'en dıştaki finally bloğu');
    assert.match(fin, /Remove-Item "env:\$StoreEnv", "env:\$KeyEnv"/);
    assert.match(fin, /--stop/);
    assert.match(fin, /KotlinCompileDaemon' -and \$_\.CreationDate -ge \$startedAt/);
  });

  test('anahtar proje dışında olmalı; key.properties parola alanı reddedilir; AAB imzası anahtarla eşleşmeli', () => {
    const s = ps();
    assert.match(s, /proje klasörünün İÇİNDE olamaz/);
    assert.match(s, /\$_\.ToLower\(\)\.Contains\('pass'\)/);
    assert.match(s, /if \(\$aabFp -ne \$keyFp\)/);
  });

  test('yalnızca yerel derleme: yükleme/dağıtım komutu yok', () => {
    const s = ps();
    assert.ok(!/firebase\s+deploy|bundletool|androidpublisher|fastlane|supply|gcloud/i.test(s));
  });
});

// ---------------- Yedekleme betiği ----------------
const PEM = '-----BEGIN ' + 'PRIVATE KEY-----\nMIIB\n-----END ' + 'PRIVATE KEY-----\n';
const SERVICE_ACCOUNT = '{"type": "service_' + 'account", "project_id": "x"}';
const REFRESH = '{"refresh_' + 'token": "1//0abcdefghijklmnop"}';
const PKCS12_HEAD = Buffer.from([0x30, 0x82, 0x0a, 0x00, 0x02, 0x01, 0x03, 0x30, 0x82, 0x09, 0xb0,
  0x06, 0x09, 0x2a, 0x86, 0x48, 0x86, 0xf7, 0x0d, 0x01, 0x07, 0x01, 0xa0, 0x82, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]);
const JKS_HEAD = Buffer.from([0xfe, 0xed, 0xfe, 0xed, 0, 0, 0, 2, 0, 0, 0, 1]);

let work = '';
const git = (repo: string, ...args: string[]) => {
  const r = spawnSync('git', ['-C', repo, '-c', 'user.name=t', '-c', 'user.email=t@example.test',
    '-c', 'commit.gpgsign=false', '-c', 'core.autocrlf=false', ...args], { encoding: 'utf8' });
  assert.equal(r.status, 0, r.stderr);
  return r.stdout;
};
let n = 0;
/** Temiz bir örnek depo: izlenen dosya, izlenmeyen dosya, yok sayılan key.properties, emulator-data. */
function makeRepo(): string {
  const repo = join(work, `repo${++n}`);
  mkdirSync(join(repo, 'emulator-data/firestore_export'), { recursive: true });
  mkdirSync(join(repo, 'app/android'), { recursive: true });
  writeFileSync(join(repo, '.gitignore'), '**/android/key.properties\n**/*.jks\nbuild/\n');
  writeFileSync(join(repo, 'README.md'), 'merhaba\n');
  writeFileSync(join(repo, 'app/android/key.properties.example'), 'storeFile=C:/x/upload.jks\nkeyAlias=upload\n');
  writeFileSync(join(repo, 'emulator-data/firebase-export-metadata.json'), '{}');
  writeFileSync(join(repo, 'emulator-data/firestore_export/a.overall_export_metadata'), 'x');
  git(repo, 'init', '-q');
  git(repo, 'add', '-A');
  git(repo, 'commit', '-q', '-m', 'ilk');
  writeFileSync(join(repo, 'notes.txt'), 'izlenmeyen ama yok sayılmayan\n');
  writeFileSync(join(repo, 'app/android/key.properties'), 'storeFile=C:/x/upload.jks\nkeyAlias=upload\n'); // yok sayılır
  return repo;
}
function backup(repo: string, label: string, backups = join(work, 'backups'), extra: string[] = []) {
  const r = spawnSync('python', ['-I', backupScript, repo, backups, label, ...extra], { encoding: 'utf8' });
  return { status: r.status, out: (r.stdout ?? '') + (r.stderr ?? ''), dir: join(backups, label) };
}
function expectBlocked(repo: string, rule: RegExp, path: RegExp) {
  const r = backup(repo, `blocked${++n}`);
  assert.equal(r.status, 2, r.out);
  assert.match(r.out, /ENGELLENDİ/);
  assert.match(r.out, rule);
  assert.match(r.out, path);
  assert.ok(!existsSync(r.dir), 'engellenen yedekte hiçbir dosya oluşturulmaz');
  return r.out;
}

describe('scripts/backup-project.py — yedek özellikleri ve gizli bilgi koruması', () => {
  before(() => { work = mkdtempSync(join(tmpdir(), 'eko-backup-test-')); });
  after(() => { if (work) rmSync(work, { recursive: true, force: true }); });

  test('temiz depo: ZIP + bundle + emulator-data + SHA256SUMS üretilir ve doğrulanır (önceki özellikler aynen)', () => {
    const repo = makeRepo();
    const r = backup(repo, 'ok');
    assert.equal(r.status, 0, r.out);
    assert.match(r.out, /Gizli bilgi denetimi: temiz/);
    assert.match(r.out, /ok: zip 6 dosya, emulator-data 2 dosya, bundle ok=True, HATA=0/);
    const files = readdirSync(r.dir).sort();
    assert.deepEqual(files, ['EkoOkur-git-history-ok.bundle', 'EkoOkur-source-ok.zip', 'SHA256SUMS.txt', 'emulator-data-ok']);
    const sums = readFileSync(join(r.dir, 'SHA256SUMS.txt'), 'utf8');
    assert.match(sums, /EkoOkur\/notes\.txt/, 'izlenmeyen (yok sayılmayan) dosya yedekte');
    assert.match(sums, /EkoOkur\/app\/android\/key\.properties\.example/);
    assert.ok(!/EkoOkur\/app\/android\/key\.properties\n/.test(sums), 'yok sayılan key.properties yedeğe girmez');
    assert.match(sums, /emulator-data-ok\/firebase-export-metadata\.json/);
    // Aynı etiket tekrar: üzerine yazılmaz.
    const again = backup(repo, 'ok');
    assert.equal(again.status, 2);
    assert.match(again.out, /HEDEF ZATEN VAR/);
  });

  test('--check-only yalnızca denetler, dosya yazmaz', () => {
    const repo = makeRepo();
    const r = backup(repo, 'check', join(work, 'backups'), ['--check-only']);
    assert.equal(r.status, 0, r.out);
    assert.ok(!existsSync(r.dir));
  });

  test('yok sayılmamış imza dosyaları engellenir (key.properties, jks, keystore, p12, pem, .env, servis hesabı)', () => {
    const cases: Array<[string, string | Buffer, RegExp]> = [
      ['config/key.properties', 'storeFile=C:/x/u.jks\n', /Android imzalama yapılandırması/],
      ['keys/upload.keystore', JKS_HEAD, /imza anahtarı deposu/],
      ['keys/upload.p12', PKCS12_HEAD, /PKCS12 anahtar deposu/],
      ['certs/server.pem', 'x', /PEM anahtar/],
      ['.env.production', 'A=1', /ortam\/gizli değişken/],
      ['functions/eko-okur-firebase-adminsdk-abc.json', '{}', /servis hesabı anahtarı/],
      ['functions/serviceAccountKey.json', '{}', /servis hesabı anahtarı/],
      ['ops/application_default_credentials.json', '{}', /ADC kimlik bilgisi/],
    ];
    for (const [rel, body, rule] of cases) {
      const repo = makeRepo();
      mkdirSync(join(repo, rel, '..'), { recursive: true });
      writeFileSync(join(repo, rel), body);
      expectBlocked(repo, rule, new RegExp(rel.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')));
    }
  });

  test('içerik taraması: uzantısı değiştirilmiş anahtar deposu, özel anahtar, servis hesabı, belirteç, parola', () => {
    const cases: Array<[string, string | Buffer, RegExp]> = [
      ['assets/data.bin', JKS_HEAD, /anahtar deposu \(ikili imza\)/],
      ['assets/upload.dat', Buffer.concat([PKCS12_HEAD, Buffer.alloc(64)]), /anahtar deposu \(ikili imza\)/],
      ['docs/notlar.md', `bak:\n${PEM}`, /özel anahtar bloğu/],
      ['tools/sa.json', SERVICE_ACCOUNT, /servis hesabı JSON/],
      ['tools/adc-copy.txt', REFRESH, /OAuth yenileme belirteci/],
      ['app/android/signing.properties', 'storeFile=x\nstorePassword=gercekdeger\n', /\.properties dosyasında parola/],
      ['scripts/kolay.ps1', '$env:EKO_UPLOAD_' + "STORE_PASSWORD = 'gizli'\n", /imza parolası ataması/],
    ];
    for (const [rel, body, rule] of cases) {
      const repo = makeRepo();
      mkdirSync(join(repo, rel, '..'), { recursive: true });
      writeFileSync(join(repo, rel), body);
      const out = expectBlocked(repo, rule, new RegExp(rel.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')));
      assert.ok(!out.includes('gercekdeger') && !out.includes('gizli\'') && !out.includes('MIIB'), 'içerik yazdırılmaz');
    }
  });

  test('git GEÇMİŞİNDE bulunmuş anahtar dosyası (sonradan silinmiş olsa da) bundle yüzünden engellenir', () => {
    const repo = makeRepo();
    mkdirSync(join(repo, 'sec'), { recursive: true });
    writeFileSync(join(repo, 'sec/upload.keystore'), JKS_HEAD);
    git(repo, 'add', '-f', 'sec/upload.keystore');
    git(repo, 'commit', '-q', '-m', 'yanlışlıkla');
    git(repo, 'rm', '-q', 'sec/upload.keystore');
    git(repo, 'commit', '-q', '-m', 'sil');
    expectBlocked(repo, /imza anahtarı deposu/, /git geçmişi: sec\/upload\.keystore/);
  });

  test('emulator-data içinde anahtar dosyası engellenir', () => {
    const repo = makeRepo();
    writeFileSync(join(repo, 'emulator-data/release.jks'), JKS_HEAD); // .gitignore'da olsa da kopya yedeğe girerdi
    expectBlocked(repo, /imza anahtarı deposu/, /emulator-data\/release\.jks/);
  });

  test('yedek klasörü proje klasörünün içinde olamaz', () => {
    const repo = makeRepo();
    const r = backup(repo, 'ic', join(repo, 'yedekler'));
    assert.equal(r.status, 2, r.out);
    assert.match(r.out, /yedek klasörü proje klasörünün içinde olamaz/);
    assert.ok(!existsSync(join(repo, 'yedekler')));
  });

  test('şablonlar serbest: key.properties.example ve .env.example (gizli değer içermedikçe)', () => {
    const repo = makeRepo();
    writeFileSync(join(repo, '.env.example'), 'API_URL=\n');
    assert.equal(backup(repo, 'tpl', join(work, 'backups'), ['--check-only']).status, 0);
  });

  test('GERÇEK proje deposu temiz: izlenen/izlenmeyen dosyalarda, emulator-data ve git geçmişinde gizli bilgi yok', () => {
    const r = backup(repoRoot, 'gercek-depo-denetimi', join(work, 'backups'), ['--check-only']);
    assert.equal(r.status, 0, r.out);
    assert.match(r.out, /Gizli bilgi denetimi: temiz/);
  });
});
