// T-8 (2026-11-30): hukuki bilgiler ve destek ekranı + merkezi yapılandırma; T-7 taslak çocuk bilgilendirmesi.
import 'dart:io';

import 'package:eko_okur/core/legal_config.dart';
import 'package:eko_okur/core/locale_controller.dart';
import 'package:eko_okur/core/theme.dart';
import 'package:eko_okur/features/auth/legal_texts_draft.dart';
import 'package:eko_okur/features/auth/terms_texts_draft.dart';
import 'package:eko_okur/features/profile/legal_info_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'support/test_l10n.dart';

Widget _app(Widget home, {String lang = 'tr', ThemeMode mode = ThemeMode.light}) => MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: ThemeController(mode)),
        ChangeNotifierProvider.value(value: LocaleController(LocaleController.byCode(lang))),
      ],
      child: Builder(
        builder: (context) => MaterialApp(
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: context.watch<ThemeController>().mode,
          locale: context.watch<LocaleController>().locale,
          supportedLocales: LocaleController.supportedLocales,
          localizationsDelegates: ekoTestLocalizationsDelegates,
          builder: (context, c) => EkoThemeScope(child: c!),
          home: home,
        ),
      ),
    );

const _filled = LegalConfig(
  dataControllerName: 'Test Sorumlu',
  dataControllerAddress: 'Test adres',
  supportEmail: 'destek@ekookur-test.app',
  hostingBaseUrl: 'https://ekookur-test.app',
  legalPagesPublished: true,
);

void main() {
  group('LegalConfig — bilgiler uydurulmaz; güvenli adresler', () {
    test('bugünkü yapılandırma: yalnızca destek e-postası (merkezi kSupportEmail); diğerleri eksik, sayfalar yayımlanmadı', () {
      const c = LegalConfig.current;
      expect(kSupportEmail, 'support@eko-okur.invalid');
      expect(c.supportEmail, kSupportEmail);
      expect(c.supportMailUri().toString(), 'mailto:support@eko-okur.invalid');
      expect([c.dataControllerName, c.dataControllerAddress, c.hostingBaseUrl], everyElement(isNull), reason: 'uydurulmaz');
      expect(c.legalPagesPublished, isFalse);
      expect(c.pageUri('/gizlilik'), isNull);
    });

    test('yer tutucu/geçersiz e-posta ve güvensiz/yer tutucu alan reddedilir; yalnızca izinli yollar', () {
      for (final e in ['[destek e-posta adresi]', 'iletisim@ornek.com', 'a@example.com', 'yanlis', '']) {
        expect(LegalConfig(supportEmail: e).supportMailUri(), isNull, reason: e);
      }
      expect(_filled.supportMailUri().toString(), 'mailto:destek@ekookur-test.app');
      for (final b in ['http://ekookur-test.app', 'https://localhost:5000', 'https://demo-eko-okur.web.app', 'javascript:alert(1)', '[alan]']) {
        expect(LegalConfig(hostingBaseUrl: b, legalPagesPublished: true).pageUri('/gizlilik'), isNull, reason: b);
      }
      expect(_filled.pageUri('/gizlilik').toString(), 'https://ekookur-test.app/gizlilik');
      expect(_filled.pageUri('/baska'), isNull);
      expect(const LegalConfig(hostingBaseUrl: 'https://ekookur-test.app').pageUri('/gizlilik'), isNull, reason: 'yayımlanmadı');
    });
  });

  group('Hukuki bilgiler ekranı', () {
    for (final lang in ['tr', 'en']) {
      for (final mode in [ThemeMode.light, ThemeMode.dark]) {
        testWidgets('eksik bilgiler pasif, destek e-postası etkin; metinler uygulama içinde; dar ekranda taşma yok — $lang/${mode.name}', (tester) async {
          tester.view.physicalSize = const Size(320, 640);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.reset);
          final opened = <Uri>[];
          await tester.pumpWidget(_app(LegalInfoScreen(opener: (u) async {
            opened.add(u);
            return true;
          }), lang: lang, mode: mode));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          final tr = lang == 'tr';
          expect(find.text(tr ? 'Henüz yayımlanmadı' : 'Not yet published'), findsOneWidget);
          expect(find.text(tr ? 'Henüz yürürlükte değil' : 'Not yet in force'), findsOneWidget);
          expect(find.text(tr ? 'Destek iletişim bilgisi henüz yayımlanmadı' : 'Support contact details have not been published yet'),
              findsNothing);
          expect(find.text('support@eko-okur.invalid'), findsOneWidget, reason: 'destek satırı adresi gösterir');
          // Pasif satırlar hiçbir şey açmaz.
          for (final k in ['legal-privacy', 'legal-terms']) {
            await tester.tap(find.byKey(Key(k)));
            await tester.pumpAndSettle();
            expect(find.byKey(const ValueKey('legal-text-sheet')), findsNothing, reason: k);
          }
          expect(opened, isEmpty);
          // Destek satırı yalnızca güvenli mailto bağlantısını açar.
          await tester.ensureVisible(find.byKey(const Key('legal-support')));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const Key('legal-support')));
          await tester.pumpAndSettle();
          expect(opened.map((u) => u.toString()), ['mailto:support@eko-okur.invalid']);
          // İtiraz bilgisi: 30 gün / 7 iş günü, destek henüz yok notu.
          await tester.ensureVisible(find.byKey(const Key('legal-appeal')));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const Key('legal-appeal')));
          await tester.pumpAndSettle();
          final body = tester.widget<Text>(find.byKey(const ValueKey('legal-text-body'))).data!;
          expect(body, contains('30'));
          expect(body, contains('7'));
          expect(body, contains(tr ? 'geri getirilemez' : 'cannot be restored'));
          expect(body, isNot(contains(tr ? 'yayımlandığında' : 'once they are published')));
          expect(body, contains('support@eko-okur.invalid'));
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets('dolu yapılandırma: güvenli harici bağlantı ve mailto açılır; açılamazsa hata mesajı', (tester) async {
      final opened = <Uri>[];
      var ok = true;
      await tester.pumpWidget(_app(LegalInfoScreen(
        config: _filled,
        termsVersion: '2026-12-draft',
        opener: (u) async {
          opened.add(u);
          return ok;
        },
      )));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('legal-privacy')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('legal-support')));
      await tester.pumpAndSettle();
      expect(opened.map((u) => u.toString()), ['https://ekookur-test.app/gizlilik', 'mailto:destek@ekookur-test.app']);
      ok = false;
      await tester.tap(find.byKey(const Key('legal-privacy')));
      await tester.pump();
      expect(find.text('Bağlantı açılamadı. Lütfen daha sonra tekrar dene.'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      // Koşullar yürürlükteyse metin uygulama içinde açılır.
      await tester.tap(find.byKey(const Key('legal-terms')));
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(find.byKey(const ValueKey('legal-text-body'))).data, termsDraftTextTr.trim());
    });

    test('profil > Gizlilik ve Güvenlik grubunda tek giriş; ayrı itiraz paneli/hesap askıya alma YOK', () {
      final src = File('lib/features/profile/profile_screen.dart').readAsStringSync();
      expect("const LegalInfoScreen()".allMatches(src).length, 1);
      final screen = File('lib/features/profile/legal_info_screen.dart').readAsStringSync();
      expect(screen, isNot(contains('Api.call')));
      expect(screen.toLowerCase(), isNot(contains('suspend')));
    });
  });

  group('T-7 — çocuk bilgilendirmesi (TASLAK, etkin değil)', () {
    test('TR/EN metin var, 18 yaş önerisi içerir, hiçbir ekranda kullanılmaz; yaş/veli mekanizması yok', () {
      expect(childNoticeDraftTr, contains('18 yaşından küçüksen bu metinleri velinle birlikte okumanı öneririz.'));
      expect(childNoticeDraftEn, contains('If you are under 18, we recommend reading these texts together with your parent or guardian.'));
      final lib = Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'));
      for (final f in lib) {
        if (f.path.endsWith('legal_texts_draft.dart')) continue;
        final s = f.readAsStringSync();
        expect(s, isNot(contains('childNoticeDraft')), reason: f.path);
        expect(s, isNot(contains('birthDate')), reason: f.path);
        expect(s, isNot(contains('ageBand')), reason: f.path);
      }
    });
  });
}
