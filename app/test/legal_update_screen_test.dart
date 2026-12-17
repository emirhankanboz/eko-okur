// T-2 (2026-11-30): yeniden bilgilendirme ekranı — YALNIZCA test yapılandırmasında farklı sürüm senaryolarıyla.
import 'dart:io';

import 'package:eko_okur/core/locale_controller.dart';
import 'package:eko_okur/core/theme.dart';
import 'package:eko_okur/features/auth/legal_update_screen.dart';
import 'package:eko_okur/features/auth/legal_versions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'support/test_l10n.dart';

Widget _app(Widget home, {String lang = 'tr', ThemeMode mode = ThemeMode.light, double textScale = 1}) => MultiProvider(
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
          builder: (context, c) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
            child: EkoThemeScope(child: c!),
          ),
          home: home,
        ),
      ),
    );

/// Varsayımsal yeni sürümler (YALNIZCA test).
const _v2 = '2027-01-v2';
const _t1 = '2027-01-t1';
const _consentsV1 = {'kvkkNoticeVersion': '2026-11-v1', 'explicitConsent': true, 'explicitConsentVersion': '2026-11-v1'};

LegalUpdateScreen _screen(LegalPending p, List<(String, Map<String, dynamic>)> calls, {bool Function(String)? fail}) =>
    LegalUpdateScreen(
      pending: p,
      noticeVersion: _v2,
      termsVersion: _t1,
      consentVersion: _v2,
      call: (name, data) async {
        if (fail != null && fail(name)) throw Exception('ağ hatası');
        calls.add((name, data));
        return {'ok': true};
      },
    );

Future<void> _tapKey(WidgetTester t, String key) async {
  await t.ensureVisible(find.byKey(Key(key)));
  await t.pumpAndSettle();
  await t.tap(find.byKey(Key(key)));
  await t.pumpAndSettle();
}

Future<void> _check(WidgetTester t, String section) async {
  final box = find.descendant(of: find.byKey(Key(section)), matching: find.byType(Checkbox));
  await t.ensureVisible(box);
  await t.pumpAndSettle();
  await t.tap(box);
  await t.pumpAndSettle();
}

void main() {
  test('bugün: anahtar KAPALI, hiçbir kullanıcıda bekleyen işlem yok (ekran kendiliğinden gösterilmez)', () {
    expect(legalUpdatePromptEnabled, isFalse);
    expect(legalPendingFor(_consentsV1).isEmpty, isTrue);
    final shell = File('lib/features/shell/home_shell.dart').readAsStringSync();
    expect(shell, contains('LegalUpdateGate(child: IndexedStack(index: _index, children: pages))'));
  });

  testWidgets('kapalı geçit çocuğu aynen döndürür (oturum/sağlayıcı okumaz)', (t) async {
    await t.pumpWidget(const MaterialApp(home: LegalUpdateGate(child: Text('ana'))));
    expect(find.text('ana'), findsOneWidget);
  });

  group('senaryolar', () {
    testWidgets('yalnızca değişen belgeler: aydınlatma değişti, koşul/rıza değişmedi', (t) async {
      final calls = <(String, Map<String, dynamic>)>[];
      final p = legalPendingFor({..._consentsV1, 'explicitConsent': false}, noticeVersion: _v2, consentVersion: _v2);
      await t.pumpWidget(_app(_screen(p, calls)));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('legal-update-notice')), findsOneWidget);
      expect(find.byKey(const Key('legal-update-terms')), findsNothing);
      expect(find.byKey(const Key('legal-update-consent')), findsNothing, reason: 'rıza vermemiş kullanıcıya sorulmaz');
    });

    testWidgets('kutular işaretsiz; zorunlular işaretlenmeden devam edilemez; isteğe bağlı rıza zorunlu değil', (t) async {
      t.view.physicalSize = const Size(800, 2400);
      t.view.devicePixelRatio = 1.0;
      addTearDown(t.view.reset);
      final calls = <(String, Map<String, dynamic>)>[];
      final p = legalPendingFor(_consentsV1, noticeVersion: _v2, consentVersion: _v2, termsVersion: _t1);
      await t.pumpWidget(_app(_screen(p, calls)));
      await t.pumpAndSettle();
      final boxes = t.widgetList<CheckboxListTile>(find.byType(CheckboxListTile)).toList();
      expect(boxes.length, 3);
      expect(boxes.every((b) => b.value == false), isTrue);
      FilledButton btn() => t.widget<FilledButton>(find.byKey(const Key('legal-update-submit')));
      expect(btn().onPressed, isNull);
      await _check(t, 'legal-update-notice');
      expect(btn().onPressed, isNull, reason: 'koşullar da zorunlu');
      await _check(t, 'legal-update-terms');
      expect(btn().onPressed, isNotNull, reason: 'açık rıza işaretsiz olsa da devam edilebilir');
      await _tapKey(t, 'legal-update-submit');
      expect(calls.map((c) => c.$1), ['acknowledgeLegalUpdate', 'acknowledgeLegalUpdate'], reason: 'rıza işaretsiz → updateConsent YOK');
      expect(calls[0].$2, {'document': 'kvkkNotice', 'version': _v2, 'language': 'tr'});
      expect(calls[1].$2, {'document': 'terms', 'version': _t1, 'language': 'tr'});
    });

    testWidgets('isteğe bağlı rıza işaretlenirse ayrı çağrıyla verilir (dil kaydedilir)', (t) async {
      final calls = <(String, Map<String, dynamic>)>[];
      final p = legalPendingFor(_consentsV1, consentVersion: _v2);
      await t.pumpWidget(_app(_screen(p, calls), lang: 'en'));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('legal-update-notice')), findsNothing);
      await _check(t, 'legal-update-consent');
      await _tapKey(t, 'legal-update-submit');
      expect(calls.single.$1, 'updateConsent');
      expect(calls.single.$2, {'explicitConsent': true, 'explicitConsentLanguage': 'en'});
    });

    testWidgets('ağ hatası: kayıt yok sayılmaz, tekrar denemede başarılı adım YENİDEN gönderilmez', (t) async {
      final calls = <(String, Map<String, dynamic>)>[];
      var failTerms = true;
      final p = legalPendingFor(_consentsV1, noticeVersion: _v2, termsVersion: _t1);
      await t.pumpWidget(_app(_screen(p, calls, fail: (n) => failTerms && calls.isNotEmpty)));
      await t.pumpAndSettle();
      await _check(t, 'legal-update-notice');
      await _check(t, 'legal-update-terms');
      await _tapKey(t, 'legal-update-submit');
      expect(find.textContaining('Kaydedilemedi'), findsOneWidget);
      expect(calls.length, 1, reason: 'yalnızca aydınlatma kaydedildi');
      expect(find.byKey(const Key('legal-update-submit')), findsOneWidget, reason: 'ekran açık, yeniden denenebilir');
      await t.pump(const Duration(seconds: 5));
      failTerms = false;
      await _tapKey(t, 'legal-update-submit');
      expect(calls.map((c) => c.$2['document']), ['kvkkNotice', 'terms'], reason: 'aydınlatma ikinci kez gönderilmedi');
    });

    testWidgets('"Daha sonra" hiçbir kayıt yapmadan kapatır (zorunlu engel yok)', (t) async {
      final calls = <(String, Map<String, dynamic>)>[];
      final p = legalPendingFor(_consentsV1, noticeVersion: _v2);
      bool? result;
      await t.pumpWidget(_app(Builder(
        builder: (c) => TextButton(
          onPressed: () async => result = await Navigator.of(c).push<bool>(MaterialPageRoute(builder: (_) => _screen(p, calls))),
          child: const Text('aç'),
        ),
      )));
      await t.tap(find.text('aç'));
      await t.pumpAndSettle();
      await _tapKey(t, 'legal-update-later');
      expect(result, isFalse);
      expect(calls, isEmpty);
    });
  });

  for (final lang in ['tr', 'en']) {
    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      testWidgets('küçük ekran + büyük yazı (2.0×) taşma yok — $lang/${mode.name}', (t) async {
        t.view.physicalSize = const Size(320, 568);
        t.view.devicePixelRatio = 1.0;
        addTearDown(t.view.reset);
        final p = legalPendingFor(_consentsV1, noticeVersion: _v2, consentVersion: _v2, termsVersion: _t1);
        await t.pumpWidget(_app(_screen(p, []), lang: lang, mode: mode, textScale: 2.0));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        await t.scrollUntilVisible(find.byKey(const Key('legal-update-later')), 200, scrollable: find.byType(Scrollable).first);
        expect(t.takeException(), isNull);
        // Metin uygulama içinde (çevrimdışı) açılır.
        await t.scrollUntilVisible(find.byKey(const Key('legal-update-notice')), -200, scrollable: find.byType(Scrollable).first);
        final read = find.descendant(of: find.byKey(const Key('legal-update-notice')), matching: find.byType(TextButton));
        await t.ensureVisible(read);
        await t.pumpAndSettle();
        await t.tap(read);
        await t.pumpAndSettle();
        expect(find.byKey(const ValueKey('legal-text-body')), findsOneWidget);
      });
    }
  }
}
