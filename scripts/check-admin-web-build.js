#!/usr/bin/env node
// Yönetici paneli derleme işaret denetimi (N-1, 2026-11-28).
//
// firebase.json → hosting.predeploy bu betiği `--expect release` ile çalıştırır: Hosting'e YALNIZCA
// `scripts\build-admin-web.ps1 -Mode release` ile üretilmiş ve sonradan değişmemiş derleme yüklenebilir.
// Emulator test derlemesi (USE_EMULATOR + LOCAL_EMULATOR_RELEASE) yanlışlıkla canlıya gönderilemez.
// build-admin-web.ps1 de derleme sonunda kendi modunu bu betikle doğrular.
//
// Kullanım: node scripts/check-admin-web-build.js --expect release|emulator [--dir admin/build/web]
'use strict';
const fs = require('fs');
const path = require('path');
const crypto = require('crypto');

function checkAdminWebBuild(dir, expect) {
  if (expect !== 'release' && expect !== 'emulator') {
    return { ok: false, message: `Geçersiz --expect değeri: "${expect}" (release | emulator).` };
  }
  const markerPath = path.join(dir, 'eko-admin-build.json');
  if (!fs.existsSync(markerPath)) {
    return { ok: false, message: `${markerPath} yok. Paneli scripts\\build-admin-web.ps1 -Mode ${expect} ile derleyin.` };
  }
  let marker;
  try {
    marker = JSON.parse(fs.readFileSync(markerPath, 'utf8').replace(/^﻿/, ''));
  } catch (e) {
    return { ok: false, message: `${markerPath} okunamadı (geçersiz JSON).` };
  }
  if (marker.mode !== expect) {
    return {
      ok: false,
      message: `Derleme modu "${marker.mode}", beklenen "${expect}". ` +
        (expect === 'release' ? 'Emulator test derlemesi canlıya yüklenemez: önce -Mode release ile derleyin.' : ''),
    };
  }
  const mainJs = path.join(dir, 'main.dart.js');
  if (!fs.existsSync(mainJs)) return { ok: false, message: `${mainJs} yok.` };
  const hash = crypto.createHash('sha256').update(fs.readFileSync(mainJs)).digest('hex');
  if (hash !== String(marker.mainDartJsSha256 || '').toLowerCase()) {
    return { ok: false, message: 'main.dart.js işaret dosyasındaki özetle eşleşmiyor (derleme sonradan değişmiş). Yeniden derleyin.' };
  }
  return { ok: true, message: `Yönetici paneli derlemesi doğrulandı: mode=${marker.mode}, main.dart.js SHA-256 eşleşiyor.` };
}

module.exports = { checkAdminWebBuild };

if (require.main === module) {
  const args = process.argv.slice(2);
  const opt = (name, def) => {
    const i = args.indexOf(name);
    return i >= 0 && args[i + 1] ? args[i + 1] : def;
  };
  const root = path.resolve(__dirname, '..');
  const dir = path.resolve(root, opt('--dir', 'admin/build/web'));
  const r = checkAdminWebBuild(dir, opt('--expect', 'release'));
  (r.ok ? console.log : console.error)(r.message);
  process.exit(r.ok ? 0 : 1);
}
