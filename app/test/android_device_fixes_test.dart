// 2026-12-03: gerçek Android cihazda bulunan iki hatanın regresyon testleri.
//  1) Emulator modunun sahte API anahtarı Android Cloud Functions SDK'sının (firebase-iid → Firebase Installations) biçim
//     denetimini geçmeli; aksi hâlde TÜM callable'lar (kayıt, günlük giriş, Atık Avcısı …) sunucuya ulaşmadan düşer.
//  2) Avatar seçici kısa yükseklikte (klavye açık, küçük ekran, büyük yazı) taşmamalı; 25 avatar erişilebilir kalmalı.
import 'dart:io';

import 'package:eko_okur/core/constants.dart';
import 'package:eko_okur/core/env.dart';
import 'package:eko_okur/core/locale_controller.dart';
import 'package:eko_okur/core/theme.dart';
import 'package:eko_okur/features/profile/avatar_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'support/test_l10n.dart';

Widget _app(Widget child, {String lang = 'tr', ThemeMode mode = ThemeMode.light, double textScale = 1}) => MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: ThemeController(mode)),
        ChangeNotifierProvider.value(value: LocaleController(LocaleController.byCode(lang))),
      ],
      child: Builder(
        builder: (context) => MaterialApp(
          locale: context.watch<LocaleController>().locale,
          supportedLocales: LocaleController.supportedLocales,
          localizationsDelegates: ekoTestLocalizationsDelegates,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: context.watch<ThemeController>().mode,
          builder: (context, c) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
            child: EkoThemeScope(child: c!),
          ),
          home: Scaffold(body: child),
        ),
      ),
    );

void main() {
  setUpAll(() => AppTheme.useGoogleFonts = false);

  group('Emulator API anahtarı (Android callable kök nedeni)', () {
    test('biçim Firebase Installations denetimini geçer (A + 38 karakter, AIza…) ve gerçek anahtar değildir', () {
      expect(RegExp(r'^A[\w-]{38}$').hasMatch(Env.emulatorDemoApiKey), isTrue);
      expect(Env.emulatorDemoApiKey, startsWith('AIza'));
      expect(Env.emulatorDemoApiKey, contains('NotARealKey'));
    });

    test('yalnızca emulator seçeneklerinde kullanılır; eski geçersiz anahtar ve canlı yapılandırma değişmedi', () {
      final init = File('lib/core/firebase_init.dart').readAsStringSync();
      expect(init, contains('apiKey: Env.emulatorDemoApiKey,'));
      expect(init.contains("'demo-api-key'"), isFalse);
      expect(init, contains("projectId: 'demo-eko-okur'"));
      expect(File('lib/firebase_options.dart').readAsStringSync().contains('NotARealKey'), isFalse, reason: 'canlı seçenekler ayrı');
    });
  });

  group('Avatar seçici taşma düzeltmesi', () {
    for (final lang in ['tr', 'en']) {
      for (final mode in [ThemeMode.light, ThemeMode.dark]) {
        for (final (w, h, scale) in [(320.0, 300.0, 1.0), (412.0, 300.0, 2.0), (360.0, 640.0, 1.3)]) {
          testWidgets('kısa yükseklik ${w.toInt()}×${h.toInt()} yazı ${scale}x — $lang/${mode.name}: taşma yok, düğmeler görünür, 25 avatar erişilebilir',
              (t) async {
            t.view.physicalSize = Size(w, h);
            t.view.devicePixelRatio = 1.0;
            addTearDown(t.view.reset);
            await t.pumpWidget(_app(const AvatarPickerSheet(initialAvatarId: null, name: 'Test'), lang: lang, mode: mode, textScale: scale));
            await t.pumpAndSettle();
            expect(t.takeException(), isNull);
            expect(find.byType(FilledButton), findsOneWidget, reason: 'Onayla düğmesi her zaman görünür');
            expect(find.byType(OutlinedButton), findsOneWidget);
            final seen = <String>{};
            for (var i = 0; i < 40 && seen.length < kAvatarIds.length; i++) {
              for (final id in kAvatarIds) {
                if (find.image(AssetImage(avatarAssetPath(id))).evaluate().isNotEmpty) seen.add(id);
              }
              await t.drag(find.byKey(const Key('avatar-picker-scroll')), const Offset(0, -120));
              await t.pumpAndSettle();
            }
            expect(t.takeException(), isNull);
            expect(seen.length, 25);
          });
        }
      }
    }
  });
}
