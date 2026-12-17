// T-1 / T-2 (2026-11-30): kullanım koşulları kabul altyapısı (YÜRÜRLÜKTE DEĞİL) ve istemci sürüm aynası.
import 'dart:io';

import 'package:eko_okur/core/locale_controller.dart';
import 'package:eko_okur/core/theme.dart';
import 'package:eko_okur/features/auth/complete_profile_screen.dart';
import 'package:eko_okur/features/auth/legal_versions.dart';
import 'package:eko_okur/features/auth/register_screen.dart';
import 'package:eko_okur/features/auth/terms_texts_draft.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'support/test_l10n.dart';

Widget _app(Widget home, {String lang = 'tr', ThemeMode mode = ThemeMode.light}) {
  return MultiProvider(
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
}

String _read(String p) => File(p).readAsStringSync().replaceAll('\r\n', '\n');

void main() {
  group('T-1 — koşullar YÜRÜRLÜKTE DEĞİL (canlı davranış değişmedi)', () {
    test('istemci ve sunucu: koşul sürümü yok; aydınlatma/açık rıza 2026-11-v1', () {
      expect(activeTermsVersion, isNull);
      expect(activeKvkkNoticeVersion, '2026-11-v1');
      expect(activeExplicitConsentVersion, '2026-11-v1');
      final server = _read('../functions/src/lib/legalVersions.ts');
      expect(server, contains('  terms: null,\n'));
      expect(server, contains("export const TERMS_DRAFT_VERSION = '$termsDraftVersion';"));
      final config = _read('../functions/src/config.ts');
      expect(config, contains("KVKK_NOTICE_VERSION = '$activeKvkkNoticeVersion'"));
      expect(config, contains("EXPLICIT_CONSENT_VERSION = '$activeExplicitConsentVersion'"));
    });

    testWidgets('varsayılan kayıt ve profil tamamlama ekranında koşul kutusu YOK', (tester) async {
      for (final screen in const <Widget>[RegisterScreen(), CompleteProfileScreen()]) {
        await tester.pumpWidget(_app(screen));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('terms-checkbox')), findsNothing);
        expect(find.byType(CheckboxListTile), findsNWidgets(2), reason: 'aydınlatma + açık rıza (mevcut akış)');
      }
    });

    test('kayıt isteği: aydınlatma sürümü gönderilir; koşul alanları yalnızca yürürlükteyse ve işaretliyse', () {
      final src = _read('lib/features/auth/register_screen.dart');
      expect(src, contains("'kvkkNoticeVersion': activeKvkkNoticeVersion,"));
      expect(src, contains('if (termsVersion != null && termsAccepted) ...{'));
    });
  });

  group('T-1 — koşullar yürürlükteyken (enjekte edilen sürüm; yalnızca test)', () {
    for (final lang in ['tr', 'en']) {
      for (final mode in [ThemeMode.light, ThemeMode.dark]) {
        testWidgets('ayrı, işaretsiz, zorunlu kutu; metin tam okunur; küçük ekranda taşma yok — $lang/${mode.name}', (tester) async {
          tester.view.physicalSize = const Size(320, 568);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.reset);
          await tester.pumpWidget(_app(const RegisterScreen(termsVersion: termsDraftVersion), lang: lang, mode: mode));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: '320×568 taşma yok');
          // Etkileşim için aynı genişlikte uzun ekran (ListView tüm öğeleri kursun).
          tester.view.physicalSize = const Size(320, 3200);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          final boxes = tester.widgetList<CheckboxListTile>(find.byType(CheckboxListTile)).toList();
          expect(boxes.length, 3, reason: 'koşullar, aydınlatma, açık rıza AYRI kutular');
          expect(boxes.every((b) => b.value == false), isTrue, reason: 'hiçbiri varsayılan işaretli değil');

          // Koşul işaretlenmeden gönderim → koşul uyarısı (form alanları doldurulur).
          final fields = find.byType(TextFormField);
          await tester.enterText(fields.at(0), 'a@b.co');
          await tester.enterText(fields.at(1), 'Test1234!');
          await tester.enterText(fields.at(2), 'Test1234!');
          await tester.enterText(fields.at(3), 'test_user');
          await tester.enterText(fields.at(4), 'Test Kullanıcı');
          final submit = find.byType(FilledButton).last;
          await tester.ensureVisible(submit);
          await tester.tap(submit);
          await tester.pump();
          expect(find.text(lang == 'tr' ? 'Devam etmek için kullanım koşullarını kabul etmelisin.' : 'You must accept the Terms of Use to continue.'),
              findsOneWidget);

          // Metnin tamamı uygulama içinde (çevrimdışı) açılır.
          await tester.pump(const Duration(seconds: 5));
          await tester.ensureVisible(find.byKey(const ValueKey('terms-read-link')));
          await tester.tap(find.byKey(const ValueKey('terms-read-link')));
          await tester.pumpAndSettle();
          final body = tester.widget<Text>(find.byKey(const ValueKey('legal-text-body'))).data!;
          expect(body, (lang == 'tr' ? termsDraftTextTr : termsDraftTextEn).trim());
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets('profil tamamlama ekranı da aynı kutuyu gösterir', (tester) async {
      await tester.pumpWidget(_app(const CompleteProfileScreen(termsVersion: termsDraftVersion)));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('terms-checkbox')), findsOneWidget);
      expect(find.byType(CheckboxListTile), findsNWidgets(3));
    });
  });

  group('T-1 — gömülü metin kaynakla birebir', () {
    test('terms_texts_draft.dart = docs/legal/terms/*.txt (üretilmiş dosya elle değiştirilmedi)', () {
      expect(termsDraftTextTr.trim(), _read('../docs/legal/terms/kullanim-kosullari.tr.txt').trim());
      expect(termsDraftTextEn.trim(), _read('../docs/legal/terms/kullanim-kosullari.en.txt').trim());
    });

    test('koşullar XP/kitap/hesap iadesi VAAT ETMEZ (T-5 iptal)', () {
      for (final t in [termsDraftTextTr, termsDraftTextEn]) {
        expect(t, isNot(contains('XP iade edilir')));
        expect(t, isNot(contains('XP will be refunded')));
      }
      expect(termsDraftTextTr, contains('Silinmiş bir hesap itiraz sonucunda da geri getirilemez.'));
    });
  });

  group('T-2 — yeniden bilgilendirme kuralı (sunucudaki legalStatus ile aynı)', () {
    const v1 = {'kvkkNoticeVersion': '2026-11-v1', 'explicitConsent': true, 'explicitConsentVersion': '2026-11-v1'};

    test('bugün tüm hesaplar güncel: bekleyen işlem yok', () {
      expect(legalPendingFor(v1).isEmpty, isTrue);
      expect(legalPendingFor({...v1, 'explicitConsent': false}).isEmpty, isTrue);
    });

    test('yeni sürümler: aydınlatma/koşul zorunlu; açık rıza yalnızca vermiş olana isteğe bağlı', () {
      final p = legalPendingFor(v1, noticeVersion: 'v2', consentVersion: 'v2', termsVersion: 't1');
      expect([p.noticeUpdate, p.termsUpdate, p.consentReview, p.hasRequired], [true, true, true, true]);
      final q = legalPendingFor({...v1, 'explicitConsent': false}, consentVersion: 'v2');
      expect(q.consentReview, isFalse);
      expect(q.isEmpty, isTrue);
      expect(legalPendingFor(null).noticeUpdate, isTrue);
    });
  });
}
