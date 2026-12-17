# Functions izole testlerini Windows'tan güvenle başlatır (2026-11-28). `npm run test:emulator` bu betiği çağırır.
#
#   powershell -NoProfile -ExecutionPolicy Bypass -File scripts\test-functions-isolated.ps1
#
# Asıl iş `scripts/test-functions-isolated.sh`'tadır (ayrı proje + ayrı portlar + AYRI TEMP; canlı Storage geçici klasörü
# öncesi/sonrası denetlenir — PROJECT_HANDOFF.md §0.3.13). Bu başlatıcı yalnızca doğru kabuğu bulur:
#  - Windows'ta düz `bash` çoğu zaman WSL'yi (`C:\Windows\System32\bash.exe` / WindowsApps) çalıştırır; WSL farklı bir
#    TEMP/yol düzeni ve Linux araçları kullanır → güvenli değil. Bu yüzden Git for Windows'un `bin\bash.exe`'si aranır;
#    bulunamazsa veya WSL yolu çıkarsa HİÇBİR ŞEY çalıştırmadan durur.
#  - Emulator başlatmaz/durdurmaz, `functions/lib`'e, `emulator-data`'ya ve canlı emulator'a dokunmaz.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$script = Join-Path $root 'scripts\test-functions-isolated.sh'

function Find-GitBash {
  $candidates = @()
  $git = Get-Command git -ErrorAction SilentlyContinue
  if ($git) {
    # ...\Git\cmd\git.exe veya ...\Git\bin\git.exe → ...\Git\bin\bash.exe
    $gitRoot = Split-Path (Split-Path $git.Source)
    $candidates += (Join-Path $gitRoot 'bin\bash.exe')
  }
  foreach ($base in @($env:ProgramFiles, ${env:ProgramFiles(x86)}, (Join-Path $env:LOCALAPPDATA 'Programs'))) {
    if ($base) { $candidates += (Join-Path $base 'Git\bin\bash.exe') }
  }
  foreach ($c in $candidates) {
    if ($c -and (Test-Path $c)) {
      $full = (Resolve-Path $c).Path
      if ($full -match '\\Windows\\System32\\' -or $full -match '\\WindowsApps\\') { continue }
      return $full
    }
  }
  return $null
}

$bash = Find-GitBash
if (-not $bash) {
  Write-Error 'Git Bash (Git for Windows: ...\Git\bin\bash.exe) bulunamadı. WSL bash KULLANILMAZ. Git for Windows kurun.'
  exit 1
}
Write-Host "Git Bash: $bash"
& $bash $script
exit $LASTEXITCODE
