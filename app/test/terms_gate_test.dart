// K4 (2026-12-03): zorunlu kullanım koşulu kabulü kapısı. Koşullar bugün YÜRÜRLÜKTE DEĞİL → kapı etkisiz; engelleyici
// davranış YALNIZCA test yapılandırmasıyla (requiredSeq/termsVersion parametreleri) doğrulanır.
import 'package:eko_okur/core/api.dart';
import 'package:eko_okur/core/locale_controller.dart';
import 'package:eko_okur/core/theme.dart';
import 'package:eko_okur/features/auth/legal_update_screen.dart';
import 'package:eko_okur/features/auth/legal_versions.dart';
import 'package:eko_okur/features/auth/terms_gate.dart';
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

const _home = Scaffold(body: Text('ANA EKRAN', key: Key('home')));

TermsGate _gate({
  Map<String, dynamic>? consents,
  int? requiredSeq = 1,
  String? termsVersion = 'test-t1',
  LegalCall? call,
  String uid = 'u1',
  Future<void> Function()? onSignOut,
  Future<void> Function(BuildContext)? onDelete,
  UpcomingTerms? upcoming,
}) =>
    TermsGate(
      uid: uid,
      consents: consents,
      requiredSeq: requiredSeq,
      termsVersion: termsVersion,
      call: call ?? (n, d) async => {'ok': true},
      onSignOut: onSignOut,
      onDeleteAccount: onDelete,
      legalInfoBuilder: (_) => Scaffold(appBar: AppBar(), body: const Text('HUKUKİ BİLGİ', key: Key('legal-info-page'))),
      consentBuilder: (_) => Scaffold(appBar: AppBar(), body: const Text('RIZA', key: Key('consent-page'))),
      upcoming: upcoming,
      child: _home,
    );

Future<void> _tap(WidgetTester t, String key) async {
  final f = find.byKey(Key(key));
  if (f.evaluate().isEmpty) await t.scrollUntilVisible(f, 120, scrollable: find.byType(Scrollable).last);
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(find.byKey(Key(key)));
  await t.pumpAndSettle();
}

void main() {
  setUpAll(() => AppTheme.useGoogleFonts = false);

  group('bugünkü yapılandırma (koşullar yürürlükte değil)', () {
    test('eşik/sıra/duyuru null; kapı hiçbir kullanıcıyı engellemez', () {
      expect(requiredTermsSeq, isNull);
      expect(activeTermsSeq, isNull);
      expect(upcomingTerms, isNull);
      expect(TermsGate.blocks(consents: const {}, requiredSeq: requiredTermsSeq, termsVersion: activeTermsVersion), isFalse);
      expect(legalPendingFor(const {'kvkkNoticeVersion': '2026-11-v1'}).termsUpdate, isFalse);
    });

    testWidgets('varsayılan kapı çocuğu aynen gösterir', (t) async {
      await t.pumpWidget(_app(const TermsGate(uid: 'u1', consents: {}, child: _home)));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('home')), findsOneWidget);
      expect(find.byKey(const Key('terms-gate-accept')), findsNothing);
    });
  });

  group('sürüm modeli (sıra numarası)', () {
    test('esaslı olmayan sürüm yeniden kabul istemez; esaslı sürüm ister; metin sayı kabul edilmez', () {
      expect(termsAcceptedFor({'termsSeq': 1}, 1), isTrue);
      expect(termsAcceptedFor({'termsSeq': 1}, 3), isFalse);
      expect(termsAcceptedFor({'termsSeq': 10}, 3), isTrue);
      expect(termsAcceptedFor({'termsSeq': '5'}, 1), isFalse);
      expect(termsAcceptedFor({'termsVersion': 't1'}, 1), isFalse);
      expect(legalPendingFor({'kvkkNoticeVersion': '2026-11-v1', 'termsSeq': 1}, termsVersion: 't2', requiredSeq: 1).termsUpdate, isFalse);
      expect(legalPendingFor({'kvkkNoticeVersion': '2026-11-v1', 'termsSeq': 1}, termsVersion: 't3', requiredSeq: 3).termsUpdate, isTrue);
    });
  });

  group('engelleyici kapı (yalnızca test yapılandırması)', () {
    testWidgets('kabul edilmemiş: ana ekran YOK; kutu işaretsiz; işaretlenmeden devam edilemez', (t) async {
      await t.pumpWidget(_app(_gate(consents: const {})));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('home')), findsNothing);
      expect(find.byKey(const Key('terms-gate-accept')), findsOneWidget);
      expect(find.byKey(const Key('legal-update-later')), findsNothing, reason: '"Daha sonra" yok');
      final box = t.widget<CheckboxListTile>(find.byType(CheckboxListTile).first);
      expect(box.value, isFalse);
      expect(t.widget<FilledButton>(find.byKey(const Key('legal-update-submit'))).onPressed, isNull);
    });

    testWidgets('geri tuşu kapıyı atlatamaz', (t) async {
      await t.pumpWidget(_app(_gate(consents: const {})));
      await t.pumpAndSettle();
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.byKey(const Key('terms-gate-accept')), findsOneWidget);
      expect(find.byKey(const Key('home')), findsNothing);
    });

    testWidgets('"Şimdi değil" → temel haklar: metinler, rıza, çıkış, silme, kabule dönüş', (t) async {
      var signedOut = 0;
      var deleted = 0;
      await t.pumpWidget(_app(_gate(
        consents: const {},
        onSignOut: () async => signedOut++,
        onDelete: (_) async => deleted++,
      )));
      await t.pumpAndSettle();
      await _tap(t, 'terms-gate-not-now');
      expect(find.byKey(const Key('rights-intro')), findsOneWidget);
      await _tap(t, 'rights-legal-info');
      expect(find.byKey(const Key('legal-info-page')), findsOneWidget);
      t.state<NavigatorState>(find.byType(Navigator).last).pop();
      await t.pumpAndSettle();
      await _tap(t, 'rights-consent');
      expect(find.byKey(const Key('consent-page')), findsOneWidget);
      t.state<NavigatorState>(find.byType(Navigator).last).pop();
      await t.pumpAndSettle();
      await _tap(t, 'rights-sign-out');
      await _tap(t, 'rights-delete');
      expect(signedOut, 1);
      expect(deleted, 1);
      expect(find.byKey(const Key('home')), findsNothing);
      await _tap(t, 'rights-accept');
      expect(find.byKey(const Key('terms-gate-accept')), findsOneWidget);
    });

    testWidgets('kabul: yalnızca sunucu kaydı kapıyı açar; çevrimdışı ve eski sürüm mesajları', (t) async {
      final calls = <String>[];
      var mode = 'network';
      Future<Map<String, dynamic>> call(String n, Map<String, dynamic> d) async {
        if (mode == 'network') throw AppException('ağ', code: 'network');
        if (mode == 'outdated') {
          throw AppException('eski', code: 'failed-precondition', details: {'reason': 'legalVersionOutdated'});
        }
        calls.add('$n:${d['document']}:${d['version']}');
        return {'ok': true};
      }

      Widget gate(Map<String, dynamic> c) => _gate(consents: c, call: call);
      await t.pumpWidget(_app(gate(const {})));
      await t.pumpAndSettle();
      await t.tap(find.byType(CheckboxListTile).first);
      await t.pump();
      await _tap(t, 'legal-update-submit');
      expect(find.textContaining('internet'), findsOneWidget, reason: 'çevrimdışı mesajı');
      expect(find.byKey(const Key('home')), findsNothing, reason: 'çevrimdışı kabul geçerli sayılmaz');
      await t.pump(const Duration(seconds: 5));
      mode = 'outdated';
      await _tap(t, 'legal-update-submit');
      expect(find.textContaining('bu sürümü güncel değil'), findsOneWidget, reason: 'eski uygulama sürümü');
      await t.pump(const Duration(seconds: 5));
      mode = 'ok';
      await _tap(t, 'legal-update-submit');
      expect(calls, ['acknowledgeLegalUpdate:terms:test-t1']);
      expect(find.byKey(const Key('home')), findsNothing, reason: 'profil akışı güncellenmeden açılmaz');
      // Sunucu kaydı profil akışına yansıdı:
      await t.pumpWidget(_app(gate(const {'termsSeq': 1})));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('home')), findsOneWidget);
    });

    testWidgets('hesap değiştirme: kapı oturumun profilinden yeniden hesaplanır', (t) async {
      await t.pumpWidget(_app(_gate(uid: 'kabul-etmis', consents: const {'termsSeq': 1})));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('home')), findsOneWidget);
      await t.pumpWidget(_app(_gate(uid: 'kabul-etmemis', consents: const {})));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('home')), findsNothing);
      expect(find.byKey(const Key('terms-gate-accept')), findsOneWidget);
    });

    testWidgets('esaslı değişikliğin önceden bildirimi erişimi kısıtlamaz', (t) async {
      await t.pumpWidget(_app(_gate(
        consents: const {'termsSeq': 1},
        upcoming: const UpcomingTerms(version: 'test-t2', seq: 2, effectiveDate: '2027-02-01', material: true),
      )));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('home')), findsOneWidget);
      expect(find.textContaining('2027-02-01'), findsOneWidget);
    });

    for (final lang in ['tr', 'en']) {
      for (final mode in [ThemeMode.light, ThemeMode.dark]) {
        testWidgets('dar ekran + büyük yazı (2.0×) taşma yok — $lang/${mode.name}', (t) async {
          t.view.physicalSize = const Size(320, 568);
          t.view.devicePixelRatio = 1.0;
          addTearDown(t.view.reset);
          await t.pumpWidget(_app(_gate(consents: const {}), lang: lang, mode: mode, textScale: 2));
          await t.pumpAndSettle();
          expect(t.takeException(), isNull);
          expect(find.text(lang == 'tr' ? 'Kullanım koşulları güncellendi' : 'The terms of use have been updated'), findsOneWidget);
          await _tap(t, 'terms-gate-not-now');
          expect(t.takeException(), isNull);
          expect(find.text(lang == 'tr' ? 'Temel haklar' : 'Your basic rights'), findsOneWidget);
        });
      }
    }
  });
}
