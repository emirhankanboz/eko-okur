# Yönetici paneli web derlemesi + yasal sayfa doğrulaması (D8, 2026-11-28; N-1/N-2 düzeltmesi 2026-11-28).
#
#   powershell -ExecutionPolicy Bypass -File .\scripts\build-admin-web.ps1 -Mode emulator   # yerel Hosting emulator testi
#   powershell -ExecutionPolicy Bypass -File .\scripts\build-admin-web.ps1 -Mode release    # canlı deploy ÖNCESİ (flutterfire configure sonrası)
#
# 1) Gizlilik/hesap silme sayfalarını TEK KAYNAKTAN yeniden üretir (scripts/build_legal_pages.py → admin/web/...).
# 2) Flutter web derlemesi — İKİ MOD DA `--release` (dart2js, üretimle aynı derleme modu):
#    emulator: USE_EMULATOR=true + LOCAL_EMULATOR_RELEASE=true → panel YALNIZCA 127.0.0.1/localhost'tan açılır
#              (admin/lib/firebase_target.dart). profile modu KULLANILMAZ: firebase_core_web 3.12.0 profile modunu
#              debug sayar, firebase_auth_web saymaz → JS dinleyicileri ortak 'no-op' anahtarıyla birbirini iptal eder,
#              ilk oturum olayı gelmez ve panel yükleme ekranında kalır (N-1; FlutterFire #18729).
#    release : emulator bayrakları OLMADAN (canlı proje kimliği firebase_options.dart'tan).
#    `--no-web-resources-cdn`: CanvasKit (JS + WASM) www.gstatic.com yerine derlemenin kendi canvaskit/ klasöründen
#    yüklenir (N-2). Roboto admin/assets/fonts/roboto'dan gömülüdür (fonts.gstatic.com isteği yok).
#    Firebase JS SDK FlutterFire tarafından www.gstatic.com/firebasejs/<sürüm>/ adresinden yüklenir (bilinçli; bkz. devir notu).
# 3) Çıktıyı doğrular: yasal sayfalar admin/web ile BİREBİR aynı; yerel CanvasKit etkin ve dosyaları mevcut; Roboto
#    FontManifest'te; eko-admin-build.json işaret dosyası (mod + main.dart.js SHA-256) yazılır. Hosting deploy'u
#    (firebase.json predeploy → scripts/check-admin-web-build.js) yalnızca mode=release işaretli derlemeyi kabul eder.
# Deploy YAPMAZ. Geliştirme akışı (scripts\run-admin-emulator.ps1, debug) DEĞİŞMEDİ.
param([ValidateSet('emulator', 'release')][string]$Mode = 'emulator')
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Push-Location $root
try {
  python -I scripts/build_legal_pages.py
  if ($LASTEXITCODE -ne 0) { throw 'Yasal sayfalar üretilemedi.' }
  Push-Location admin
  try {
    $common = @('build', 'web', '--release', '--no-web-resources-cdn')
    if ($Mode -eq 'emulator') {
      flutter @common --dart-define=USE_EMULATOR=true --dart-define=LOCAL_EMULATOR_RELEASE=true
    } else {
      flutter @common
    }
    if ($LASTEXITCODE -ne 0) { throw 'flutter build web başarısız.' }
  } finally { Pop-Location }

  $out = 'admin/build/web'
  $files = @('gizlilik/index.html', 'hesap-silme/index.html', 'legal-assets/eko-okur-logo.png')
  foreach ($f in $files) {
    $src = Join-Path 'admin/web' $f
    $dst = Join-Path $out $f
    if (-not (Test-Path $dst)) { throw "Derleme çıktısında yok: $dst" }
    if ((Get-FileHash $src -Algorithm SHA256).Hash -ne (Get-FileHash $dst -Algorithm SHA256).Hash) { throw "Çıktı kaynakla aynı değil: $f" }
  }

  # N-2: yerel CanvasKit ve gömülü Roboto doğrulaması.
  $bootstrap = Get-Content (Join-Path $out 'flutter_bootstrap.js') -Raw
  if ($bootstrap -notmatch '"useLocalCanvasKit"\s*:\s*true') { throw 'Yerel CanvasKit etkin değil (--no-web-resources-cdn).' }
  foreach ($f in @('canvaskit/canvaskit.js', 'canvaskit/canvaskit.wasm', 'canvaskit/chromium/canvaskit.js', 'canvaskit/chromium/canvaskit.wasm')) {
    if (-not (Test-Path (Join-Path $out $f))) { throw "Yerel CanvasKit dosyası yok: $f" }
  }
  $manifest = Get-Content (Join-Path $out 'assets/FontManifest.json') -Raw | ConvertFrom-Json
  if (-not ($manifest | Where-Object { $_.family -eq 'Roboto' })) { throw 'Roboto FontManifest içinde değil (fonts.gstatic.com isteği yapılır).' }

  # Mod işaret dosyası (Hosting predeploy denetimi bunu okur).
  $mainHash = (Get-FileHash (Join-Path $out 'main.dart.js') -Algorithm SHA256).Hash.ToLower()
  $marker = [ordered]@{ mode = $Mode; mainDartJsSha256 = $mainHash; builtAt = (Get-Date).ToString('s') }
  $json = $marker | ConvertTo-Json -Compress
  [System.IO.File]::WriteAllText((Join-Path (Resolve-Path $out) 'eko-admin-build.json'), $json, (New-Object System.Text.UTF8Encoding($false)))

  node scripts/check-admin-web-build.js --expect $Mode
  if ($LASTEXITCODE -ne 0) { throw 'Derleme işaret denetimi başarısız.' }
  Write-Host "Yönetici web derlemesi hazır ($Mode, --release, yerel CanvasKit + Roboto); yasal sayfalar doğrulandı: $($files -join ', ')"
} finally { Pop-Location }
