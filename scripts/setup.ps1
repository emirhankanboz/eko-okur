# =============================================================================
# Eko Okur - ilk kurulum (Windows PowerShell)
# Kullanım (proje kökünde):   powershell -ExecutionPolicy Bypass -File scripts\setup.ps1
#
# Yaptıkları:
#  1) Gerekli araçları kontrol eder (flutter, node, npm, java, firebase)
#  2) functions/ bağımlılıklarını kurar ve derler
#  3) app/ için android, ios, web platform klasörlerini oluşturur ve yapılandırır
#     (konum izni, harita uygulaması sorguları, emulator için cleartext, minSdk, iOS 15)
#  4) admin/ için web platformunu oluşturur
#  5) flutter pub get çalıştırır
# Script tekrar çalıştırılabilir; mevcut kaynak dosyalarının üzerine yazmaz.
# =============================================================================
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot

function Need($cmd, $hint) {
  if (-not (Get-Command $cmd -ErrorAction SilentlyContinue)) {
    Write-Host "EKSİK: $cmd  ->  $hint" -ForegroundColor Red
    $script:missing = $true
  } else { Write-Host "OK: $cmd" -ForegroundColor Green }
}

# UTF-8 (BOM'suz) yazma; göreli yol mevcut PowerShell konumuna göre çözülür.
function WriteText($path, $text) {
  $full = Join-Path (Get-Location).Path $path
  [System.IO.File]::WriteAllText($full, $text, (New-Object System.Text.UTF8Encoding($false)))
}
function ReadText($path) {
  $full = Join-Path (Get-Location).Path $path
  return [System.IO.File]::ReadAllText($full)
}

$missing = $false
Need flutter  'https://docs.flutter.dev/get-started/install/windows'
Need node     'Node.js 22 LTS: https://nodejs.org'
Need npm      'Node.js ile gelir'
Need java     'JDK 21 (Firebase Emulator için): https://adoptium.net'
Need firebase 'npm install -g firebase-tools'
if ($missing) { throw 'Eksik araçları kurup scripti yeniden çalıştırın.' }

# ---------------- Yerel Firebase yapılandırması (örneklerden; var olanın üzerine yazmaz) ----------------
node "$root\scripts\init-firebase-config.js"
if ($LASTEXITCODE -ne 0) { throw 'Firebase yapılandırması hazırlanamadı.' }

# ---------------- Cloud Functions ----------------
Write-Host "`n== functions: npm install ==" -ForegroundColor Cyan
Push-Location "$root\functions"
npm install
npm run build
Pop-Location

# ---------------- Mobil uygulama ----------------
Write-Host "`n== app: platform klasörleri ==" -ForegroundColor Cyan
Push-Location "$root\app"
flutter create . --org com.ekookur --project-name eko_okur --platforms android,ios,web | Out-Host

# Android manifest
$manifest = 'android\app\src\main\AndroidManifest.xml'
$x = ReadText $manifest
if ($x -notmatch 'ACCESS_FINE_LOCATION') {
  $perms = @"
<uses-permission android:name="android.permission.INTERNET"/>
    <uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>
    <uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION"/>
    <application
"@
  $x = $x -replace '<application', $perms
}
$x = $x -replace 'android:label="eko_okur"', 'android:label="Eko Okur"'
if ($x -notmatch 'android.intent.action.VIEW') {
  $intents = @"
<queries>
        <intent>
            <action android:name="android.intent.action.VIEW" />
            <data android:scheme="geo" />
        </intent>
        <intent>
            <action android:name="android.intent.action.VIEW" />
            <data android:scheme="https" />
        </intent>
"@
  if ($x -match '<queries>') { $x = $x -replace '<queries>', $intents }
  else { $x = $x -replace '</manifest>', ($intents + "`n    </queries>`n</manifest>") }
}
WriteText $manifest $x

# Debug: emulator'e http ile bağlanabilmek için (yalnızca debug derlemelerinde)
$debugManifest = 'android\app\src\debug\AndroidManifest.xml'
@"
<manifest xmlns:android="http://schemas.android.com/apk/res/android">
    <uses-permission android:name="android.permission.INTERNET"/>
    <application android:usesCleartextTraffic="true" />
</manifest>
"@ | ForEach-Object { WriteText $debugManifest $_ }

# minSdk (Firebase için en az 23)
$kts = 'android\app\build.gradle.kts'
$groovy = 'android\app\build.gradle'
if (Test-Path $kts) {
  $g = ReadText $kts
  $g = $g -replace 'minSdk = flutter\.minSdkVersion', 'minSdk = maxOf(flutter.minSdkVersion, 23)'
  WriteText $kts $g
} elseif (Test-Path $groovy) {
  $g = ReadText $groovy
  $g = $g -replace 'minSdkVersion flutter\.minSdkVersion', 'minSdkVersion Math.max(flutter.minSdkVersion, 23)'
  $g = $g -replace 'minSdk = flutter\.minSdkVersion', 'minSdk = Math.max(flutter.minSdkVersion, 23)'
  WriteText $groovy $g
}

# iOS (yalnızca macOS'ta derlenir; ayarlar şimdiden yapılır)
$plist = 'ios\Runner\Info.plist'
if (Test-Path $plist) {
  $p = ReadText $plist
  if ($p -notmatch 'NSLocationWhenInUseUsageDescription') {
    $keys = @"
	<key>NSLocationWhenInUseUsageDescription</key>
	<string>Yakınındaki kütüphaneleri haritada gösterebilmek için konumunu kullanırız. Konumun sunucularımızda saklanmaz.</string>
	<key>LSApplicationQueriesSchemes</key>
	<array>
		<string>maps</string>
		<string>https</string>
	</array>
	<key>CFBundleDisplayName</key>
	<string>Eko Okur</string>
</dict>
</plist>
"@
    $p = $p -replace '(?s)\s*<key>CFBundleDisplayName</key>\s*<string>[^<]*</string>', ''
    $p = $p -replace '(?s)</dict>\s*</plist>\s*$', $keys
    WriteText $plist $p
  }
}
if (Test-Path 'ios\Podfile') {
  WriteText 'ios\Podfile' ((ReadText 'ios\Podfile') -replace "#\s*platform :ios, '[0-9.]+'", "platform :ios, '15.0'")
}
$pbx = 'ios\Runner.xcodeproj\project.pbxproj'
if (Test-Path $pbx) {
  WriteText $pbx ((ReadText $pbx) -replace 'IPHONEOS_DEPLOYMENT_TARGET = 1[0-4]\.0;', 'IPHONEOS_DEPLOYMENT_TARGET = 15.0;')
}

# Web başlığı
if (Test-Path 'web\index.html') {
  WriteText 'web\index.html' ((ReadText 'web\index.html') -replace '<title>eko_okur</title>', '<title>Eko Okur</title>')
}

flutter pub get
Pop-Location

# ---------------- Yönetici paneli ----------------
Write-Host "`n== admin: web platformu ==" -ForegroundColor Cyan
Push-Location "$root\admin"
flutter create . --org com.ekookur --project-name eko_okur_admin --platforms web | Out-Host
if (Test-Path 'web\index.html') {
  WriteText 'web\index.html' ((ReadText 'web\index.html') -replace '<title>eko_okur_admin</title>', '<title>Eko Okur Yönetim</title>')
}
flutter pub get
Pop-Location

Write-Host "`nKurulum tamamlandı. Sonraki adım: scripts\start-emulators.ps1" -ForegroundColor Green
