# KAPALI TEST dağıtımı (Aşama 3, 2026-12-04; kullanıcı onayıyla). YALNIZCA your-firebase-project-id.
# Her çalıştırma ayrı kullanıcı onayı ister. Hukuki yayın onayı YERİNE GEÇMEZ; normal T-9 kontrolü engellemeye devam eder.
#
#   powershell -ExecutionPolicy Bypass -File scripts\deploy-closed-test.ps1 -Only rules -DryRun
#   powershell -ExecutionPolicy Bypass -File scripts\deploy-closed-test.ps1 -Only rules
#   powershell -ExecutionPolicy Bypass -File scripts\deploy-closed-test.ps1 -Only functions
#   powershell -ExecutionPolicy Bypass -File scripts\deploy-closed-test.ps1 -Only hosting      (yalnızca yönetici paneli)
#
# Sıra: (1) closed-test:live --enable  (2) rules  (3) functions  (4) hosting.
# - rules: kapı belgesi (system/closedTest) canlıda YOKSA dağıtmaz (kurallar belge yokken talepsiz hesaplara açılırdı).
# - functions/hosting: firebase.json predeploy'u kapalı test modunda çalışır (EKO_DEPLOY_MODE=closed-test).
# - TASLAK hukuki sayfalar YAYIMLANMAZ: panel derlemesi (admin/build/web) varsa önce release olduğu doğrulanır, sonra
#   hukuki sayfalar YALNIZCA derleme çıktısından silinir (scripts/closed-test-hosting.js --strip; kaynak admin/web değişmez).
#   Yerel emulator panelini yeniden kullanmak için: scripts\build-admin-web.ps1 -Mode emulator.
param(
  [Parameter(Mandatory = $true)][ValidateSet('rules', 'functions', 'hosting')][string]$Only,
  [switch]$DryRun
)
$ErrorActionPreference = 'Stop'
$Project = 'your-firebase-project-id'
$Root = Split-Path -Parent $PSScriptRoot
Set-Location $Root

foreach ($v in 'FIRESTORE_EMULATOR_HOST', 'FIREBASE_AUTH_EMULATOR_HOST', 'FIREBASE_STORAGE_EMULATOR_HOST', 'FUNCTIONS_EMULATOR') {
  if ((Get-Item "env:$v" -ErrorAction SilentlyContinue).Value) { throw "Emulator ortam değişkeni tanımlı ($v). Yeni bir PowerShell penceresi açın." }
}

$env:EKO_DEPLOY_MODE = 'closed-test'
try {
  if ($Only -eq 'hosting' -and -not (Test-Path 'admin/build/web')) { throw 'Yönetici paneli derlemesi yok: scripts\build-admin-web.ps1 -Mode release' }
  if (Test-Path 'admin/build/web') {
    node scripts/check-admin-web-build.js --expect release
    if ($LASTEXITCODE -ne 0) { throw 'Yönetici paneli release derlemesi değil: scripts\build-admin-web.ps1 -Mode release' }
    node scripts/closed-test-hosting.js --strip
    if ($LASTEXITCODE -ne 0) { throw 'Taslak hukuki sayfalar derlemeden çıkarılamadı; dağıtım yapılmadı.' }
  }
  node scripts/legal-release-check.js --closed-test --project $Project
  if ($LASTEXITCODE -ne 0) { throw 'Kapalı test kontrolü başarısız; dağıtım yapılmadı.' }

  switch ($Only) {
    'rules' {
      npm --prefix functions run closed-test:live -- --project $Project --require-enabled
      if ($LASTEXITCODE -ne 0) { throw 'Kapı belgesi (system/closedTest) canlıda yok. Önce: npm --prefix functions run closed-test:live -- --project your-firebase-project-id --enable' }
      $targets = 'firestore:rules,firestore:indexes,storage'
    }
    'functions' { $targets = 'functions' }
    'hosting' {
      node scripts/closed-test-hosting.js --check
      if ($LASTEXITCODE -ne 0) { throw 'Panel derlemesinde hukuki sayfa var; dağıtım yapılmadı.' }
      $targets = 'hosting'
    }
  }

  Write-Host "Dağıtım: firebase deploy --project $Project --only $targets"
  if ($DryRun) { Write-Host 'DryRun: dağıtım YAPILMADI.'; exit 0 }
  firebase deploy --project $Project --only $targets
  if ($LASTEXITCODE -ne 0) { throw 'firebase deploy başarısız.' }
} finally {
  Remove-Item env:EKO_DEPLOY_MODE -ErrorAction SilentlyContinue
}
