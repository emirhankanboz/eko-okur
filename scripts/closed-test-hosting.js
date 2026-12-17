#!/usr/bin/env node
// KAPALI TEST Hosting paketi: TASLAK hukuki sayfalar YAYIMLANMAZ (kullanıcı kararı, 2026-12-04).
//
// `scripts/build-admin-web.ps1 -Mode release` derlemesi admin/web'deki hukuki sayfaları (gizlilik, hesap-silme,
// kullanim-kosullari) admin/build/web'e kopyalar. Kapalı test dağıtımı (scripts\deploy-closed-test.ps1) bu sayfaları
// YALNIZCA derleme çıktısından siler (`--strip`); kaynak `admin/web` ve hukuki metinler DEĞİŞMEZ. Yayın kontrolünün kapalı
// test modu (`legal-release-check.js --closed-test`) derlemede hukuki sayfa kalıntısı varsa dağıtımı ENGELLER (`--check`).
// Normal yayın modu DEĞİŞMEZ: sayfaları silinmiş derleme normal kontrolde "Gerekli hukuki sayfa eksik" ile engellenir;
// genel yayın için panel yeniden derlenir.
//
// Kullanım: node scripts/closed-test-hosting.js --strip|--check [--dir admin/build/web]
'use strict';
const fs = require('fs');
const path = require('path');

const LEGAL_PAGES = ['gizlilik', 'hesap-silme', 'kullanim-kosullari'];
const LEGAL_MARKER = /<meta name="eko-legal-|data-legal-version=|class="draft"|\bTASLAK\b/;

/** Yalnızca `.../admin/build/web` derleme çıktısında çalışır (kaynak klasöre yanlışlıkla uygulanamaz). */
function assertBuildDir(dir) {
  const parts = path.resolve(dir).split(path.sep).slice(-3).map((p) => p.toLowerCase());
  if (parts.join('/') !== 'admin/build/web') throw new Error(`Yalnızca admin/build/web derleme çıktısı kabul edilir: ${dir}`);
}

function listHtml(dir) {
  const out = [];
  for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
    const p = path.join(dir, e.name);
    if (e.isDirectory()) out.push(...listHtml(p));
    else if (/\.html?$/i.test(e.name)) out.push(p);
  }
  return out;
}

/** Derlemede kalan hukuki sayfa klasörleri ve hukuki/taslak işaretli HTML dosyaları (göreli yollar). */
function findLegalArtifacts(dir) {
  if (!fs.existsSync(dir)) return [];
  const found = [];
  for (const p of LEGAL_PAGES) if (fs.existsSync(path.join(dir, p))) found.push(`${p}/`);
  for (const f of listHtml(dir)) {
    const rel = path.relative(dir, f).split(path.sep).join('/');
    if (LEGAL_PAGES.some((p) => rel.startsWith(`${p}/`))) continue;
    if (LEGAL_MARKER.test(fs.readFileSync(f, 'utf8'))) found.push(rel);
  }
  return found;
}

/** Hukuki sayfa klasörlerini derleme çıktısından siler; başka hukuki işaretli HTML kalırsa hata verir. */
function stripLegalPages(dir) {
  assertBuildDir(dir);
  if (!fs.existsSync(dir)) throw new Error(`${dir} yok. Önce scripts/build-admin-web.ps1 -Mode release.`);
  const removed = [];
  for (const p of LEGAL_PAGES) {
    const d = path.join(dir, p);
    if (fs.existsSync(d)) {
      fs.rmSync(d, { recursive: true, force: true });
      removed.push(`${p}/`);
    }
  }
  const left = findLegalArtifacts(dir);
  if (left.length) throw new Error(`Derlemede hukuki/taslak içerik kaldı: ${left.join(', ')}`);
  return removed;
}

module.exports = { LEGAL_PAGES, findLegalArtifacts, stripLegalPages, assertBuildDir };

if (require.main === module) {
  const args = process.argv.slice(2);
  const i = args.indexOf('--dir');
  const dir = path.resolve(path.resolve(__dirname, '..'), i >= 0 ? args[i + 1] : 'admin/build/web');
  try {
    if (args.includes('--strip')) {
      const r = stripLegalPages(dir);
      console.log(`Kapalı test Hosting paketi: hukuki sayfalar çıkarıldı (${r.length ? r.join(', ') : 'zaten yoktu'}).`);
    } else if (args.includes('--check')) {
      const left = findLegalArtifacts(dir);
      if (left.length) throw new Error(`Derlemede hukuki/taslak içerik var: ${left.join(', ')}`);
      console.log('Kapalı test Hosting paketi: hukuki sayfa yok.');
    } else throw new Error('Kullanım: --strip | --check [--dir admin/build/web]');
  } catch (e) {
    console.error(String(e.message || e));
    process.exit(1);
  }
}
