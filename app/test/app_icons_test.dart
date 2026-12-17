// Uygulama simgeleri ve yerel açılış ekranı (2026-11-28): mağaza kabul şartları + Flutter açılış animasyonu korunur.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// PNG IHDR: genişlik, yükseklik, renk türü (2 = RGB, 6 = RGBA).
(int, int, int) _png(String path) {
  final b = File(path).readAsBytesSync();
  expect(b.sublist(1, 4), [0x50, 0x4E, 0x47], reason: path);
  int u32(int o) => (b[o] << 24) | (b[o + 1] << 16) | (b[o + 2] << 8) | b[o + 3];
  return (u32(16), u32(20), b[25]);
}

void main() {
  const icons = 'ios/Runner/Assets.xcassets/AppIcon.appiconset';

  test('iOS: her simge Contents.json boyutunda, şeffaflık YOK (RGB); 1024×1024 mağaza simgesi var', () {
    final images = (jsonDecode(File('$icons/Contents.json').readAsStringSync())['images'] as List).cast<Map>();
    expect(images.length, 19);
    for (final img in images) {
      final pt = double.parse((img['size'] as String).split('x').first);
      final px = (pt * int.parse((img['scale'] as String)[0])).round();
      final (w, h, color) = _png('$icons/${img['filename']}');
      expect((w, h), (px, px), reason: '${img['filename']}');
      expect(color, 2, reason: '${img['filename']} şeffaflık içermemeli (App Store)');
    }
    expect(images.any((i) => i['idiom'] == 'ios-marketing' && i['size'] == '1024x1024'), isTrue);
  });

  test('Android: eski tip + uyarlanabilir simge (108dp ön katman, marka zemini) + açılış logosu', () {
    const res = 'android/app/src/main/res';
    const dens = {'mdpi': 1.0, 'hdpi': 1.5, 'xhdpi': 2.0, 'xxhdpi': 3.0, 'xxxhdpi': 4.0};
    dens.forEach((d, k) {
      expect(_png('$res/mipmap-$d/ic_launcher.png').$1, (48 * k).round());
      final fg = _png('$res/mipmap-$d/ic_launcher_foreground.png');
      expect(fg.$1, (108 * k).round());
      expect(fg.$3, 6, reason: 'ön katman şeffaf olmalı');
      expect(File('$res/drawable-$d/launch_logo.png').existsSync(), isTrue);
    });
    final adaptive = File('$res/mipmap-anydpi-v26/ic_launcher.xml').readAsStringSync();
    expect(adaptive, contains('@color/ic_launcher_background'));
    expect(adaptive, contains('@mipmap/ic_launcher_foreground'));
    expect(File('$res/values/colors.xml').readAsStringSync(), contains('#07140F'));
    for (final d in ['drawable', 'drawable-v21']) {
      final xml = File('$res/$d/launch_background.xml').readAsStringSync();
      expect(xml, contains('@color/eko_splash_background'));
      expect(xml, contains('@drawable/launch_logo'));
      expect(xml.contains('@android:color/white'), isFalse, reason: 'Flutter varsayılan beyaz açılış kaldırıldı');
    }
    expect(File('$res/values-v31/styles.xml').readAsStringSync(), contains('windowSplashScreenBackground'));
  });

  test('iOS açılış ekranı marka zemini; Flutter açılış animasyonu aynı logo ve zeminle DEĞİŞMEDEN kullanılır', () {
    final sb = File('ios/Runner/Base.lproj/LaunchScreen.storyboard').readAsStringSync();
    expect(sb, contains('red="0.027450980392156862" green="0.078431372549019607" blue="0.058823529411764705"'));
    expect(_png('ios/Runner/Assets.xcassets/LaunchImage.imageset/LaunchImage@3x.png').$2, 555);
    final splash = File('lib/features/splash/splash_screen.dart').readAsStringSync();
    expect(splash, contains("'assets/branding/eko_okur_logo_transparent.png'"));
    expect(splash, contains('const Color(0xFF07140F)'));
    expect(splash, contains('Tween<double>(begin: 1.0, end: SplashScreen.targetScale)'));
  });

  test('iOS: yerelleştirilmiş izin metinleri ve gizlilik bildirimi hazır (Xcode hedefe ekleme Mac adımı)', () {
    expect(File('ios/Runner/tr.lproj/InfoPlist.strings').readAsStringSync(), contains('"NSPhotoLibraryAddUsageDescription" ='));
    expect(File('ios/Runner/en.lproj/InfoPlist.strings').readAsStringSync(), contains('save badge and reward share cards'));
    final pm = File('ios/Runner/PrivacyInfo.xcprivacy').readAsStringSync();
    expect(pm, contains('<key>NSPrivacyTracking</key>\n\t<false/>'));
    expect(pm, contains('CA92.1'));
    final plist = File('ios/Runner/Info.plist').readAsStringSync();
    expect(plist, contains('<key>CFBundleLocalizations</key>'));
    expect(plist.contains('ITSAppUsesNonExemptEncryption'), isFalse, reason: 'doğrulanmamış beyan eklenmez');
  });
}
