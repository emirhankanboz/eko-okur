# Yönetici panelini Chrome'da emulator'e bağlı çalıştırır.
$root = Split-Path -Parent $PSScriptRoot
Push-Location "$root\admin"
flutter run -d chrome --dart-define=USE_EMULATOR=true
Pop-Location
