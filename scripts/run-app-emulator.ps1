# Mobil uygulamayı emulator'e bağlı çalıştırır.
#   Android emulator (AVD):        powershell -File scripts\run-app-emulator.ps1
#   Fiziksel Android cihaz (USB):  powershell -File scripts\run-app-emulator.ps1 -HostIp 192.168.1.20
#     (HostIp = bilgisayarın yerel ağ IP'si; `ipconfig` ile bulunur. Telefon ve bilgisayar aynı Wi-Fi'da olmalı,
#      Windows Güvenlik Duvarı 8080, 9099, 5001 portlarına izin vermeli.)
#   Chrome (web, geliştirme):      powershell -File scripts\run-app-emulator.ps1 -Device chrome
#   Brave (web, geliştirme):       powershell -File scripts\run-app-emulator.ps1 -Device brave
#     (Flutter'ın web tarayıcı cihazı her zaman "chrome" olarak adlandırılır; Brave Chromium
#      tabanlı olduğundan, CHROME_EXECUTABLE bu betiğin SÜRECİNE özgü olarak Brave'in yoluna
#      ayarlanıp `flutter run -d chrome` bu şekilde Brave'i açar. Ortam değişkeni betik bitince
#      eski haline döner, kalıcı bir sistem/kullanıcı ayarı DEĞİŞTİRİLMEZ.)
param([string]$HostIp = '', [string]$Device = '')
$root = Split-Path -Parent $PSScriptRoot
Push-Location "$root\app"
$defines = @('--dart-define=USE_EMULATOR=true')
if ($HostIp -ne '') { $defines += "--dart-define=EMULATOR_HOST=$HostIp" }

$originalChromeExecutable = $env:CHROME_EXECUTABLE
$runDevice = $Device
try {
  if ($Device -ieq 'brave') {
    $braveCandidates = @(
      (Join-Path $env:LOCALAPPDATA 'BraveSoftware\Brave-Browser\Application\brave.exe'),
      (Join-Path ${env:ProgramFiles} 'BraveSoftware\Brave-Browser\Application\brave.exe'),
      (Join-Path ${env:ProgramFiles(x86)} 'BraveSoftware\Brave-Browser\Application\brave.exe')
    )
    $bravePath = $braveCandidates | Where-Object { Test-Path $_ } | Select-Object -First 1
    if (-not $bravePath) {
      Write-Error "Brave bulunamadı. Denenen yollar:`n$($braveCandidates -join "`n")`nBrave'i https://brave.com/download/ adresinden kur ya da -Device chrome ile devam et."
      exit 1
    }
    Write-Host "Brave bulundu: $bravePath" -ForegroundColor Green
    $env:CHROME_EXECUTABLE = $bravePath
    # Flutter web cihazı Brave için de "chrome" kimliğiyle çalışır (CHROME_EXECUTABLE onu yönlendirir).
    $runDevice = 'chrome'
  }

  if ($runDevice -ne '') { flutter run -d $runDevice @defines } else { flutter run @defines }
}
finally {
  $env:CHROME_EXECUTABLE = $originalChromeExecutable
  Pop-Location
}
