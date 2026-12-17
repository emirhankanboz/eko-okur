# Firebase Emulator Suite'i başlatır (Auth, Firestore, Functions, Storage + arayüz http://localhost:4000)
# Veriler kapanışta emulator-data\ klasörüne kaydedilir ve sonraki açılışta geri yüklenir.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Push-Location $root
npm --prefix functions run build
firebase emulators:start --project demo-eko-okur --import=.\emulator-data --export-on-exit=.\emulator-data
Pop-Location
