// L-Aşama 5 (2026-11-27): KVKK aydınlatma ve açık rıza metinlerinin İngilizce desteği.
import 'dart:io';
import 'dart:math' as math;

import 'package:eko_okur/core/l10n.dart';
import 'package:eko_okur/core/locale_controller.dart';
import 'package:eko_okur/core/theme.dart';
import 'package:eko_okur/features/auth/legal_texts.dart';
import 'package:eko_okur/features/auth/legal_texts_en.dart';
import 'package:eko_okur/features/auth/legal_texts_l10n.dart';
import 'package:eko_okur/features/auth/register_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/test_l10n.dart';

final tr = lookupAppLocalizations(const Locale('tr'));
final en = lookupAppLocalizations(const Locale('en'));

List<String> _paragraphs(String s) => s.trim().split(RegExp(r'\n\s*\n')).map((p) => p.trim()).toList();
List<String> _headings(String s) =>
    RegExp(r'^(\d+)\. ', multiLine: true).allMatches(s).map((m) => m.group(1)!).toList();
int _count(String s, Pattern p) => p.allMatches(s).length;

double _lum(Color c) {
  double ch(double v) => v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
}

double _contrast(Color a, Color b) {
  final la = _lum(a), lb = _lum(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

/// Gerçek uygulamadaki sağlayıcı + MaterialApp bağlantısı (dil ve tema canlı değişir).
Widget _app(Widget home, LocaleController lc, {ThemeMode mode = ThemeMode.light}) => ChangeNotifierProvider.value(
      value: lc,
      child: Builder(
        builder: (context) => MaterialApp(
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: mode,
          locale: context.watch<LocaleController>().locale,
          supportedLocales: LocaleController.supportedLocales,
          localizationsDelegates: ekoTestLocalizationsDelegates,
          builder: (context, c) => EkoThemeScope(child: c!),
          home: home,
        ),
      ),
    );

/// Kayıt ve profil tamamlama ekranındaki ortak onay bölümü; durum (onay kutuları) üst bileşende tutulur.
class _ConsentHarness extends StatefulWidget {
  const _ConsentHarness();
  @override
  State<_ConsentHarness> createState() => _ConsentHarnessState();
}

class _ConsentHarnessState extends State<_ConsentHarness> {
  final username = TextEditingController(text: 'eko_test');
  final displayName = TextEditingController(text: 'Eko Test');
  bool kvkk = false, consent = false;
  @override
  Widget build(BuildContext context) => Scaffold(
        body: SingleChildScrollView(
          child: ProfileConsentFields(
            username: username,
            displayName: displayName,
            kvkkAck: kvkk,
            explicitConsent: consent,
            onKvkk: (v) => setState(() => kvkk = v),
            onConsent: (v) => setState(() => consent = v),
          ),
        ),
      );
}

Future<void> _openLink(WidgetTester t, int index, AppLocalizations l) async {
  final link = find.text(l.consentReadText).at(index);
  await t.ensureVisible(link);
  await t.pumpAndSettle();
  await t.tap(link);
  await t.pumpAndSettle();
}

String _sheetBody(WidgetTester t) => t.widget<Text>(find.byKey(const ValueKey('legal-text-body'))).data!;

void main() {
  setUpAll(() => AppTheme.useGoogleFonts = false);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('Türkçe kaynak metinler değişmedi', () {
    test('legal_texts.dart Git HEAD ile birebir aynı ve onay sürümleri değişmedi', () {
      // Türkçe kaynak metin hiçbir aşamada değişmedi (tüm yedeklerde SHA-256 78f2c405c249…; 2857 karakter).
      final r = Process.runSync('git', ['diff', '--quiet', 'HEAD', '--', 'lib/features/auth/legal_texts.dart']);
      expect(r.exitCode, 0, reason: 'Türkçe hukuki metin dosyası değiştirilmiş');
      expect(File('lib/features/auth/legal_texts.dart').readAsStringSync().replaceAll('\r\n', '\n').length, 2857);
      expect(kvkkNoticeVersion, '2026-11-v1');
      final config = File('../functions/src/config.ts').readAsStringSync();
      expect(config, contains("KVKK_NOTICE_VERSION = '2026-11-v1'"));
      expect(config, contains("EXPLICIT_CONSENT_VERSION = '2026-11-v1'"));
    });
  });

  group('İngilizce çeviri eksiksizliği (yapı eşleşmesi)', () {
    test('aydınlatma metni: paragraf, başlık, madde, yer tutucu ve mevzuat atıfları birebir', () {
      expect(_paragraphs(kvkkNoticeTextEn).length, _paragraphs(kvkkNoticeText).length);
      expect(_headings(kvkkNoticeTextEn), _headings(kvkkNoticeText));
      expect(_headings(kvkkNoticeTextEn), ['1', '2', '3', '4', '5', '6']);
      expect(_count(kvkkNoticeTextEn, '•'), _count(kvkkNoticeText, '•'));
      expect(_count(kvkkNoticeTextEn, RegExp(r'\[[^\]]+\]')), _count(kvkkNoticeText, RegExp(r'\[[^\]]+\]')));
      expect(kvkkNoticeTextEn.split('\n').where((l) => l.trim().isNotEmpty).length,
          kvkkNoticeText.split('\n').where((l) => l.trim().isNotEmpty).length);
      for (final ref in ['6698', '5(2)(c)', '5(2)(ç)', '5(2)(f)', 'Article 9', 'Article 11', 'KVKK', 'Google LLC', 'Firebase']) {
        expect(kvkkNoticeTextEn, contains(ref), reason: ref);
      }
      expect(kvkkNoticeTextEn.contains('GDPR'), isFalse); // KVKK metni GDPR'a dönüştürülmedi
      expect(kvkkNoticeTextEn.trimLeft().startsWith('PRIVACY NOTICE ON THE PROTECTION OF PERSONAL DATA'), isTrue);
    });

    test('açık rıza metni: paragraf düzeni ve kapsam', () {
      expect(_paragraphs(explicitConsentTextEn).length, _paragraphs(explicitConsentText).length);
      expect(explicitConsentTextEn, contains('EXPLICIT CONSENT (OPTIONAL)'));
      expect(explicitConsentTextEn, contains('email address'));
      expect(explicitConsentTextEn, contains('withdraw your consent at any time'));
    });

    test('İngilizce metinde Türkçe kalmadı (KVKK atfındaki (ç) bendi hariç)', () {
      final stripped = '$kvkkNoticeTextEn$explicitConsentTextEn'.replaceAll('5(2)(ç)', '');
      expect(RegExp(r'[çğıöşüÇĞİÖŞÜ]').hasMatch(stripped), isFalse);
    });

    test('dil seçimi: Türkçe → kaynak, İngilizce → çeviri; metinler uygulamaya gömülü (çevrimdışı)', () {
      expect(kvkkNoticeFor(tr), kvkkNoticeText);
      expect(kvkkNoticeFor(en), kvkkNoticeTextEn);
      expect(explicitConsentFor(tr), explicitConsentText);
      expect(explicitConsentFor(en), explicitConsentTextEn);
      expect(kvkkNoticeFor(lookupAppLocalizations(const Locale('en', 'GB'))), kvkkNoticeTextEn);
      final src = File('lib/features/auth/legal_texts_l10n.dart').readAsStringSync();
      expect(src.contains('http'), isFalse);
    });
  });

  group('Kayıt/profil tamamlama formu', () {
    for (final (code, l) in [('tr', tr), ('en', en)]) {
      testWidgets('$code: aydınlatma ve açık rıza bağlantıları metnin TAMAMINI gösterir', (t) async {
        final lc = LocaleController();
        if (code == 'en') await lc.setLanguage(LocaleController.english);
        await t.pumpWidget(_app(const _ConsentHarness(), lc));
        await t.pumpAndSettle();
        await _openLink(t, 0, l);
        expect(find.text(l.legalNoticeTitle), findsWidgets);
        expect(_sheetBody(t), (code == 'en' ? kvkkNoticeTextEn : kvkkNoticeText).trim());
        Navigator.of(t.element(find.byKey(const ValueKey('legal-text-sheet')))).pop();
        await t.pumpAndSettle();
        await _openLink(t, 1, l);
        expect(find.text(l.legalConsentTitle), findsWidgets);
        expect(_sheetBody(t), (code == 'en' ? explicitConsentTextEn : explicitConsentText).trim());
      });
    }

    testWidgets('dil değişince onay kutuları korunur; açık metin yeniden başlatmadan yeni dile geçer', (t) async {
      final lc = LocaleController();
      await t.pumpWidget(_app(const _ConsentHarness(), lc));
      await t.pumpAndSettle();
      await t.tap(find.text(tr.consentKvkkCheckbox));
      await t.tap(find.text(tr.consentExplicitCheckbox)); // Bilgilendirme e-postaları seçeneği
      await t.pumpAndSettle();
      final st = t.state<_ConsentHarnessState>(find.byType(_ConsentHarness));
      expect((st.kvkk, st.consent), (true, true));
      // metin açıkken dil değişir
      await _openLink(t, 0, tr);
      expect(_sheetBody(t), kvkkNoticeText.trim());
      await lc.setLanguage(LocaleController.english);
      await t.pumpAndSettle();
      expect(_sheetBody(t), kvkkNoticeTextEn.trim());
      expect(find.text(en.legalNoticeTitle), findsWidgets);
      Navigator.of(t.element(find.byKey(const ValueKey('legal-text-sheet')))).pop();
      await t.pumpAndSettle();
      // onaylar ve form alanları korundu, etiketler İngilizce
      expect((st.kvkk, st.consent), (true, true));
      expect(find.text(en.consentKvkkCheckbox), findsOneWidget);
      expect(find.text(en.consentExplicitCheckbox), findsOneWidget);
      final boxes = t.widgetList<CheckboxListTile>(find.byType(CheckboxListTile)).map((c) => c.value).toList();
      expect(boxes, [true, true]);
      expect(st.username.text, 'eko_test');
      // geri Türkçe
      await lc.setLanguage(LocaleController.turkish);
      await t.pumpAndSettle();
      expect((st.kvkk, st.consent), (true, true));
      expect(find.text(tr.consentExplicitCheckbox), findsOneWidget);
    });
  });

  group('Görünüm: kaydırma ve tema', () {
    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      for (final code in ['tr', 'en']) {
        testWidgets('${mode.name}/$code: 320 px + yazı 1.3× uzun metin kaydırılır, okunur, taşma yok', (t) async {
          t.view.physicalSize = const Size(320, 568);
          t.view.devicePixelRatio = 1;
          addTearDown(t.view.reset);
          final lc = LocaleController();
          if (code == 'en') await lc.setLanguage(LocaleController.english);
          final l = code == 'en' ? en : tr;
          await t.pumpWidget(MediaQuery(
            data: const MediaQueryData(size: Size(320, 568), textScaler: TextScaler.linear(1.3)),
            child: _app(const _ConsentHarness(), lc, mode: mode),
          ));
          await t.pumpAndSettle();
          await _openLink(t, 0, l);
          final sheet = find.byKey(const ValueKey('legal-text-sheet'));
          final pos = t.state<ScrollableState>(find.descendant(of: sheet, matching: find.byType(Scrollable))).position;
          expect(pos.maxScrollExtent, greaterThan(0), reason: 'metin ekrandan uzun olmalı');
          // DraggableScrollableSheet: ilk sürükleme sayfayı büyütür, sonrakiler metni kaydırır.
          for (var i = 0; i < 3; i++) {
            await t.drag(sheet, const Offset(0, -600));
            await t.pumpAndSettle();
          }
          expect(pos.pixels, greaterThan(0));
          // gövde metni yüzeyle okunur kontrastta (tema paleti)
          final p = mode == ThemeMode.dark ? EkoPalette.dark : EkoPalette.light;
          final style = DefaultTextStyle.of(t.element(find.byKey(const ValueKey('legal-text-body')))).style;
          final color = t.widget<Text>(find.byKey(const ValueKey('legal-text-body'))).style?.color ?? style.color!;
          expect(_contrast(color, p.surface), greaterThanOrEqualTo(4.5));
          expect(t.takeException(), isNull);
        });
      }
    }
  });

  test('profil ekranı bağlantıları seçili dile göre metin fonksiyonlarını kullanır', () {
    final src = File('lib/features/profile/profile_screen.dart').readAsStringSync();
    expect(src, contains('showText(context, (l) => l.legalNoticeTitle, kvkkNoticeFor)'));
    expect(src, contains('showText(context, (l) => l.legalConsentTitle, explicitConsentFor)'));
    expect(src.contains('kvkkNoticeText)'), isFalse);
    // açık rıza anahtarı (Bilgilendirme e-postaları) aynı sunucu çağrısını kullanır; 2026-11-27'den beri
    // kararın verildiği andaki metin dilini de gönderir (bkz. consent_language_deleted_user_test.dart).
    expect(src, contains("Api.call('updateConsent', {"));
    expect(src, contains("'explicitConsent': v,"));
    expect(src, contains("'explicitConsentLanguage': legalTextLanguage(l10n),"));
  });
}
