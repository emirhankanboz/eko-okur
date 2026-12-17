#!/usr/bin/env node
// Yerel Firebase yapılandırmasını hazırlar. Ağ bağlantısı KURMAZ, hiçbir Firebase ayarını değiştirmez.
//
//   node scripts/init-firebase-config.js                  eksik yerel dosyaları *.example dosyalarından oluşturur
//   node scripts/init-firebase-config.js --project <id>   ayrıca depodaki yer tutucu proje kimliğini <id> ile değiştirir
//
// Var olan yerel yapılandırmanın ÜZERİNE YAZMAZ. Gerçek dosyaları `flutterfire configure` üretir; hepsi .gitignore'dadır.
// Kimlik TEK SEFERDE her yerde değiştirilir: functions/src/config.ts (CLOSED_TEST.projectId) eski değerde kalırsa kapalı
// test kapısı kendi projenizde devreye GİRMEZ.
'use strict';
const fs = require('fs');
const path = require('path');

const ROOT = path.resolve(__dirname, '..');
const PLACEHOLDER = ['your', 'firebase', 'project', 'id'].join('-');
const COPIES = [
  ['app/lib/firebase_options.example.dart', 'app/lib/firebase_options.dart'],
  ['admin/lib/firebase_options.example.dart', 'admin/lib/firebase_options.dart'],
  ['app/android/app/google-services.example.json', 'app/android/app/google-services.json'],
];
// Android, google-services.json'daki Firebase uygulamasını Dart'tan ÖNCE başlatır. Anahtar ve depolama kovası emulator
// seçenekleriyle (app/lib/core/firebase_init.dart) aynı değilse açılış [core/duplicate-app] ile durur. Bu yüzden örnek dosya
// demo-eko-okur değerlerini taşır; sahte anahtar da tek tanımından (env.dart) okunur.
const KEY_PLACEHOLDER = 'EMULATOR_DEMO_API_KEY';
function emulatorDemoApiKey() {
  const env = fs.readFileSync(path.join(ROOT, 'app/lib/core/env.dart'), 'utf8');
  const m = /emulatorDemoApiKey\s*=((?:\s*'[^']*')+)\s*;/.exec(env);
  if (!m) throw new Error('app/lib/core/env.dart içinde emulatorDemoApiKey bulunamadı.');
  return [...m[1].matchAll(/'([^']*)'/g)].map((x) => x[1]).join('');
}
const SKIP_DIRS = new Set(['.git', 'node_modules', 'build', '.dart_tool', '.gradle', 'emulator-data', 'ephemeral', 'Pods']);
const EXT = /\.(ts|js|dart|ps1|py|json|html)$|^\.(firebaserc|gitignore)$/;

const args = process.argv.slice(2);
const i = args.indexOf('--project');
const project = i >= 0 ? args[i + 1] : null;
if (i >= 0 && (!project || !/^[a-z][a-z0-9-]{4,28}[a-z0-9]$/.test(project) || project.startsWith('demo-'))) {
  console.error('Geçersiz proje kimliği (demo- önekli kimlikler emulator içindir).');
  process.exit(1);
}

for (const [from, to] of COPIES) {
  const target = path.join(ROOT, to);
  if (fs.existsSync(target)) console.log(`var, dokunulmadı: ${to}`);
  else {
    const text = fs.readFileSync(path.join(ROOT, from), 'utf8');
    fs.writeFileSync(target, text.includes(KEY_PLACEHOLDER) ? text.split(KEY_PLACEHOLDER).join(emulatorDemoApiKey()) : text);
    console.log(`oluşturuldu: ${to}`);
  }
}

function walk(dir) {
  for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
    const p = path.join(dir, e.name);
    const rel = path.relative(ROOT, p).split(path.sep).join('/');
    if (e.isDirectory()) {
      if (!SKIP_DIRS.has(e.name) && rel !== 'functions/lib') walk(p);
    } else if (e.isFile() && EXT.test(e.name)) {
      const text = fs.readFileSync(p, 'utf8');
      if (text.includes(PLACEHOLDER)) {
        fs.writeFileSync(p, text.split(PLACEHOLDER).join(project));
        console.log(`proje kimliği yazıldı: ${rel}`);
      }
    }
  }
}
if (project) walk(ROOT);
