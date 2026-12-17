// Paylaşım kartı kaydetme hatası (2026-11-28): kullanıcıya teknik hata yerine yerelleştirilmiş mesaj.
//   TR: "Görsel kaydedilemedi. Lütfen tekrar deneyin."   EN: "Unable to save the image. Please try again."
import 'dart:io';

import 'package:eko_okur/core/constants.dart';
import 'package:eko_okur/core/locale_controller.dart';
import 'package:eko_okur/core/theme.dart';
import 'package:eko_okur/features/share/png_saver_io.dart';
import 'package:eko_okur/features/share/share_content.dart';
import 'package:eko_okur/features/share/share_failure.dart';
import 'package:eko_okur/features/share/share_sheet.dart';
import 'package:eko_okur/l10n/app_localizations.dart';
import 'package:eko_okur/l10n/app_localizations_en.dart';
import 'package:eko_okur/l10n/app_localizations_tr.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/test_l10n.dart';

const _tr = 'Görsel kaydedilemedi. Lütfen tekrar deneyin.';
const _en = 'Unable to save the image. Please try again.';
final AppLocalizations _trL = AppLocalizationsTr();
final AppLocalizations _enL = AppLocalizationsEn();
final _bytes = Uint8List.fromList([0x89, 0x50, 0x4e, 0x47]);
const _gal = MethodChannel('gal');

/// Galeri paketinin (gal) platform kanalını taklit eder.
void _mockGal({bool hasPermission = true, bool grant = true, PlatformException? putError}) {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(_gal, (call) async {
    switch (call.method) {
      case 'hasPermission':
        return hasPermission;
      case 'requestPermission':
        return grant;
      case 'putImageBytes':
        if (putError != null) throw putError;
        return null;
    }
    return null;
  });
}

/// Arayüze sızmaması gereken teknik ifadeler (galeri paketinin İngilizce mesajları, kodlar, tür adları).
final _technical = RegExp(
    r'GalException|PlatformException|MissingPlugin|NOT_ENOUGH_SPACE|NOT_SUPPORTED_FORMAT|UNEXPECTED|'
    r'Not enough space|Unsupported file format|unexpected error has occurred|StateError|Exception:|Bad state');

Future<String> _failureOf(Future<String> f) async {
  try {
    await f;
  } on ShareFailure catch (e) {
    return e.message;
  }
  fail('ShareFailure bekleniyordu');
}

void main() {
  setUpAll(() => AppTheme.useGoogleFonts = false);
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(_gal, null);
    ShareService.debugSaveOverride = null;
  });

  group('Galeriye kaydetme (Android/iOS) — hata türleri', () {
    test('metinler kullanıcının verdiği birebir metinler', () {
      expect(_trL.shareSaveFailed, _tr);
      expect(_enL.shareSaveFailed, _en);
    });

    for (final code in ['NOT_ENOUGH_SPACE', 'NOT_SUPPORTED_FORMAT', 'UNEXPECTED', 'BILINMEYEN_KOD']) {
      test('$code → yerelleştirilmiş genel mesaj (TR/EN), teknik ayrıntı yok', () async {
        _mockGal(putError: PlatformException(code: code, message: 'native detail /data/user/0/x.png'));
        final tr = await _failureOf(savePngToDevice(_bytes, 'eko-okur-rozet.png', _trL));
        final en = await _failureOf(savePngToDevice(_bytes, 'eko-okur-rozet.png', _enL));
        expect(tr, _tr);
        expect(en, _en);
        expect(_technical.hasMatch(tr) || _technical.hasMatch(en) || tr.contains('/data/'), isFalse);
      });
    }

    test('galeri eklentisi yoksa (MissingPluginException) da aynı mesaj', () async {
      // İşleyici yok → MissingPluginException (gal bunu GalException'a çevirmez)
      expect(await _failureOf(savePngToDevice(_bytes, 'a.png', _trL)), _tr);
      expect(await _failureOf(savePngToDevice(_bytes, 'a.png', _enL)), _en);
    });

    test('izin verilmedi → mevcut izin yönlendirmesi korunur (teknik değil)', () async {
      _mockGal(hasPermission: false, grant: false);
      expect(await _failureOf(savePngToDevice(_bytes, 'a.png', _trL)), _trL.shareGalleryPermissionDenied);
      _mockGal(putError: PlatformException(code: 'PERMISSION_DENIED'));
      expect(await _failureOf(savePngToDevice(_bytes, 'a.png', _enL)), _enL.shareGalleryPermissionDenied);
    });

    test('başarılı kayıt mesajı değişmedi', () async {
      _mockGal();
      expect(await savePngToDevice(_bytes, 'a.png', _trL), _trL.shareSavedToGallery);
    });
  });

  group('Paylaşım önizleme sayfası — kaydet düğmesi', () {
    Widget app(String lang) => MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: ThemeController(ThemeMode.light)),
            ChangeNotifierProvider.value(value: LocaleController(LocaleController.byCode(lang))),
          ],
          child: Builder(
            builder: (context) => MaterialApp(
              theme: AppTheme.light(),
              darkTheme: AppTheme.dark(),
              locale: context.watch<LocaleController>().locale,
              supportedLocales: LocaleController.supportedLocales,
              localizationsDelegates: ekoTestLocalizationsDelegates,
              builder: (context, c) => EkoThemeScope(child: c!),
              home: Scaffold(
                body: SingleChildScrollView(
                  child: SharePreviewSheet(
                    data: ShareContent.badge(
                      def: badgeDefs.firstWhere((b) => b.id == 'bookworm'),
                      earned: true,
                      displayName: 'Elifnur',
                      username: 'elif',
                    )!,
                  ),
                ),
              ),
            ),
          ),
        );

    Future<void> tapSave(WidgetTester tester) async {
      await tester.tap(find.byIcon(Icons.save_alt_rounded));
      // Kart görüntüsü gerçek zamanlı üretilir (RepaintBoundary.toImage)
      for (var i = 0; i < 20 && find.byIcon(Icons.error_outline_rounded).evaluate().isEmpty; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump();
      }
    }

    for (final (lang, expected) in [('tr', _tr), ('en', _en)]) {
      testWidgets('$lang: beklenmeyen teknik hata → yalnızca yerelleştirilmiş mesaj', (tester) async {
        tester.view.physicalSize = const Size(600, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        ShareService.debugSaveOverride = (png, name, l10n) async =>
            throw PlatformException(code: 'NOT_ENOUGH_SPACE', message: 'Not enough space for storage.');
        await tester.pumpWidget(app(lang));
        await tester.pumpAndSettle();
        await tapSave(tester);
        expect(find.text(expected), findsOneWidget);
        expect(find.byIcon(Icons.error_outline_rounded), findsOneWidget);
        final shown = tester.widgetList<Text>(find.byType(Text)).map((t) => t.data ?? '').join(' | ');
        expect(_technical.hasMatch(shown), isFalse, reason: shown);
      });
    }

    testWidgets('ShareFailure mesajı aynen gösterilir (ör. izin yönlendirmesi); düğme yeniden kullanılabilir', (tester) async {
      tester.view.physicalSize = const Size(600, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      ShareService.debugSaveOverride = (png, name, l10n) async => throw ShareFailure(l10n.shareGalleryPermissionDenied);
      await tester.pumpWidget(app('tr'));
      await tester.pumpAndSettle();
      await tapSave(tester);
      expect(find.text(_trL.shareGalleryPermissionDenied), findsOneWidget);
      final btn = tester.widget<OutlinedButton>(find.ancestor(of: find.byIcon(Icons.save_alt_rounded), matching: find.byWidgetPredicate((w) => w is OutlinedButton)));
      expect(btn.onPressed, isNotNull, reason: 'hata sonrası tekrar denenebilir');
    });
  });

  test('kaynak denetimi: paylaşım/kaydetme kodu ham hata metnini arayüze yazmaz', () {
    for (final p in [
      'lib/features/share/share_sheet.dart',
      'lib/features/share/png_saver_io.dart',
      'lib/features/share/png_saver_web.dart',
    ]) {
      final s = File(p).readAsStringSync();
      expect(s.contains('e.toString()'), isFalse, reason: p);
      expect(s.contains('.type.message'), isFalse, reason: p);
      expect(RegExp(r"_status = .*'\$e'").hasMatch(s), isFalse, reason: p);
      expect(s.contains('throw Exception('), isFalse, reason: p);
    }
    final arb = File('lib/l10n/app_tr.arb').readAsStringSync();
    expect(arb.contains('"shareSaveFailed": "$_tr"'), isTrue);
    expect(File('lib/l10n/app_en.arb').readAsStringSync().contains('"shareSaveFailed": "$_en"'), isTrue);
  });
}
