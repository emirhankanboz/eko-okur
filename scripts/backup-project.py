"""Eko Okur proje yedeği (2026-12-05; önceki geçici betikten kalıcı hâle getirildi).

Üretir: kaynak ZIP (git'in izlediği + yok sayılmayan izlenmeyen dosyalar) + tam git geçmişi bundle'ı +
emulator-data kopyası + SHA256SUMS.txt; ardından doğrular (ZIP CRC + içerik SHA-256, bundle verify, emulator-data).

GİZLİ BİLGİ KORUMASI (yedek oluşturulmadan ÖNCE; ihlalde hiçbir şey yazılmaz, çıkış kodu 2):
  - İmza anahtarı / özel anahtar / kimlik bilgisi DOSYA ADLARI (jks, keystore, p12, pem, key.properties,
    .env, servis hesabı JSON'u, ADC, ...) ZIP'e, emulator-data kopyasına veya git GEÇMİŞİNE (bundle) giremez.
  - İçerik taraması: özel anahtar blokları, servis hesabı JSON'u, OAuth yenileme belirteci, JKS/JCEKS/PKCS12
    anahtar deposu (uzantısı değiştirilmiş olsa bile), .properties dosyasında parola, EKO_UPLOAD_*_PASSWORD ataması.
  - Hedef klasör proje klasörünün içinde olamaz.
  Bulgular yalnızca DOSYA YOLU + KURAL adıyla yazılır; dosya içeriği/değeri asla yazdırılmaz.
  Git'in yok saydığı dosyalar (ör. app/android/key.properties) zaten yedeğe GİRMEZ.

Kullanım:
  python -I scripts/backup-project.py <repo> <yedek_klasörü> <etiket>
  python -I scripts/backup-project.py <repo> <yedek_klasörü> <etiket> --check-only   # yalnızca gizli bilgi denetimi
Çıkış kodu: 0 başarılı, 1 doğrulama hatası, 2 gizli bilgi/hedef denetimi engelledi.
"""
import fnmatch, hashlib, os, re, shutil, subprocess, sys, zipfile

# ---------------- Gizli bilgi kuralları ----------------
# Dosya ADI (küçük harfe çevrilmiş taban ad) kalıpları → kural adı.
DENY_NAME_PATTERNS = [
    ('*.jks', 'imza anahtarı deposu'),
    ('*.keystore', 'imza anahtarı deposu'),
    ('*.p12', 'PKCS12 anahtar deposu'),
    ('*.pfx', 'PKCS12 anahtar deposu'),
    ('*.pem', 'PEM anahtar/sertifika'),
    ('*.key', 'özel anahtar'),
    ('*.p8', 'özel anahtar'),
    ('*.ppk', 'özel anahtar'),
    ('*.kdbx', 'parola kasası'),
    ('id_rsa*', 'SSH anahtarı'),
    ('id_ecdsa*', 'SSH anahtarı'),
    ('id_ed25519*', 'SSH anahtarı'),
    ('key.properties', 'Android imzalama yapılandırması'),
    ('.env', 'ortam/gizli değişken dosyası'),
    ('.env.*', 'ortam/gizli değişken dosyası'),
    ('serviceaccount*.json', 'servis hesabı anahtarı'),
    ('*-adminsdk-*.json', 'servis hesabı anahtarı'),
    ('client_secret*.json', 'OAuth istemci sırrı'),
    ('credentials.json', 'kimlik bilgisi'),
    ('application_default_credentials.json', 'ADC kimlik bilgisi'),
    ('.git-credentials', 'git kimlik bilgisi'),
    ('.netrc', 'kimlik bilgisi'),
]
# Şablon/örnek dosyalar serbest (içerikleri yine taranır).
ALLOW_NAMES = {'.env.example', 'key.properties.example'}

CONTENT_RULES = [
    (re.compile(rb'-----BEGIN (?:[A-Z0-9]+ )*PRIVATE KEY'), 'özel anahtar bloğu'),
    (re.compile(rb'"type"\s*:\s*"service_account"'), 'servis hesabı JSON'),
    (re.compile(rb'"refresh_token"\s*:\s*"[^"]{10,}'), 'OAuth yenileme belirteci'),
    (re.compile(rb'(?m)^[ \t]*(?:\$env:)?EKO_UPLOAD_(?:STORE|KEY)_PASSWORD[ \t]*=[ \t]*[\'"]?[^\s\'"]'),
     'imza parolası ataması'),
]
# Yalnızca *.properties dosyalarında: parola alanına değer yazılmış.
PROPERTIES_PASSWORD = re.compile(rb'(?im)^[ \t]*[a-z0-9_.]*pass[a-z0-9_.]*[ \t]*[=:][ \t]*\S')
MAX_SCAN_BYTES = 8 * 1024 * 1024


def keystore_magic(head: bytes) -> bool:
    """JKS (FEEDFEED) / JCEKS (CECECECE) / PKCS12 (PFX: SEQUENCE, sürüm 3, pkcs7-data) imzası."""
    if head[:4] in (b'\xfe\xed\xfe\xed', b'\xce\xce\xce\xce'):
        return True
    if len(head) >= 32 and head[0] == 0x30 and head[1] in (0x80, 0x81, 0x82, 0x83, 0x84):
        n = 0 if head[1] == 0x80 else head[1] - 0x80
        if head[2 + n:5 + n] == b'\x02\x01\x03' and b'\x06\x09\x2a\x86\x48\x86\xf7\x0d\x01\x07\x01' in head[:48]:
            return True
    return False


def name_violation(rel_path: str):
    base = rel_path.replace('\\', '/').rsplit('/', 1)[-1].lower()
    if base in ALLOW_NAMES:
        return None
    for pat, rule in DENY_NAME_PATTERNS:
        if fnmatch.fnmatchcase(base, pat):
            return rule
    return None


def content_violation(path: str, rel_path: str):
    try:
        if os.path.getsize(path) > MAX_SCAN_BYTES:
            with open(path, 'rb') as f:
                head = f.read(64)
            return 'anahtar deposu (ikili imza)' if keystore_magic(head) else None
        with open(path, 'rb') as f:
            data = f.read()
    except OSError as e:
        return f'okunamadı ({e.__class__.__name__})'
    if keystore_magic(data[:64]):
        return 'anahtar deposu (ikili imza)'
    for rx, rule in CONTENT_RULES:
        if rx.search(data):
            return rule
    if rel_path.lower().endswith('.properties') and PROPERTIES_PASSWORD.search(data):
        return '.properties dosyasında parola'
    return None


def inside(child: str, parent: str) -> bool:
    c = os.path.normcase(os.path.realpath(child))
    p = os.path.normcase(os.path.realpath(parent))
    return c == p or c.startswith(p.rstrip(os.sep) + os.sep)


def secret_findings(repo: str, files, ed_src: str):
    findings = []
    for f in files:
        rule = name_violation(f) or content_violation(os.path.join(repo, f), f)
        if rule:
            findings.append((f, rule))
    if os.path.isdir(ed_src):
        for root, _, fs in os.walk(ed_src):
            for fn in fs:
                p = os.path.join(root, fn)
                rel = os.path.relpath(p, repo).replace(os.sep, '/')
                with open(p, 'rb') as fh:
                    head = fh.read(64)
                rule = name_violation(rel) or (keystore_magic(head) and 'anahtar deposu (ikili imza)')
                if rule:
                    findings.append((rel, rule))
    # Git geçmişi (bundle tüm geçmişi taşır): geçmişte hiç bulunmuş yasaklı dosya adları.
    hist = subprocess.run(['git', '-C', repo, 'log', '--all', '--format=', '--name-only', '-z'],
                          capture_output=True, check=True).stdout.decode('utf-8', 'replace')
    for path in sorted({p.strip() for p in hist.replace('\n', '\0').split('\0') if p.strip()}):
        rule = name_violation(path)
        if rule:
            findings.append((f'git geçmişi: {path}', rule))
    return findings


def sha(p):
    h = hashlib.sha256()
    with open(p, 'rb') as f:
        for b in iter(lambda: f.read(1 << 20), b''):
            h.update(b)
    return h.hexdigest()


def main(argv):
    args = [a for a in argv if not a.startswith('--')]
    check_only = '--check-only' in argv
    if len(args) != 3:
        print(__doc__)
        return 2
    repo, backups, label = args
    repo = os.path.realpath(repo)
    out = os.path.join(backups, label)
    if inside(backups, repo):
        print(f'ENGELLENDİ: yedek klasörü proje klasörünün içinde olamaz: {backups}')
        return 2
    if not check_only and os.path.exists(out):
        print(f'HEDEF ZATEN VAR: {out}')
        return 2

    files = subprocess.run(['git', '-C', repo, 'ls-files', '-z', '--cached', '--others', '--exclude-standard'],
                           capture_output=True, check=True).stdout.decode('utf-8').split('\0')
    files = sorted(f for f in files if f and os.path.isfile(os.path.join(repo, f)))
    ed_src = os.path.join(repo, 'emulator-data')

    findings = secret_findings(repo, files, ed_src)
    if findings:
        print(f'ENGELLENDİ: {len(findings)} gizli bilgi şüphesi — yedek OLUŞTURULMADI (içerik gösterilmez):')
        for path, rule in findings:
            print(f'  - {path}  [{rule}]')
        return 2
    print(f'Gizli bilgi denetimi: temiz ({len(files)} dosya + emulator-data + git geçmişi).')
    if check_only:
        return 0
    if not os.path.isdir(ed_src):
        print(f'emulator-data bulunamadı: {ed_src}')
        return 1

    os.makedirs(out)
    zip_name = f'EkoOkur-source-{label}.zip'
    zip_path = os.path.join(out, zip_name)
    src_sums = {}
    with zipfile.ZipFile(zip_path, 'w', zipfile.ZIP_DEFLATED) as z:
        for f in files:
            p = os.path.join(repo, f)
            src_sums['EkoOkur/' + f] = sha(p)
            z.write(p, 'EkoOkur/' + f)

    bundle_name = f'EkoOkur-git-history-{label}.bundle'
    bundle_path = os.path.join(out, bundle_name)
    subprocess.run(['git', '-C', repo, 'bundle', 'create', bundle_path, '--all'], check=True, capture_output=True)

    ed_name = f'emulator-data-{label}'
    ed_dst = os.path.join(out, ed_name)
    shutil.copytree(ed_src, ed_dst)
    ed_sums = {}
    for root, _, fs in os.walk(ed_dst):
        for fn in sorted(fs):
            p = os.path.join(root, fn)
            rel = os.path.relpath(p, out).replace(os.sep, '/')
            ed_sums[rel] = sha(p)

    with open(os.path.join(out, 'SHA256SUMS.txt'), 'w', encoding='utf-8', newline='\n') as f:
        f.write(f'# Eko Okur yedeği {label} — SHA-256\n\n## Yedek dosyaları\n')
        f.write(f'{sha(zip_path)}  {zip_name}\n{sha(bundle_path)}  {bundle_name}\n\n## {ed_name}/\n')
        for k, v in ed_sums.items():
            f.write(f'{v}  {k}\n')
        f.write('\n## ZIP içeriği\n')
        for k in sorted(src_sums):
            f.write(f'{src_sums[k]}  {k}\n')

    # --- Doğrulama ---
    errors = 0
    with zipfile.ZipFile(zip_path) as z:
        bad = z.testzip()
        if bad:
            print('ZIP CRC HATASI:', bad)
            errors += 1
        names = z.namelist()
        if len(names) != len(files):
            print('ZIP dosya sayısı uyuşmuyor')
            errors += 1
        for n in names:
            if hashlib.sha256(z.read(n)).hexdigest() != src_sums[n]:
                print('ZIP içerik farkı:', n)
                errors += 1
    r = subprocess.run(['git', '-C', repo, 'bundle', 'verify', bundle_path], capture_output=True, text=True)
    if r.returncode != 0:
        print('BUNDLE DOĞRULANAMADI', r.stderr)
        errors += 1
    for k, v in ed_sums.items():
        srcp = os.path.join(ed_src, os.path.relpath(k, ed_name))
        if sha(srcp) != v:
            print('emulator-data farkı:', k)
            errors += 1
    print(f'{label}: zip {len(names)} dosya, emulator-data {len(ed_sums)} dosya, bundle ok={r.returncode == 0}, HATA={errors}')
    return 1 if errors else 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
