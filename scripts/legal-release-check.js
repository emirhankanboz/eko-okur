#!/usr/bin/env node
// T-9 (2026-11-30): ÜRETİM DAĞITIMI ÖNCESİ HUKUKİ HAZIRLIK KONTROLÜ.
//
// firebase.json → functions.predeploy ve hosting.predeploy bu betiği çalıştırır (yalnızca `firebase deploy`; emulator,
// yerel geliştirme ve izole testler predeploy çalıştırmaz → ETKİLENMEZ). Aşağıdakilerden biri varsa dağıtım ENGELLENİR:
//   - hedef proje belirsiz, `demo-` önekli (emulator) veya beklenen gerçek proje değil;
//   - veri sorumlusu adı/adresi, destek e-postası veya Hosting adresi eksik / yer tutucu (app/lib/core/legal_config.dart);
//   - hukuki sayfalar "yayımlandı" olarak işaretlenmemiş;
//   - yürürlükteki metinlerde doldurulmamış yer tutucu (köşeli parantez) var;
//   - yürürlükteki sürümlerin yürürlük tarihi yok; istemci ↔ sunucu sürümleri uyumsuz; kullanım koşulları yürürlükte değil;
//   - gerekli web sayfaları eksik, TASLAK, yer tutucu içeriyor veya sürüm işareti yürürlükteki sürümle uyumsuz;
//   - yetkili kişinin AÇIKÇA doldurduğu yayın onayı (`docs/legal/release-approval.json`) yok, eksik veya güncel sürüm ve
//     yapılandırmayla eşleşmiyor (betik bu dosyayı ASLA oluşturmaz; hukuki onay otomatik varsayılmaz);
//   - yönetici paneli derlemesi emulator modunda.
//
// Kullanım: node scripts/legal-release-check.js [--project <id>]   (yoksa GCLOUD_PROJECT; Firebase CLI hook'ta verir)
//
// KAPALI TEST MODU (Aşama 3, 2026-12-04; kullanıcı onayıyla): `--closed-test` veya EKO_DEPLOY_MODE=closed-test
// (scripts/deploy-closed-test.ps1 tanımlar). Normal kontrol DEĞİŞMEZ ve hâlâ engeller; bu mod yalnızca gerçek projeye
// (your-firebase-project-id) KONTROLLÜ TEST dağıtımına izin verir ve şunları ZORUNLU tutar: kod içinde kapalı test kapısı etkin
// (functions/src/config.ts CLOSED_TEST + callable sarmalayıcısı), Firestore kurallarında closedTestOk kapısı, Storage
// istemci erişimi tamamen kapalı, panel derlemesi release, yetkili kişinin ayrıca doldurduğu kapalı test onayı
// (`docs/legal/closed-test-approval.json`; hukuki yayın onayı YERİNE GEÇMEZ). EKO_DEPLOY_MODE başka bir değer
// taşıyorsa dağıtım engellenir. Panel derlemesinde TASLAK hukuki sayfa bulunmamalı (scripts/closed-test-hosting.js).
'use strict';
const fs = require('fs');
const path = require('path');
const { findLegalArtifacts } = require('./closed-test-hosting');

const LIVE_PROJECT_ID = 'your-firebase-project-id';
const PAGES = ['gizlilik', 'hesap-silme', 'kullanim-kosullari'];
const PLACEHOLDER = /\[[^\]\n]{2,}\]/;
const PLACEHOLDER_HINT = /ornek|example|localhost|127\.0\.0\.1|demo-/i;

function read(root, rel) {
  const p = path.join(root, rel);
  return fs.existsSync(p) ? fs.readFileSync(p, 'utf8').replace(/\r\n/g, '\n') : null;
}

/** `name: 'değer'` / `name: null` / `name: true|false` — LegalConfig.current bloğundan. */
function dartField(block, name, src = '') {
  // `name: kSabit` → dosyadaki üst düzey `const kSabit = '...';` değeri (ör. merkezi `kSupportEmail`).
  const id = block.match(new RegExp(`\\b${name}:\\s*([A-Za-z_]\\w*),`));
  if (id && !['null', 'true', 'false'].includes(id[1])) {
    const c = src.match(new RegExp(`const ${id[1]} = '((?:[^'\\\\]|\\\\.)*)';`));
    return c ? c[1] : undefined;
  }
  const m = block.match(new RegExp(`\\b${name}:\\s*(null|true|false|'((?:[^'\\\\]|\\\\.)*)')`));
  if (!m) return undefined;
  if (m[1] === 'null') return null;
  if (m[1] === 'true') return true;
  if (m[1] === 'false') return false;
  return m[2];
}

function readConfig(root, problems) {
  const src = read(root, 'app/lib/core/legal_config.dart');
  if (src === null) {
    problems.push('app/lib/core/legal_config.dart bulunamadı.');
    return {};
  }
  const i = src.indexOf('static const current = LegalConfig(');
  const block = i >= 0 ? src.slice(i, src.indexOf(');', i)) : '';
  if (!block) problems.push('LegalConfig.current bulunamadı.');
  return {
    dataControllerName: dartField(block, 'dataControllerName', src),
    dataControllerAddress: dartField(block, 'dataControllerAddress', src),
    supportEmail: dartField(block, 'supportEmail', src),
    hostingBaseUrl: dartField(block, 'hostingBaseUrl', src),
    legalPagesPublished: dartField(block, 'legalPagesPublished', src),
  };
}

function readVersions(root, problems) {
  const cfg = read(root, 'functions/src/config.ts') || '';
  const lv = read(root, 'functions/src/lib/legalVersions.ts') || '';
  const cv = read(root, 'app/lib/features/auth/legal_versions.dart') || '';
  const lt = read(root, 'app/lib/features/auth/legal_texts.dart') || '';
  const pick = (s, re) => (s.match(re) || [])[1];
  const server = {
    kvkkNotice: pick(cfg, /KVKK_NOTICE_VERSION = '([^']+)'/),
    explicitConsent: pick(cfg, /EXPLICIT_CONSENT_VERSION = '([^']+)'/),
    terms: /\n  terms: null,/.test(lv) ? null : pick(lv, /\n  terms: \{ version: '([^']+)'/),
    kvkkEffective: pick(lv, /kvkkNotice: \{ version: KVKK_NOTICE_VERSION, effectiveDate: '([^']+)' \}/) || null,
    consentEffective: pick(lv, /explicitConsent: \{ version: EXPLICIT_CONSENT_VERSION, effectiveDate: '([^']+)' \}/) || null,
    termsEffective: pick(lv, /\n  terms: \{ version: '[^']+', effectiveDate: '([^']+)' \}/) || null,
  };
  const client = {
    kvkkNotice: pick(lt, /const kvkkNoticeVersion = '([^']+)'/),
    explicitConsent: pick(cv, /const activeExplicitConsentVersion = '([^']+)'/),
    terms: /const String\? activeTermsVersion = null;/.test(cv) ? null : pick(cv, /const String\? activeTermsVersion = '([^']+)'/),
  };
  for (const k of ['kvkkNotice', 'explicitConsent', 'terms']) {
    if (server[k] !== client[k]) problems.push(`Sürüm uyumsuz (${k}): sunucu "${server[k]}", uygulama "${client[k]}".`);
  }
  if (!server.kvkkNotice || !server.explicitConsent) problems.push('Aydınlatma / açık rıza sürümü okunamadı.');
  if (!server.terms) problems.push('Kullanım koşulları yürürlükte değil (T-1: koşul kabulü olmadan kullanıcı içeriği yayımlanamaz).');
  for (const [k, v] of [['kvkkNotice', server.kvkkEffective], ['explicitConsent', server.consentEffective], ['terms', server.termsEffective]]) {
    if (!v || !/^\d{4}-\d{2}-\d{2}$/.test(v)) problems.push(`Yürürlük tarihi yok (${k}).`);
  }
  return server;
}

function bad(v) {
  return typeof v !== 'string' || v.trim() === '' || PLACEHOLDER.test(v) || PLACEHOLDER_HINT.test(v);
}

function checkLegalRelease(root, opts = {}) {
  const problems = [];
  const now = opts.now ? new Date(opts.now) : new Date();

  // 1) Hedef proje (emulator yapılandırması üretime karışamaz).
  const project = opts.projectId;
  if (!project) problems.push('Hedef proje belirlenemedi (GCLOUD_PROJECT / --project).');
  else if (project.startsWith('demo-')) problems.push(`Emulator projesi ("${project}") üretim dağıtımı değildir.`);
  else if (project !== (opts.liveProjectId || LIVE_PROJECT_ID)) problems.push(`Beklenmeyen proje: "${project}".`);

  // 2) İletişim ve yayın bilgileri.
  const c = readConfig(root, problems);
  if (bad(c.dataControllerName)) problems.push('Veri sorumlusu adı eksik veya yer tutucu.');
  if (bad(c.dataControllerAddress)) problems.push('Resmi adres eksik veya yer tutucu.');
  if (bad(c.supportEmail) || !/^[^\s@]+@[^\s@]+\.[A-Za-z]{2,}$/.test(String(c.supportEmail))) problems.push('Destek e-posta adresi eksik veya geçersiz.');
  if (bad(c.hostingBaseUrl) || !String(c.hostingBaseUrl).startsWith('https://')) problems.push('Hosting adresi (https) eksik veya yer tutucu.');
  if (c.legalPagesPublished !== true) problems.push('Hukuki sayfalar yayımlandı olarak işaretlenmedi (legalPagesPublished).');

  // 3) Sürümler.
  const v = readVersions(root, problems);

  // 4) Yürürlükteki metinlerde yer tutucu.
  const active = ['app/lib/features/auth/legal_texts.dart', 'app/lib/features/auth/legal_texts_en.dart'];
  if (v.terms) active.push('docs/legal/terms/kullanim-kosullari.tr.txt', 'docs/legal/terms/kullanim-kosullari.en.txt');
  for (const rel of active) {
    const s = read(root, rel);
    if (s === null) problems.push(`${rel} bulunamadı.`);
    else if (PLACEHOLDER.test(s.replace(/^\s*\/\/.*$/gm, ''))) problems.push(`Doldurulmamış yer tutucu: ${rel}.`);
  }

  // 5) Web sayfaları (kaynak admin/web; varsa yüklenecek derleme admin/build/web de).
  const dirs = ['admin/web'];
  if (fs.existsSync(path.join(root, 'admin/build/web'))) dirs.push('admin/build/web');
  for (const d of dirs) {
    for (const p of PAGES) {
      const rel = `${d}/${p}/index.html`;
      const s = read(root, rel);
      if (s === null) {
        problems.push(`Gerekli hukuki sayfa eksik: ${rel}.`);
        continue;
      }
      if (/class="draft"|TASLAK|\bDRAFT\b/.test(s)) problems.push(`Sayfa TASLAK durumunda: ${rel}.`);
      if (PLACEHOLDER.test(s.replace(/<style[\s\S]*?<\/style>/g, ''))) problems.push(`Sayfada yer tutucu: ${rel}.`);
      const meta = (name) => (s.match(new RegExp(`<meta name="eko-legal-${name}" content="([^"]*)">`)) || [])[1];
      const doc = p === 'kullanim-kosullari' ? 'terms' : 'kvkkNotice';
      const expect = doc === 'terms' ? v.terms : v.kvkkNotice;
      const expectDate = doc === 'terms' ? v.termsEffective : v.kvkkEffective;
      if (meta('version') !== expect) problems.push(`Sayfa sürümü yürürlükteki sürümle uyumsuz: ${rel} ("${meta('version')}" ≠ "${expect}").`);
      if (meta('status') !== 'active') problems.push(`Sayfa durumu "active" değil: ${rel} ("${meta('status')}").`);
      if (meta('document') !== doc) problems.push(`Sayfa belge türü uyumsuz: ${rel}.`);
      if (!expectDate || meta('effective-date') !== expectDate) problems.push(`Sayfa yürürlük tarihi uyumsuz: ${rel}.`);
      // TR ve EN bölümleri aynı (yürürlükteki) sürümü taşımalı.
      const langs = [...s.matchAll(/<div data-lang="(tr|en)" data-legal-version="([^"]*)"/g)];
      for (const lang of ['tr', 'en']) {
        const m = langs.find((x) => x[1] === lang);
        if (!m || m[2] !== expect) problems.push(`Sayfanın ${lang.toUpperCase()} bölümü sürümü uyumsuz: ${rel}.`);
      }
    }
  }

  // 5b) Merkezi sayfa kaynağı: üç sayfa da yürürlükteki metinden üretilmiş olmalı (taslak kaynak yayına gidemez).
  const lv = read(root, 'functions/src/lib/legalVersions.ts') || '';
  for (const p of PAGES) {
    const src = (lv.match(new RegExp(`'?${p}'?: '(draft|active)'`)) || [])[1];
    if (src !== 'active') problems.push(`Sayfa kaynağı taslak: ${p} (LEGAL_PAGE_SOURCES = "${src}").`);
  }

  // 6) Yönetici paneli derlemesi release olmalı (emulator derlemesi canlıya gidemez).
  const marker = read(root, 'admin/build/web/eko-admin-build.json');
  if (marker !== null) {
    try {
      if (JSON.parse(marker.replace(/^﻿/, '')).mode !== 'release') problems.push('Yönetici paneli derlemesi release değil (emulator yapılandırması).');
    } catch {
      problems.push('admin/build/web/eko-admin-build.json okunamadı.');
    }
  }

  // 7) Yetkili kişinin açıkça kaydettiği yayın onayı.
  const aRaw = read(root, 'docs/legal/release-approval.json');
  if (aRaw === null) problems.push('Yayın onayı kaydedilmedi: docs/legal/release-approval.json (yetkili kişi doldurur; örnek: release-approval.example.json).');
  else {
    let a = null;
    try {
      a = JSON.parse(aRaw);
    } catch {
      problems.push('docs/legal/release-approval.json geçersiz JSON.');
    }
    if (a) {
      if (bad(a.approvedBy)) problems.push('Yayın onayı: onaylayan kişi (approvedBy) eksik.');
      if (bad(a.approverRole)) problems.push('Yayın onayı: yetki/görev (approverRole) eksik.');
      const t = Date.parse(a.approvedAt);
      if (!Number.isFinite(t) || t > now.getTime()) problems.push('Yayın onayı: tarih (approvedAt) geçersiz veya gelecekte.');
      if (a.lawyerReviewed !== true) problems.push('Yayın onayı: hukukçu incelemesi (lawyerReviewed) onaylanmadı.');
      if (a.explicitlyConfirmed !== true) problems.push('Yayın onayı: açık teyit (explicitlyConfirmed) yok.');
      const av = a.versions || {};
      if (av.kvkkNotice !== v.kvkkNotice || av.explicitConsent !== v.explicitConsent || av.terms !== v.terms)
        problems.push('Yayın onayı yürürlükteki sürümlerle eşleşmiyor (yeni sürüm yeni onay ister).');
      const ac = a.config || {};
      for (const k of ['dataControllerName', 'dataControllerAddress', 'supportEmail', 'hostingBaseUrl']) {
        if (ac[k] !== c[k]) problems.push(`Yayın onayı yapılandırmayla eşleşmiyor (${k}).`);
      }
    }
  }
  return { ok: problems.length === 0, problems };
}

// ---------------- KAPALI TEST MODU ----------------
const CLOSED_TEST_APPROVAL = 'docs/legal/closed-test-approval.json';

function checkClosedTest(root, opts = {}) {
  const problems = [];
  const now = opts.now ? new Date(opts.now) : new Date();
  const live = opts.liveProjectId || LIVE_PROJECT_ID;

  // 1) Yalnızca gerçek proje (emulator / başka proje / belirsiz → ret).
  const project = opts.projectId;
  if (!project) problems.push('Hedef proje belirlenemedi (GCLOUD_PROJECT / --project).');
  else if (project !== live) problems.push(`Kapalı test yalnızca "${live}" projesinde kullanılabilir (hedef: "${project}").`);

  // 2) Sunucu kapısı kodda etkin.
  const cfg = read(root, 'functions/src/config.ts') || '';
  const m = cfg.match(/export const CLOSED_TEST = \{ enabled: (true|false), projectId: '([^']*)' \}/);
  if (!m) problems.push('functions/src/config.ts: CLOSED_TEST tanımı bulunamadı.');
  else {
    if (m[1] !== 'true') problems.push('Kapalı test kapısı kodda kapalı (CLOSED_TEST.enabled = false).');
    if (m[2] !== live) problems.push(`CLOSED_TEST.projectId "${m[2]}" ≠ "${live}".`);
  }
  const gate = read(root, 'functions/src/lib/closedTest.ts') || '';
  if (!/export function requireClosedTestAccess\(/.test(gate)) problems.push('functions/src/lib/closedTest.ts: requireClosedTestAccess bulunamadı.');
  const http = read(root, 'functions/src/lib/http.ts') || '';
  if (!/\n\s+requireClosedTestAccess\(req\);\n\s+if \(guard\) await guard\(req\);/.test(http))
    problems.push('functions/src/lib/http.ts: callable sarmalayıcısı kapalı test kapısını çağırmıyor.');

  // 3) Firestore kurallarında kapı; Storage istemciye tamamen kapalı.
  const fr = read(root, 'firestore.rules') || '';
  if (!/function closedTestOk\(\) \{\s*return request\.auth\.token\.tester == true \|\| request\.auth\.token\.admin == true\s*\|\| !exists\(\/databases\/\$\(database\)\/documents\/system\/closedTest\);\s*\}/.test(fr))
    problems.push('firestore.rules: closedTestOk kapısı bulunamadı veya değiştirilmiş.');
  if (!/function signedIn\(\) \{ return request\.auth != null && closedTestOk\(\); \}/.test(fr))
    problems.push('firestore.rules: signedIn() kapalı test kapısını kullanmıyor.');
  const sr = read(root, 'storage.rules');
  if (sr === null) problems.push('storage.rules bulunamadı.');
  else {
    const allows = [...sr.replace(/^\s*\/\/.*$/gm, '').matchAll(/allow [^;]*;/g)].map((x) => x[0]);
    if (allows.length === 0 || allows.some((a) => !/:\s*if false;$/.test(a))) problems.push('storage.rules: istemci erişimi tamamen kapalı değil.');
  }

  // 4) Yönetici paneli derlemesi release olmalı ve TASLAK hukuki sayfa içermemeli (kapalı testte YAYIMLANMAZ;
  //    scripts/closed-test-hosting.js --strip derleme çıktısından çıkarır, kaynak admin/web değişmez).
  const leftovers = findLegalArtifacts(path.join(root, 'admin/build/web'));
  if (leftovers.length)
    problems.push(`Panel derlemesinde hukuki/taslak sayfa var (kapalı testte yayımlanamaz): ${leftovers.join(', ')}. Önce: node scripts/closed-test-hosting.js --strip`);
  const marker = read(root, 'admin/build/web/eko-admin-build.json');
  if (marker !== null) {
    try {
      if (JSON.parse(marker.replace(/^\uFEFF/, '')).mode !== 'release') problems.push('Yönetici paneli derlemesi release değil (emulator yapılandırması).');
    } catch {
      problems.push('admin/build/web/eko-admin-build.json okunamadı.');
    }
  }

  // 5) Yetkili kişinin ayrıca kaydettiği KAPALI TEST onayı (hukuki yayın onayı yerine geçmez).
  const raw = read(root, CLOSED_TEST_APPROVAL);
  if (raw === null) problems.push(`Kapalı test onayı kaydedilmedi: ${CLOSED_TEST_APPROVAL} (yetkili kişi doldurur; örnek: closed-test-approval.example.json).`);
  else {
    let a = null;
    try {
      a = JSON.parse(raw.replace(/^\uFEFF/, ''));
    } catch {
      problems.push(`${CLOSED_TEST_APPROVAL} geçersiz JSON.`);
    }
    if (a) {
      if (a.scope !== 'closed-test') problems.push('Kapalı test onayı: scope "closed-test" değil.');
      if (a.projectId !== live) problems.push(`Kapalı test onayı: projectId "${a.projectId}" ≠ "${live}".`);
      if (bad(a.approvedBy)) problems.push('Kapalı test onayı: onaylayan kişi (approvedBy) eksik.');
      const t = Date.parse(a.approvedAt);
      if (!Number.isFinite(t) || t > now.getTime()) problems.push('Kapalı test onayı: tarih (approvedAt) geçersiz veya gelecekte.');
      if (a.validUntil !== undefined) {
        const u = Date.parse(a.validUntil);
        if (!Number.isFinite(u) || u <= now.getTime()) problems.push('Kapalı test onayı: süresi dolmuş veya validUntil geçersiz.');
      }
      for (const k of ['publicSignupDisabled', 'testersOnly', 'notPublicRelease']) {
        if (a.acknowledgements?.[k] !== true) problems.push(`Kapalı test onayı: ${k} teyidi yok.`);
      }
    }
  }
  return { ok: problems.length === 0, problems };
}

function resolveMode(args, env) {
  const fromArg = args.includes('--closed-test') ? 'closed-test' : '';
  const fromEnv = (env.EKO_DEPLOY_MODE || '').trim();
  if (fromEnv && fromEnv !== 'closed-test') return { error: `Bilinmeyen EKO_DEPLOY_MODE: "${fromEnv}".` };
  return { mode: fromArg || fromEnv || 'release' };
}

module.exports = { checkLegalRelease, checkClosedTest, resolveMode, LIVE_PROJECT_ID, CLOSED_TEST_APPROVAL };

if (require.main === module) {
  const args = process.argv.slice(2);
  const i = args.indexOf('--project');
  const projectId = (i >= 0 ? args[i + 1] : process.env.GCLOUD_PROJECT) || '';
  const root = path.resolve(__dirname, '..');
  const mode = resolveMode(args, process.env);
  if (mode.error) {
    console.error(`DAĞITIM ENGELLENDİ: ${mode.error}`);
    process.exit(1);
  }
  if (mode.mode === 'closed-test') {
    const ct = checkClosedTest(root, { projectId });
    const legal = checkLegalRelease(root, { projectId });
    if (ct.ok) {
      console.log('KAPALI TEST dağıtım kontrolü: GEÇTİ (yalnızca kontrollü test hesapları; GENEL YAYIN ONAYI DEĞİLDİR).');
      console.log(`  Normal hukuki yayın kontrolü hâlâ ${legal.ok ? 'geçiyor' : `ENGELLİYOR (${legal.problems.length} sorun)`}.`);
      process.exit(0);
    }
    console.error(`KAPALI TEST KONTROLÜ BAŞARISIZ — dağıtım ENGELLENDİ (${ct.problems.length} sorun):`);
    for (const p of ct.problems) console.error(`  - ${p}`);
    process.exit(1);
  }
  const r = checkLegalRelease(root, { projectId });
  if (r.ok) {
    console.log('Hukuki yayın kontrolü: GEÇTİ.');
    process.exit(0);
  }
  console.error(`HUKUKİ YAYIN KONTROLÜ BAŞARISIZ — üretim dağıtımı ENGELLENDİ (${r.problems.length} sorun):`);
  for (const p of r.problems) console.error(`  - ${p}`);
  process.exit(1);
}
