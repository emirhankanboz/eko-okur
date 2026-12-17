# Emulator çalışırken (ayrı bir terminalde) başlangıç verilerini yükler ve isteğe bağlı yönetici atar.
# Kullanım:
#   powershell -File scripts\seed-emulator.ps1
#   powershell -File scripts\seed-emulator.ps1 -AdminEmail yonetici@ornek.com
param([string]$AdminEmail = '')
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Push-Location "$root\functions"
npm run seed:emulator
if ($AdminEmail -ne '') {
  npm run admin:emulator -- --email $AdminEmail
}
Pop-Location
