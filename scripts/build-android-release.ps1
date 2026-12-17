# Android release (Play App Signing YÜKLEME anahtarı ile imzalı AAB) derlemesi — 2026-12-05.
# YALNIZCA yerel derleme yapar: Play Console'a YÜKLEMEZ, Firebase'e dokunmaz.
#
#   powershell -ExecutionPolicy Bypass -File scripts\build-android-release.ps1 -CheckOnly   # anahtar + parola denetimi
#   powershell -ExecutionPolicy Bypass -File scripts\build-android-release.ps1              # imzalı app-release.aab
#
# Parola güvenliği:
# - Parola gizli girişle (Read-Host -AsSecureString) alınır; ekrana, komut geçmişine, dosyaya veya loga YAZILMAZ.
# - Yalnızca bu PowerShell işleminin ve alt işlemlerinin (flutter → Gradle) ortamında, derleme süresince bulunur;
#   'finally' bloğunda ortam değişkenleri silinir.
# - Gradle daemon'u istemcinin ortamını derleme boyunca kendine kopyalar ve derlemeden sonra da açık kalır → derleme
#   bitince 'gradlew --stop' ile durdurulur; bu derleme sırasında başlayan Kotlin derleme daemon'ları da durdurulur.
# - keytool'a parola komut satırıyla verilmez (-storepass:env).
# - android/key.properties yalnızca storeFile (proje DIŞINDA mutlak yol) ve keyAlias tutar; parola alanı yasaktır.
#
# -AppCheck (isteğe bağlı, varsayılan KAPALI): istemci App Check'i (Play Integrity) açık derler
# (--dart-define=APP_CHECK=true). YALNIZCA Firebase Console'da App Check API'si açılıp Android uygulaması Play Integrity
# ile (Play App Signing SHA-256) kaydedildikten SONRA kullanın (docs/APP_CHECK_PLAN.md). Zorunluluğu AÇMAZ.
param([switch]$CheckOnly, [switch]$AppCheck)
$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $PSScriptRoot
$StoreEnv = 'EKO_UPLOAD_STORE_PASSWORD'
$KeyEnv = 'EKO_UPLOAD_KEY_PASSWORD'

function Stop-WithError([string]$Message) { Write-Host "DURDURULDU: $Message" -ForegroundColor Red; exit 1 }

foreach ($v in 'FIRESTORE_EMULATOR_HOST', 'FIREBASE_AUTH_EMULATOR_HOST', 'FIREBASE_STORAGE_EMULATOR_HOST', 'FUNCTIONS_EMULATOR', 'USE_EMULATOR') {
  if ((Get-Item "env:$v" -ErrorAction SilentlyContinue).Value) { Stop-WithError "Emulator ortam değişkeni tanımlı ($v). Yeni bir PowerShell penceresi açın." }
}

# --- key.properties (gizli olmayan bilgiler) ---
$propsPath = Join-Path $Root 'app\android\key.properties'
if (-not (Test-Path $propsPath)) { Stop-WithError 'app\android\key.properties yok (şablon: app\android\key.properties.example).' }
$props = @{}
foreach ($line in Get-Content -LiteralPath $propsPath -Encoding UTF8) {
  $t = $line.Trim()
  if ($t -eq '' -or $t.StartsWith('#') -or $t.StartsWith('!')) { continue }
  $i = $t.IndexOfAny([char[]]'=:')
  if ($i -lt 1) { continue }
  $props[$t.Substring(0, $i).Trim()] = $t.Substring($i + 1).Trim()
}
$passKeys = @($props.Keys | Where-Object { $_.ToLower().Contains('pass') })
if ($passKeys.Count -gt 0) { Stop-WithError "key.properties içinde parola alanı var ($($passKeys -join ', ')). Parolalar dosyaya yazılmaz; alanı silin." }
$storeFile = $props['storeFile']; $alias = $props['keyAlias']
if (-not $storeFile -or -not $alias) { Stop-WithError "key.properties: 'storeFile' ve 'keyAlias' gerekli." }
if (-not [System.IO.Path]::IsPathRooted($storeFile)) { Stop-WithError "'storeFile' mutlak yol olmalı (anahtar proje DIŞINDA durur)." }
$storeFull = [System.IO.Path]::GetFullPath($storeFile)
$rootFull = [System.IO.Path]::GetFullPath($Root).TrimEnd('\') + '\'
if ($storeFull.StartsWith($rootFull, [System.StringComparison]::OrdinalIgnoreCase)) { Stop-WithError "İmza anahtarı proje klasörünün İÇİNDE olamaz: $storeFull" }
if (-not (Test-Path -LiteralPath $storeFull -PathType Leaf)) { Stop-WithError "İmza anahtarı dosyası bulunamadı: $storeFull" }

# --- keytool ---
$keytool = $null
foreach ($c in @("$env:JAVA_HOME\bin\keytool.exe", 'C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe')) {
  if ($c -and (Test-Path -LiteralPath $c)) { $keytool = $c; break }
}
if (-not $keytool) { $cmd = Get-Command keytool -ErrorAction SilentlyContinue; if ($cmd) { $keytool = $cmd.Source } }
if (-not $keytool) { Stop-WithError 'keytool bulunamadı (JAVA_HOME veya Android Studio JBR).' }

function Get-Sha256Fingerprint([string[]]$KeytoolArgs) {
  $out = & $keytool @KeytoolArgs 2>&1 | Out-String
  if ($LASTEXITCODE -ne 0) { return $null }
  $m = [regex]::Match($out, 'SHA-?256[^:]*:\s*([0-9A-F]{2}(:[0-9A-F]{2}){31})')
  if ($m.Success) { return $m.Groups[1].Value } else { return $null }
}

$startedAt = Get-Date
$exitCode = 0
try {
  if (-not (Get-Item "env:$StoreEnv" -ErrorAction SilentlyContinue).Value) {
    $secure = Read-Host -AsSecureString "Yükleme anahtarı parolası ($alias)"
    $bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
    try { Set-Item "env:$StoreEnv" ([Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr)) }
    finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr); $secure.Dispose() }
  }
  if (-not (Get-Item "env:$StoreEnv" -ErrorAction SilentlyContinue).Value) { Stop-WithError 'Parola boş.' }

  $keyFp = Get-Sha256Fingerprint @('-list', '-keystore', $storeFull, '-alias', $alias, "-storepass:env", $StoreEnv)
  if (-not $keyFp) { Stop-WithError 'Anahtar açılamadı (parola, takma ad veya dosya hatalı). Parola gösterilmez.' }
  Write-Host "Yükleme anahtarı sertifikası SHA-256: $keyFp"
  if ($CheckOnly) { Write-Host 'CheckOnly: derleme YAPILMADI.'; return }

  Push-Location (Join-Path $Root 'app')
  try {
    # Bayraksız release derlemesi canlı Firebase'e bağlanır (app/lib/core/env.dart); USE_EMULATOR release'te yasaktır.
    if ($AppCheck) {
      Write-Host 'App Check: AÇIK (Play Integrity sağlayıcısı; zorunluluk Console/Functions tarafında ayrıca açılır).'
      flutter build appbundle --release --dart-define=APP_CHECK=true
    } else {
      flutter build appbundle --release
    }
    if ($LASTEXITCODE -ne 0) { Stop-WithError 'flutter build appbundle başarısız.' }
  } finally { Pop-Location }

  $aab = Join-Path $Root 'app\build\app\outputs\bundle\release\app-release.aab'
  if (-not (Test-Path -LiteralPath $aab)) { Stop-WithError "AAB bulunamadı: $aab" }
  $aabFp = Get-Sha256Fingerprint @('-printcert', '-jarfile', $aab)
  if ($aabFp -ne $keyFp) { Stop-WithError "AAB imzası yükleme anahtarıyla eşleşmiyor (AAB: $aabFp)." }
  $hash = (Get-FileHash -LiteralPath $aab -Algorithm SHA256).Hash.ToLower()
  Write-Host "İmzalı AAB: $aab ($([math]::Round((Get-Item -LiteralPath $aab).Length / 1MB, 1)) MB)"
  Write-Host "AAB SHA-256: $hash"
  Write-Host "İmza sertifikası SHA-256 (yükleme anahtarı ile aynı): $aabFp"
  Write-Host 'Play Console''a YÜKLENMEDİ.'
} catch {
  $exitCode = 1
  Write-Host "HATA: $($_.Exception.Message)" -ForegroundColor Red
} finally {
  Remove-Item "env:$StoreEnv", "env:$KeyEnv" -ErrorAction SilentlyContinue
  if (-not $CheckOnly) {
    $gradlew = Join-Path $Root 'app\android\gradlew.bat'
    if (Test-Path -LiteralPath $gradlew) {
      Push-Location (Join-Path $Root 'app\android')
      try { & $gradlew --stop *> $null } catch {} finally { Pop-Location }
    }
    Get-CimInstance Win32_Process -Filter "Name = 'java.exe'" -ErrorAction SilentlyContinue |
      Where-Object { $_.CommandLine -match 'KotlinCompileDaemon' -and $_.CreationDate -ge $startedAt } |
      ForEach-Object { try { Stop-Process -Id $_.ProcessId -Force -ErrorAction Stop } catch {} }
    Write-Host 'Gradle daemon ve bu derlemede başlayan Kotlin daemon''ları durduruldu; parola ortam değişkenleri silindi.'
  }
}
exit $exitCode
