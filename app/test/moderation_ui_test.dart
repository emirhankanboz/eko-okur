// Yayın öncesi moderasyon arayüzü (2026-11-28): uygunsuz ad doğrulaması, şikâyet, engelleme, engellenenler ekranı.
import 'dart:io';

import 'package:eko_okur/core/api.dart';
import 'package:eko_okur/core/locale_controller.dart';
import 'package:eko_okur/core/name_filter.dart';
import 'package:eko_okur/core/theme.dart';
import 'package:eko_okur/features/social/blocked_users_screen.dart';
import 'package:eko_okur/features/social/leaderboard_screen.dart';
import 'package:eko_okur/features/social/user_actions.dart';
import 'package:eko_okur/l10n/app_localizations.dart';
import 'package:eko_okur/l10n/app_localizations_en.dart';
import 'package:eko_okur/l10n/app_localizations_tr.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/test_l10n.dart';

final AppLocalizations _tr = AppLocalizationsTr();
final AppLocalizations _en = AppLocalizationsEn();

Widget _app(Widget home, {String lang = 'tr', ThemeMode mode = ThemeMode.light}) => MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: ThemeController(mode)),
        ChangeNotifierProvider.value(value: LocaleController(LocaleController.byCode(lang))),
      ],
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

/// Butona basınca kullanıcı işlemleri sayfasını açan basit ekran.
Widget _opener() => Scaffold(
      body: Builder(
        builder: (context) => Center(
          child: TextButton(
            onPressed: () => showUserActions(context, uid: 'u2', username: 'ayse', displayName: 'Ayşe Y', avatarId: null),
            child: const Text('aç'),
          ),
        ),
      ),
    );

void main() {
  setUpAll(() => AppTheme.useGoogleFonts = false);
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => Api.debugCallOverride = null);

  group('Uygunsuz ad doğrulaması (form)', () {
    test('kullanıcı adı ve görünen ad: uygunsuz → yerelleştirilmiş mesaj (TR/EN); normal adlar geçer', () {
      expect(Validators.username('ali_sik', l10n: _tr), _tr.srvErrUsernameInappropriate);
      expect(Validators.username('or0spu', l10n: _en), _en.srvErrUsernameInappropriate);
      expect(Validators.displayName('S1kt1r Git', 'Görünen ad', l10n: _tr), _tr.srvErrDisplayNameInappropriate);
      expect(Validators.displayName('F.U.C.K', 'Display name', l10n: _en), _en.srvErrDisplayNameInappropriate);
      for (final ok in ['isik_kaya', 'eko_okur1', 'hancock', 'kamil']) {
        expect(Validators.username(ok, l10n: _tr), isNull, reason: ok);
      }
      for (final ok in ['Işık Kamil', 'Ayşe Yılmaz', 'Dickens Okur', 'Yoshitaka']) {
        expect(Validators.displayName(ok, 'Görünen ad', l10n: _tr), isNull, reason: ok);
      }
      // Biçim/uzunluk kuralları aynen
      expect(Validators.username('ab', l10n: _tr), _tr.validationUsernameFormat);
      expect(Validators.displayName('A', 'Görünen ad', l10n: _tr), isNotNull);
    });

    test('profil düzenlemede DEĞİŞMEYEN mevcut ad engellenmez (mevcut hesaplara otomatik işlem yok)', () {
      expect(Validators.username('salak', l10n: _tr, current: 'salak'), isNull);
      expect(Validators.displayName('salak', 'Görünen ad', l10n: _tr, current: 'salak'), isNull);
      expect(Validators.displayName('salak', 'Görünen ad', l10n: _tr, current: 'Ali'), _tr.srvErrDisplayNameInappropriate);
    });

    test('Dart filtresi sunucudakiyle aynı listeleri kullanır', () {
      final ts = File('../functions/src/lib/nameFilter.ts').readAsStringSync();
      List<String> list(String s, String decl) {
        final i = s.indexOf(decl);
        final body = s.substring(s.indexOf('= [', i) + 3, s.indexOf('];', i));
        return RegExp(r"'([^']+)'").allMatches(body).map((m) => m[1]!).toList();
      }

      expect(nameFilterSubstringTerms, list(ts, 'export const SUBSTRING_TERMS'));
      expect(nameFilterTokenTerms, list(ts, 'export const TOKEN_TERMS'));
    });
  });

  group('Şikâyet ve engelleme', () {
    for (final (lang, l) in [('tr', _tr), ('en', _en)]) {
      testWidgets('$lang: işlem sayfası → şikâyet (neden + açıklama) doğru veriyle gönderilir', (tester) async {
        final calls = <(String, Map<String, dynamic>)>[];
        Api.debugCallOverride = (name, data) async {
          calls.add((name, data));
          return {'status': 'reported'};
        };
        await tester.pumpWidget(_app(_opener(), lang: lang));
        await tester.tap(find.text('aç'));
        await tester.pumpAndSettle();
        expect(find.text('@ayse'), findsOneWidget);
        await tester.tap(find.byKey(const Key('user-action-report')));
        await tester.pumpAndSettle();
        expect(find.text(l.reportTitle), findsOneWidget);
        expect(find.text(l.reportPrivacyNote), findsOneWidget);
        await tester.tap(find.byKey(const Key('report-reason-harassment')));
        await tester.enterText(find.byType(TextField), '  kaba mesajlar  ');
        await tester.tap(find.byKey(const Key('report-send')));
        await tester.pumpAndSettle();
        expect(calls.single.$1, 'reportUser');
        expect(calls.single.$2, {'uid': 'u2', 'reason': 'harassment', 'note': 'kaba mesajlar'});
        expect(find.text(l.reportSent), findsOneWidget);
      });
    }

    testWidgets('tekrar eden şikâyet ve sunucu sınırı: anlaşılır, yerelleştirilmiş mesaj', (tester) async {
      Api.debugCallOverride = (name, data) async => {'status': 'alreadyReported'};
      await tester.pumpWidget(_app(_opener()));
      await tester.tap(find.text('aç'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('user-action-report')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('report-send')));
      await tester.pumpAndSettle();
      expect(find.text(_tr.reportAlready), findsOneWidget);

      Api.debugCallOverride = (name, data) async =>
          throw AppException('x', code: 'resource-exhausted', details: {'reason': 'reportLimit'});
      await tester.pumpWidget(_app(_opener(), lang: 'en'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('aç'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('user-action-report')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('report-send')));
      await tester.pumpAndSettle();
      expect(find.text(_en.srvErrReportLimit), findsOneWidget);
      expect(find.byKey(const Key('report-send')), findsOneWidget, reason: 'hata sonrası pencere açık kalır, tekrar denenebilir');
    });

    testWidgets('engelleme: onay penceresi; vazgeçilirse istek yok; onaylanınca blockUser', (tester) async {
      final calls = <String>[];
      Api.debugCallOverride = (name, data) async {
        calls.add('$name:${data['uid']}');
        return {'blocked': true};
      };
      await tester.pumpWidget(_app(_opener()));
      await tester.tap(find.text('aç'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('user-action-block')));
      await tester.pumpAndSettle();
      expect(find.text(_tr.blockConfirmTitle('@ayse')), findsOneWidget);
      expect(find.text(_tr.blockConfirmBody), findsOneWidget);
      await tester.tap(find.text(_tr.commonCancel));
      await tester.pumpAndSettle();
      expect(calls, isEmpty);
      await tester.tap(find.text('aç'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('user-action-block')));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, _tr.userActionsBlock));
      await tester.pumpAndSettle();
      expect(calls, ['blockUser:u2']);
      expect(find.text(_tr.blockDone('@ayse')), findsOneWidget);
    });

    testWidgets('engellenen kullanıcılar: liste, silinmiş hesap, engeli kaldırma ve yenileme; boş durum', (tester) async {
      var users = [
        {'uid': 'b1', 'username': 'mehmet', 'displayName': 'Mehmet', 'avatarId': null, 'deleted': false},
        {'uid': 'b2', 'username': null, 'displayName': null, 'avatarId': null, 'deleted': true},
      ];
      final calls = <String>[];
      Api.debugCallOverride = (name, data) async {
        calls.add(name);
        if (name == 'unblockUser') users = users.where((u) => u['uid'] != data['uid']).toList();
        return name == 'listBlockedUsers' ? {'users': users} : {'blocked': false};
      };
      await tester.pumpWidget(_app(const BlockedUsersScreen()));
      await tester.pumpAndSettle();
      expect(find.text(_tr.blockedUsersTitle), findsOneWidget);
      expect(find.text('Mehmet'), findsOneWidget);
      expect(find.text(_tr.deletedUserName), findsOneWidget);
      await tester.tap(find.byKey(const Key('unblock-b1')));
      await tester.pumpAndSettle();
      expect(calls, ['listBlockedUsers', 'unblockUser', 'listBlockedUsers']);
      expect(find.text('Mehmet'), findsNothing);
      expect(find.text(_tr.unblockDone), findsOneWidget);

      users = [];
      await tester.pumpWidget(_app(BlockedUsersScreen(key: UniqueKey()), lang: 'en', mode: ThemeMode.dark));
      await tester.pumpAndSettle();
      expect(find.text(_en.blockedUsersEmpty), findsOneWidget);
    });

    testWidgets('sıralama satırı: başkasının satırı dokunulabilir, kendi satırı değil', (tester) async {
      var tapped = 0;
      await tester.pumpWidget(_app(Scaffold(
        body: Column(children: [
          LeaderRow(rank: 2, name: 'Ayşe', username: 'ayse', xp: 10, onTap: () => tapped++),
          const LeaderRow(rank: 5, name: 'Ben', username: 'ben', xp: 20, me: true),
        ]),
      )));
      expect(find.byType(InkWell), findsOneWidget);
      await tester.tap(find.text('Ayşe'));
      expect(tapped, 1);
    });

    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      for (final lang in ['tr', 'en']) {
        testWidgets('işlem sayfası + şikâyet penceresi: ${mode.name}/$lang 320 px ×1.3 taşma yok', (tester) async {
          tester.view.physicalSize = const Size(320, 700);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.reset);
          await tester.pumpWidget(MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
            child: _app(_opener(), lang: lang, mode: mode),
          ));
          await tester.tap(find.text('aç'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          await tester.tap(find.byKey(const Key('user-action-report')));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        });
      }
    }
  });

  test('kaynak denetimi: şikâyet edenin kimliği uygulamada hiçbir yerde gösterilmez; yönetici işlemleri yok', () {
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      final s = f.readAsStringSync();
      expect(s.contains('reporterUid') || s.contains('reporterUsername'), isFalse, reason: f.path);
      expect(RegExp(r"'admin(DeleteUser|DeleteBook|ListReports|ResolveReport)'").hasMatch(s), isFalse, reason: f.path);
    }
  });
}
