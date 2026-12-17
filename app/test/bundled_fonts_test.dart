// Gömülü yazı tipleri (2026-11-28): Inter + Manrope `assets/google_fonts/` altında; çalışma anında Google'dan indirme
// KAPALI. Bu testler ağ OLMADAN (flutter_test tüm HTTP isteklerini 400 ile reddeder) gerçek tema ve paylaşım kartının
// istediği her ağırlığın paket içinden yüklendiğini ve eksik bir dosyada ağa çıkılmadığını doğrular.
import 'dart:async';
import 'dart:io';

import 'package:eko_okur/core/theme.dart';
import 'package:eko_okur/features/share/share_card.dart';
import 'package:eko_okur/features/share/share_content.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

/// Paketin (google_fonts 6.3.3) beklediği dosya boyutları; dosyalar fonts.gstatic.com'dan paketin SHA-256 değerleriyle
/// doğrulanarak alındı (PROJECT_HANDOFF.md §0.3.19).
const _expected = <String, int>{
  'Inter-Regular.ttf': 303384,
  'Inter-Medium.ttf': 308288,
  'Manrope-Regular.ttf': 94948,
  'Manrope-Medium.ttf': 95036,
  'Manrope-SemiBold.ttf': 95072,
  'Manrope-Bold.ttf': 94904,
  'Manrope-ExtraBold.ttf': 95664,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('yazı tipi dosyaları ve OFL lisansları pakette; pubspec klasörü varlık olarak tanımlıyor', () {
    for (final e in _expected.entries) {
      final f = File('assets/google_fonts/${e.key}');
      expect(f.existsSync(), isTrue, reason: e.key);
      expect(f.lengthSync(), e.value, reason: e.key);
    }
    for (final name in ['Inter', 'Manrope']) {
      final lic = File('assets/google_fonts/OFL-$name.txt').readAsStringSync();
      expect(lic, contains('SIL OPEN FONT LICENSE Version 1.1'));
      expect(lic, contains('$name Project Authors'));
    }
    expect(File('pubspec.yaml').readAsStringSync(), contains('- assets/google_fonts/'));
  });

  test('uygulama açılışı indirmeyi kapatır ve lisansları kaydeder', () {
    final main = File('lib/main.dart').readAsStringSync();
    expect(main, contains('AppTheme.lockBundledFonts();'));
    expect(main, contains('AppTheme.registerFontLicenses();'));
  });

  // Not: yükleme gerçek async bölgede yapılır (testWidgets'in sahte zamanlayıcısında başlayan yükleme tamamlanmaz).
  test('tema (açık/koyu) ve paylaşım kartının istediği her ağırlık ağ olmadan gömülü dosyadan yüklenir', () async {
    AppTheme.useGoogleFonts = true;
    GoogleFonts.config.allowRuntimeFetching = true; // build() bunu kapatmalı
    for (final theme in [AppTheme.light(), AppTheme.dark()]) {
      expect(GoogleFonts.config.allowRuntimeFetching, isFalse);
      // Görünüm korunur: aile adları paketin önceki (indirmeli) dönemindeki adlarla aynı.
      expect(theme.textTheme.bodyMedium!.fontFamily, 'Inter_regular');
      expect(theme.textTheme.titleLarge!.fontFamily, 'Manrope_regular');
    }
    // Paylaşım kartı `_t(…, FontWeight.wX, …)` → GoogleFonts.manrope: kaynakta kullanılan her ağırlık yüklenmeli.
    final src = File('lib/features/share/share_card.dart').readAsStringSync();
    final weights = RegExp(r'_t\([^;]*?FontWeight\.w(\d)00').allMatches(src).map((m) => int.parse(m[1]!)).toSet();
    expect(weights, isNotEmpty);
    for (final w in weights) {
      GoogleFonts.manrope(fontWeight: FontWeight.values[w - 1]);
    }
    await GoogleFonts.pendingFonts(); // eksik dosya veya ağ denemesi olsaydı hata fırlatırdı
    // Paylaşım kartı da gerçekten oluşturulabilir (kilit + gömülü Manrope).
    final data = ShareContent.reward(status: 'completed', rewardName: 'Fidan Dikme', icon: 'tree', displayName: 'E')!;
    expect(ShareCard(data: data), isA<Widget>());
    AppTheme.useGoogleFonts = false;
  });

  test('pakette olmayan bir ağırlık istenirse AĞA ÇIKILMAZ, hata verir', () async {
    final errors = <Object>[];
    await runZonedGuarded(() async {
      AppTheme.lockBundledFonts();
      GoogleFonts.inter(fontWeight: FontWeight.w900); // Inter Black gömülü değil
      try {
        await GoogleFonts.pendingFonts();
      } catch (e) {
        errors.add(e);
      }
    }, (e, _) => errors.add(e));
    expect(errors, isNotEmpty);
    expect(errors.every((e) => '$e'.contains('allowRuntimeFetching is false')), isTrue);
  });
}
