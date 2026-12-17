// Gizlilik (/gizlilik) ve hesap silme (/hesap-silme) web sayfaları (2026-11-28): taslakla tutarlılık ve güvenlik.
import 'dart:io';

import 'package:eko_okur/core/legal_config.dart';
import 'package:eko_okur/features/auth/legal_texts_draft.dart';
import 'package:flutter_test/flutter_test.dart';

String _unescape(String s) => s
    .replaceAll('&quot;', '"')
    .replaceAll('&#x27;', "'")
    .replaceAll('&amp;', '&')
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll(RegExp(r'<[^>]+>'), '');

Set<String> _emails(String s) => RegExp(r'[\w.+-]+@[\w-]+(?:\.[\w-]+)+').allMatches(s).map((m) => m.group(0)!).toSet();

void main() {
  final privacy = File('../admin/web/gizlilik/index.html').readAsStringSync();
  final deletion = File('../admin/web/hesap-silme/index.html').readAsStringSync();
  // 2026-11-30 (Aşama 2): kullanım koşulları TASLAK sayfası (kaynak docs/legal/terms/*.txt; uygulamada kabul edilmez).
  final terms = File('../admin/web/kullanim-kosullari/index.html').readAsStringSync();

  test('gizlilik sayfası taslak aydınlatma metninin TÜM satırlarını (TR + EN) içerir; taslak uyarısı görünür', () {
    final plain = _unescape(privacy);
    for (final text in [kvkkNoticeDraftTr, kvkkNoticeDraftEn]) {
      for (final line in text.split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty)) {
        final body = line.startsWith('• ') ? line.substring(2) : line;
        expect(plain.contains(body), isTrue, reason: body.substring(0, body.length.clamp(0, 60)));
      }
    }
    expect(plain, contains('TASLAK — henüz yürürlükte değildir'));
    expect(plain, contains('DRAFT — not yet in force'));
    expect(plain, contains('[hukukçu kararı]'));
  });

  test('hesap silme sayfası: uygulama içi adımlar uygulamadaki gerçek yol; e-posta talebi + sahiplik doğrulaması; yer tutucu', () {
    final plain = _unescape(deletion);
    expect(plain, contains('Profil sekmesine'));
    expect(plain, contains('Gizlilik ve Güvenlik bölümünde Hesabımı sil'));
    expect(plain, contains('Under Privacy and security, tap Delete my account'));
    expect(plain, contains('Hesap sahipliğinin doğrulanması'));
    expect(plain, contains('Verifying account ownership'));
    // 2026-12-03: e-posta ile silme talebi merkezi destek adresine (kSupportEmail); başka adres yok.
    expect(plain, contains('$kSupportEmail adresine "Hesap silme talebi" konulu'));
    expect(plain, contains(kSupportEmail));
    expect(_emails(plain), {kSupportEmail}, reason: 'yalnızca merkezi destek adresi');
  });

  test('sayfalar giriş gerektirmez ve dış kaynak yüklemez; mobil uyumlu; dizinden çıkarılmaz', () {
    for (final s in [privacy, deletion, terms]) {
      expect(RegExp(r'''<script[^>]*\bsrc=''').hasMatch(s), isFalse);
      expect(RegExp(r'''(href|src)="https?://''').hasMatch(s), isFalse);
      expect(s, contains('name="viewport"'));
      expect(s, contains('prefers-color-scheme:dark'));
      expect(s.contains('firebase'), isFalse, reason: 'Firebase/oturum kodu yok');
    }
    expect(File('../admin/web/legal-assets/eko-okur-logo.png').existsSync(), isTrue);
  });

  test('kullanım koşulları sayfası kaynak metnin TÜM satırlarını (TR + EN) içerir; taslak; uydurulmuş bilgi yok', () {
    final plain = _unescape(terms);
    for (final lang in ['tr', 'en']) {
      final src = File('../docs/legal/terms/kullanim-kosullari.$lang.txt').readAsStringSync();
      for (final line in src.split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty)) {
        final body = line.startsWith('• ') ? line.substring(2) : line;
        expect(plain.contains(body), isTrue, reason: body.substring(0, body.length.clamp(0, 60)));
      }
    }
    expect(plain, contains('TASLAK — henüz yürürlükte değildir; uygulamada kabul edilmez'));
    expect(plain, contains('DRAFT — not yet in force; not accepted in the app'));
    expect(_emails(plain), {kSupportEmail}, reason: 'yalnızca merkezi destek adresi');
    // Kullanıcı kararları: askıya alma yok, silinen hesap geri gelmez, XP'nin parasal değeri yok.
    expect(plain, contains('Uygulamada hesap askıya alma yoktur'));
    expect(plain, contains('The app has no account suspension'));
    expect(plain, contains('Parasal değeri yoktur'));
    expect(plain, contains('It has no monetary value'));
    // İki dilde aynı bölüm ve madde sayısı
    int count(String s, String p) => p.allMatches(s).length;
    final tr = File('../docs/legal/terms/kullanim-kosullari.tr.txt').readAsStringSync();
    final en = File('../docs/legal/terms/kullanim-kosullari.en.txt').readAsStringSync();
    expect(count(tr, '• '), count(en, '• '));
    expect(count(tr, '['), count(en, '['));
    expect(RegExp(r'^\d+\. ', multiLine: true).allMatches(tr).length, RegExp(r'^\d+\. ', multiLine: true).allMatches(en).length);
  });

  test('Hosting yapılandırması değişmedi (yönetici paneli yönlendirmesi korunur)', () {
    final fb = File('../firebase.json').readAsStringSync();
    expect(fb, contains('"public": "admin/build/web"'));
    expect(fb, contains('"rewrites": [{ "source": "**", "destination": "/index.html" }]'));
  });
}
