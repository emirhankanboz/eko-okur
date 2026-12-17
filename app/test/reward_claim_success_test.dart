// Ödül talebi: e-posta doğrulaması (istemci ön engeli) ve başarılı talep bilgilendirme penceresi (2026-11-27).
import 'dart:io';
import 'dart:math' as math;

import 'package:eko_okur/core/api.dart';
import 'package:eko_okur/core/locale_controller.dart';
import 'package:eko_okur/core/theme.dart';
import 'package:eko_okur/features/market/market_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/test_l10n.dart';

const _trTitle = 'Talebin başarıyla alındı!';
const _trBody = '1-3 iş günü içerisinde e-posta yoluyla seninle iletişime geçeceğiz. '
    'Lütfen bu süre içerisinde e-posta kutunu ve spam klasörünü kontrol et.';
const _enTitle = 'Your request has been received!';
const _enBody = 'We will contact you by email within 1–3 working days. Please check your inbox and spam folder during this time.';

LocaleController _lc(String code) => LocaleController(LocaleController.byCode(code));

Widget _app(Widget child, {String lang = 'tr', ThemeMode mode = ThemeMode.light, double textScale = 1.0}) {
  final themeController = ThemeController(mode);
  return MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: themeController),
      ChangeNotifierProvider.value(value: _lc(lang)),
    ],
    child: Builder(
      builder: (context) => MaterialApp(
        locale: context.watch<LocaleController>().locale,
        supportedLocales: LocaleController.supportedLocales,
        localizationsDelegates: ekoTestLocalizationsDelegates,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: mode,
        builder: (context, c) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
          child: EkoThemeScope(child: c!),
        ),
        home: Scaffold(body: SingleChildScrollView(child: child)),
      ),
    ),
  );
}

const _rewards = {
  'cloth_bag': {'name': 'Bez Çanta', 'name_en': 'Cloth Bag', 'priceXp': 5000, 'icon': 'bag', 'stock': 3},
  'tree': {'name': 'Fidan Dikme', 'name_en': 'Plant a Sapling', 'priceXp': 10000, 'icon': 'tree', 'stock': null},
  'pet_food': {'name': 'Sokak Hayvanlarına Mama', 'name_en': 'Food for Street Animals', 'priceXp': 15000, 'icon': 'pet', 'stock': 7},
};

Future<void> _claim(WidgetTester tester, String claimLabel) async {
  await tester.tap(find.widgetWithText(FilledButton, claimLabel).first);
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(FilledButton, claimLabel).last); // onay penceresi
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => AppTheme.useGoogleFonts = false);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('E-posta doğrulanmamışken (istemci ön engeli; asıl kontrol sunucuda)', () {
    for (final e in _rewards.entries) {
      testWidgets('${e.key}: buton kapalı, istek gönderilmez', (tester) async {
        var calls = 0;
        await tester.pumpWidget(_app(RedeemableRewardCard(
          id: e.key,
          data: e.value,
          balance: 20000,
          emailVerified: false,
          redeem: (p) async {
            calls++;
            return {'claimId': 'c1', 'spendableXp': 0};
          },
        )));
        final btn = tester.widget<FilledButton>(find.byType(FilledButton));
        expect(btn.onPressed, isNull);
        expect(find.text('Önce e-postanı doğrula'), findsOneWidget);
        expect(find.text('Talep Et'), findsNothing);
        await tester.tap(find.byType(FilledButton), warnIfMissed: false);
        await tester.pumpAndSettle();
        expect(calls, 0);
        expect(find.byType(AlertDialog), findsNothing);
      });
    }

    testWidgets('İngilizce etiket; yetersiz XP ve stok yok durumları önceliğini korur', (tester) async {
      await tester.pumpWidget(_app(RedeemableRewardCard(id: 'tree', data: _rewards['tree']!, balance: 20000, emailVerified: false), lang: 'en'));
      await tester.pumpAndSettle();
      expect(find.text('Verify your email first'), findsOneWidget);
      await tester.pumpWidget(_app(RedeemableRewardCard(id: 'tree', data: _rewards['tree']!, balance: 10, emailVerified: false)));
      await tester.pumpAndSettle();
      expect(find.text('Yetersiz XP'), findsOneWidget);
      await tester.pumpWidget(_app(RedeemableRewardCard(
          id: 'cloth_bag', data: const {'name': 'Bez Çanta', 'priceXp': 5000, 'stock': 0}, balance: 20000, emailVerified: false)));
      await tester.pumpAndSettle();
      expect(find.text('Stokta yok'), findsWidgets);
    });

    testWidgets('sunucu yine de reddederse (ör. eski belirteç) hata mesajı gösterilir, pencere açılmaz', (tester) async {
      await tester.pumpWidget(_app(RedeemableRewardCard(
        id: 'tree',
        data: _rewards['tree']!,
        balance: 20000,
        redeem: (p) async => throw AppException('x',
            code: 'failed-precondition', details: {'reason': 'emailNotVerified', 'emailNotVerified': true}),
      )));
      await _claim(tester, 'Talep Et');
      expect(find.text('Ödül talebi için önce e-posta adresini doğrulamalısın.'), findsOneWidget);
      expect(find.text(_trTitle), findsNothing);
    });
  });

  group('Başarılı talep bilgilendirme penceresi', () {
    for (final e in _rewards.entries) {
      testWidgets('${e.key}: yalnızca başarılı talepte TR pencere; Tamam ile kapanır', (tester) async {
        var calls = 0;
        await tester.pumpWidget(_app(RedeemableRewardCard(
          id: e.key,
          data: e.value,
          balance: 20000,
          redeem: (p) async {
            calls++;
            return {'claimId': 'claim_${e.key}', 'priceXp': e.value['priceXp'], 'spendableXp': 1000};
          },
        )));
        await _claim(tester, 'Talep Et');
        expect(calls, 1);
        expect(find.byKey(const ValueKey('claim-success-dialog')), findsOneWidget);
        expect(find.text(_trTitle), findsOneWidget);
        expect(find.text(_trBody), findsOneWidget);
        expect(find.widgetWithText(FilledButton, 'Tamam'), findsOneWidget);
        await tester.tap(find.widgetWithText(FilledButton, 'Tamam'));
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsNothing);
        expect(calls, 1, reason: 'pencere yeni istek göndermez');
      });
    }

    testWidgets('İngilizce metinler ve OK butonu', (tester) async {
      await tester.pumpWidget(_app(
        RedeemableRewardCard(id: 'tree', data: _rewards['tree']!, balance: 20000, redeem: (p) async => {'claimId': 'c1', 'spendableXp': 10000}),
        lang: 'en',
      ));
      await tester.pumpAndSettle();
      await _claim(tester, 'Claim');
      expect(find.text(_enTitle), findsOneWidget);
      expect(find.text(_enBody), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'OK'), findsOneWidget);
    });

    testWidgets('hata yollarında pencere AÇILMAZ (stok, bekleyen talep, ağ, beklenmedik hata, iptal)', (tester) async {
      final errors = <Object>[
        AppException('x', code: 'resource-exhausted', details: {'reason': 'rewardOutOfStock'}),
        AppException('x', code: 'already-exists', details: {'reason': 'claimAlreadyPending'}),
        AppException('x', code: 'network', localKey: 'network'),
        StateError('beklenmedik'),
      ];
      for (final err in errors) {
        await tester.pumpWidget(_app(RedeemableRewardCard(
            key: UniqueKey(), id: 'tree', data: _rewards['tree']!, balance: 20000, redeem: (p) async => throw err)));
        await _claim(tester, 'Talep Et');
        expect(find.text(_trTitle), findsNothing, reason: '$err');
        expect(find.byType(AlertDialog), findsNothing);
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();
      }
      // Onay penceresinde vazgeçme: istek yok, bilgilendirme yok
      var calls = 0;
      await tester.pumpWidget(_app(RedeemableRewardCard(
          key: UniqueKey(), id: 'tree', data: _rewards['tree']!, balance: 20000, redeem: (p) async {
        calls++;
        return {'claimId': 'c1'};
      })));
      await tester.tap(find.widgetWithText(FilledButton, 'Talep Et'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Vazgeç'));
      await tester.pumpAndSettle();
      expect(calls, 0);
      expect(find.text(_trTitle), findsNothing);
      // Yanıtta talep kimliği yoksa (beklenmedik yanıt) pencere açılmaz
      await tester.pumpWidget(_app(RedeemableRewardCard(
          key: UniqueKey(), id: 'tree', data: _rewards['tree']!, balance: 20000, redeem: (p) async => <String, dynamic>{})));
      await _claim(tester, 'Talep Et');
      expect(find.text(_trTitle), findsNothing);
    });

    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      for (final lang in ['tr', 'en']) {
        testWidgets('tema ${mode.name} / $lang: 320px × 1.3 yazı boyutunda taşma yok, tema renkleri', (tester) async {
          tester.view.physicalSize = const Size(320, 640);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.reset);
          late BuildContext ctx;
          await tester.pumpWidget(_app(Builder(builder: (c) {
            ctx = c;
            return const SizedBox.shrink();
          }), lang: lang, mode: mode, textScale: 1.3));
          showClaimSuccessDialog(ctx);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.text(lang == 'tr' ? _trTitle : _enTitle), findsOneWidget);
          final dialogBg = Theme.of(tester.element(find.byType(AlertDialog))).dialogTheme.backgroundColor ??
              Theme.of(tester.element(find.byType(AlertDialog))).colorScheme.surfaceContainerHigh;
          final body = tester.widget<Text>(find.text(lang == 'tr' ? _trBody : _enBody));
          expect(body.style?.color, isNotNull);
          // Gövde metni ile pencere arka planı arasında yeterli kontrast (WCAG AA 4.5:1)
          expect(_contrast(body.style!.color!, dialogBg), greaterThanOrEqualTo(4.5), reason: 'kontrast ${mode.name}');
          expect(Theme.of(tester.element(find.byType(AlertDialog))).brightness,
              mode == ThemeMode.dark ? Brightness.dark : Brightness.light);
        });
      }
    }
  });

  test('kaynak: otomatik e-posta gönderilmez; pencere yalnızca başarılı yanıt yolunda; kanıt sistemi kullanıcıya açılmaz', () {
    final src = File('lib/features/market/market_screen.dart').readAsStringSync();
    expect(src.contains("r['claimId'] != null) unawaited(showClaimSuccessDialog(context))"), isTrue);
    expect(RegExp('showClaimSuccessDialog\\(').allMatches(src).length, 2, reason: 'tanım + tek çağrı');
    expect(src.contains('sendEmail'), isFalse);
    expect(src.contains('mailto:'), isFalse);
    expect(src.contains('proofPath'), isFalse);
    expect(src.contains('adminGetClaimProof'), isFalse);
    expect(src.contains('emailVerified: s.emailVerified'), isTrue);
  });
}

double _lum(Color c) {
  double ch(double v) => v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
}

double _contrast(Color a, Color b) {
  final la = _lum(a), lb = _lum(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}
