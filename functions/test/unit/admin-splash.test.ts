/**
 * Yönetici paneli açılış yükleme göstergesi (2026-12-05): telefonda yavaş bağlantıda panel kodu (main.dart.js + CanvasKit
 * + Firebase SDK, ~2,6–3,3 MB) inene kadar boş beyaz ekran kalıyordu. admin/web/index.html artık logo + gösterge gösterir,
 * 15 sn'de veya betik yükleme hatasında bağlantı/yenileme mesajı açar ve Flutter ilk kareyi çizince tamamen kaldırılır.
 * Bu kaynak denetimi göstergenin hafif, harici bağımlılıksız ve panel davranışını değiştirmeyen biçimde kalmasını korur.
 */
import { describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, statSync } from 'node:fs';
import { resolve } from 'node:path';

const root = resolve(process.cwd(), '..');
const read = (p: string) => readFileSync(resolve(root, p), 'utf8').replace(/\r\n/g, '\n').replace(/^﻿/, '');
const html = () => read('admin/web/index.html');

describe('Yönetici paneli açılış göstergesi', () => {
  test('gösterge Flutter betiğinden ÖNCE gelir; logo, başlık, gösterge ve yavaş yükleme mesajı var', () => {
    const h = html();
    const splash = h.indexOf('<div id="eko-splash"');
    const boot = h.indexOf('<script src="flutter_bootstrap.js" async></script>');
    assert.ok(splash > 0 && boot > splash, 'gösterge flutter_bootstrap.js betiğinden önce');
    assert.match(h, /<img class="eko-logo" src="splash\/eko-okur-logo\.png" alt="Eko Okur" width="96" height="96">/);
    assert.match(h, /class="eko-title">Eko Okur Yönetim</);
    assert.match(h, /class="eko-spinner" aria-hidden="true"/);
    assert.match(h, /role="status" aria-live="polite" aria-busy="true"/);
    assert.match(h, /İnternet bağlantını kontrol edip sayfayı yenileyebilirsin\./);
    assert.match(h, /<button type="button" class="eko-reload">Sayfayı yenile<\/button>/);
  });

  test('yavaş yükleme: 15 sn zamanlayıcı + betik/bağlantı yükleme hatası mesajı açar; yenile düğmesi sayfayı yeniler', () => {
    const h = html();
    assert.match(h, /var SLOW_MS = 15000;/);
    assert.match(h, /setTimeout\(showSlow, SLOW_MS\)/);
    assert.match(h, /window\.addEventListener\('error', onResourceError, true\)/);
    assert.match(h, /t\.tagName === 'SCRIPT' \|\| t\.tagName === 'LINK'/);
    assert.match(h, /addEventListener\('click', function \(\) \{ window\.location\.reload\(\); \}\)/);
  });

  test('Flutter ilk kareyi çizince gösterge tamamen kaldırılır (zamanlayıcı ve dinleyici temizlenir)', () => {
    const h = html();
    const s = h.slice(h.indexOf("window.addEventListener('flutter-first-frame'"));
    assert.ok(s.length > 0, 'flutter-first-frame dinleyicisi');
    const handler = s.slice(0, s.indexOf('{ once: true }'));
    assert.match(handler, /clearTimeout\(slowTimer\)/);
    assert.match(handler, /removeEventListener\('error', onResourceError, true\)/);
    assert.match(handler, /splash\.parentNode\.removeChild\(splash\)/);
  });

  test('harici kütüphane/adres yok; panel teması renkleri; logo hafif', () => {
    const h = html();
    assert.ok(!/https?:\/\//.test(h.replace(/<!--[\s\S]*?-->/g, '')), 'yorum dışında harici adres yok');
    assert.equal((h.match(/<script/g) ?? []).length, 2, 'yalnızca satır içi gösterge betiği + flutter_bootstrap.js');
    assert.ok(!/<link rel="stylesheet"/.test(h), 'harici stil dosyası yok');
    const core = read('admin/lib/core.dart');
    for (const [name, hex] of [['bg', 'F7F5F0'], ['primary', '1E7A57'], ['primarySoft', 'E1F0E8'], ['text', '1D2321'], ['text2', '5E6864']]) {
      assert.ok(core.includes(`static const ${name} = Color(0xFF${hex});`), `core.dart ${name}`);
      assert.ok(h.includes(`#${hex}`), `index.html ${name}`);
    }
    const size = statSync(resolve(root, 'admin/web/splash/eko-okur-logo.png')).size;
    assert.ok(size > 1000 && size < 50_000, `logo boyutu ${size} B`);
  });

  test('viewport etiketi Flutter motorunun yerleştirdiği değerle aynı (panel davranışı değişmez)', () => {
    assert.match(html(), /<meta name="viewport" content="width=device-width, initial-scale=1\.0, maximum-scale=5\.0">/);
    assert.equal((html().match(/name="viewport"/g) ?? []).length, 1);
  });

  test('ana sayfada hukuki/taslak işareti yok (kapalı test Hosting denetimi ana sayfayı reddetmez)', () => {
    const h = html();
    assert.ok(!/<meta name="eko-legal-|data-legal-version=|class="draft"|\bTASLAK\b/.test(h));
  });
});
