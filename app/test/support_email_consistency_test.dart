// Destek e-postası (2026-12-03): TEK KAYNAK `kSupportEmail` (lib/core/legal_config.dart). Bütün hukuki kaynaklarda, üretilen
// web sayfalarında ve uygulama taslaklarında geçen her e-posta adresi bu değerle birebir aynı olmalı; eski yer tutucular kalmamalı.
// Yürürlükteki 2026-11-v1 metinleri (legal_texts.dart / legal_texts_en.dart) BİLİNÇLİ olarak DEĞİŞTİRİLMEDİ.
import 'dart:io';

import 'package:eko_okur/core/legal_config.dart';
import 'package:eko_okur/features/auth/legal_texts.dart';
import 'package:eko_okur/features/auth/legal_texts_draft.dart';
import 'package:eko_okur/features/auth/terms_texts_draft.dart';
import 'package:flutter_test/flutter_test.dart';

final _email = RegExp(r'[\w.+-]+@[\w-]+(?:\.[\w-]+)+');
Set<String> _emails(String s) => _email.allMatches(s).map((m) => m.group(0)!).toSet();
String _read(String p) => File(p).readAsStringSync();

void main() {
  test('merkezi değer ve uygulama yapılandırması', () {
    expect(kSupportEmail, 'support@eko-okur.invalid');
    expect(LegalConfig.current.supportEmail, same(kSupportEmail));
  });

  test('taslak metinler (aydınlatma, koşullar) yalnızca merkezi adresi içerir; Dart taslağı sabiti kullanır', () {
    for (final s in [kvkkNoticeDraftTr, kvkkNoticeDraftEn, termsDraftTextTr, termsDraftTextEn]) {
      expect(_emails(s), {kSupportEmail});
    }
    final draftSrc = _read('lib/features/auth/legal_texts_draft.dart');
    expect(draftSrc, contains(r'$kSupportEmail'));
    expect(_emails(draftSrc), isEmpty, reason: 'adres Dart taslağında elle yazılmaz');
  });

  test('koşul kaynağı ve üretilen web sayfaları: yalnızca merkezi adres; eski yer tutucu yok', () {
    final files = [
      '../docs/legal/terms/kullanim-kosullari.tr.txt',
      '../docs/legal/terms/kullanim-kosullari.en.txt',
      '../admin/web/gizlilik/index.html',
      '../admin/web/hesap-silme/index.html',
      '../admin/web/kullanim-kosullari/index.html',
    ];
    for (final f in files) {
      final s = _read(f);
      expect(_emails(s), {kSupportEmail}, reason: f);
      for (final old in ['[destek e-posta adresi', '[support email address', 'iletisim@ornek.com', 'contact@example.com', '[iletişim e-postası]', '[contact email]']) {
        expect(s.contains(old), isFalse, reason: '$f: $old');
      }
    }
  });

  test('web/koşul üreticileri adresi merkezi yapılandırmadan okur (elle yazılmış adres yok)', () {
    for (final f in ['../scripts/build_legal_pages.py', '../scripts/build_terms_dart.py']) {
      final s = _read(f);
      expect(s, contains('const kSupportEmail'), reason: f);
      expect(_emails(s), isEmpty, reason: f);
    }
  });

  test('yürürlükteki 2026-11-v1 metni DEĞİŞMEDİ (yeni sürüm ve hukukçu onayı gerektirir)', () {
    expect(kvkkNoticeVersion, '2026-11-v1');
    expect(kvkkNoticeText, contains('[iletisim@ornek.com]'));
  });
}
