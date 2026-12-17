// Duyarlı yerleşim testleri için ortak yardımcılar (2026-12-05).
import 'dart:io';

import 'package:eko_okur_admin/core.dart';
import 'package:eko_okur_admin/responsive.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

/// Planlanan pencere boyutları (genişlik × gerçekçi yükseklik).
const kViewports = <Size>[
  Size(320, 640),
  Size(360, 780),
  Size(390, 844),
  Size(430, 932),
  Size(768, 1024),
  Size(1024, 768),
  Size(1440, 900),
];

/// Telefon yatay kullanım ve kısa ekranlar.
const kLandscape = <Size>[Size(640, 360), Size(844, 390), Size(932, 430), Size(1024, 500)];

String vpName(Size s) => '${s.width.toInt()}×${s.height.toInt()}';

bool _fontsLoaded = false;

/// Gerçek Roboto ölçüleriyle ölç (test yazı tipi her harfi kare çizer ve taşmaları gerçekte olduğundan fazla gösterir).
/// Panelin gömülü yazı tipi kullanılır; kalın yazılar motor tarafından üretilir (canlıdaki gibi).
Future<void> loadAdminFonts() async {
  if (_fontsLoaded) return;
  await initializeDateFormatting('tr_TR');
  final bytes = File('assets/fonts/roboto/Roboto-Regular.ttf').readAsBytesSync();
  await (FontLoader('Roboto')..addFont(Future.value(ByteData.view(bytes.buffer)))).load();
  _fontsLoaded = true;
}

void setViewport(WidgetTester t, Size size, {double keyboard = 0}) {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  t.view.viewInsets = FakeViewPadding(bottom: keyboard);
}

void resetViewport(WidgetTester t) {
  t.view.reset();
}

/// Panelin MaterialApp'i ile aynı tema/yerelleştirme/uyarlanmış tema sarmalayıcısı.
Widget adminTestApp(Widget home) => MaterialApp(
      theme: adminTheme(),
      locale: const Locale('tr', 'TR'),
      supportedLocales: const [Locale('tr', 'TR')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: adaptiveThemeBuilder,
      home: home,
    );

/// Diyaloğu gerçek kullanımdaki gibi açan düğmeli ekran.
Widget dialogOpener(Future<void> Function(BuildContext c) open) => Scaffold(
      body: Builder(
        builder: (c) => Center(child: TextButton(onPressed: () => open(c), child: const Text('aç'))),
      ),
    );

/// Çizimde taşma/hata olmadığını doğrular (RenderFlex taşması vb. test çerçevesine hata olarak düşer).
void expectNoLayoutErrors(WidgetTester t, String where) {
  final e = t.takeException();
  expect(e, isNull, reason: '$where: ${e is FlutterError ? e.toStringDeep() : e}');
}

/// Görünür alandaki tüm dokunulabilir düğmelerin en az [min] px olduğunu denetler (telefon/tablet).
void expectTouchTargets(WidgetTester t, String where, {double min = 40}) {
  final finders = [
    find.byWidgetPredicate((w) => w is ButtonStyleButton && w.onPressed != null),
    find.byWidgetPredicate((w) => w is IconButton && w.onPressed != null),
  ];
  for (final f in finders) {
    for (final e in f.evaluate()) {
      final box = e.renderObject as RenderBox?;
      if (box == null || !box.hasSize || !box.attached) continue;
      final s = box.size;
      if (s.width == 0 || s.height == 0) continue; // ekranda olmayan / gizli
      expect(s.height >= min && s.width >= min, isTrue, reason: '$where: ${e.widget.runtimeType} $s < $min');
    }
  }
}
