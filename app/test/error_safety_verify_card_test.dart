// 2026-11-27 düzeltmeleri: e-posta doğrulama kartının tema/kontrast hatası, ham Firestore hata
// gösterimi (ErrorText), bilinmeyen Firebase Auth ve sunucu hatalarının güvenli/yerelleştirilmiş gösterimi.
import 'dart:io';
import 'dart:math' as math;

import 'package:eko_okur/core/api.dart';
import 'package:eko_okur/core/l10n.dart';
import 'package:eko_okur/core/server_errors.dart';
import 'package:eko_okur/core/theme.dart';
import 'package:eko_okur/core/widgets.dart';
import 'package:eko_okur/features/profile/profile_screen.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/test_l10n.dart';

final tr = lookupAppLocalizations(const Locale('tr'));
final en = lookupAppLocalizations(const Locale('en'));

double _lum(Color c) {
  double ch(double v) => v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
}

/// WCAG 2.x kontrast oranı.
double contrast(Color a, Color b) {
  final la = _lum(a), lb = _lum(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

/// Gerçek uygulamadaki gibi: MaterialApp + EkoThemeScope + tema modu + dil.
Widget _app({required ValueNotifier<ThemeMode> mode, required Locale locale, required Widget child, double width = 390}) {
  return ValueListenableBuilder<ThemeMode>(
    valueListenable: mode,
    builder: (_, m, __) => MaterialApp(
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: m,
      locale: locale,
      supportedLocales: const [Locale('tr'), Locale('en')],
      localizationsDelegates: ekoTestLocalizationsDelegates,
      builder: (context, c) => EkoThemeScope(child: c ?? const SizedBox()),
      // Profil ekranındaki gibi: kart, temaya bağımlı olmayan bir listede const olarak durur.
      home: Scaffold(body: Center(child: SizedBox(width: width, child: ListView(children: [child])))),
    ),
  );
}

Color _cardBackground(WidgetTester t, Finder root) {
  final ink = t.widget<Ink>(find.descendant(of: root, matching: find.byType(Ink)).first);
  return (ink.decoration! as BoxDecoration).color!;
}

Color _textColor(WidgetTester t, Key key) => t.widget<Text>(find.byKey(key)).style!.color!;

Color _buttonColor(WidgetTester t, Key key) =>
    t.widget<TextButton>(find.byKey(key)).style!.foregroundColor!.resolve(<WidgetState>{})!;

void main() {
  setUpAll(() => AppTheme.useGoogleFonts = false);

  group('E-posta doğrulama kartı — tema ve kontrast', () {
    for (final locale in const [Locale('tr'), Locale('en')]) {
      for (final mode in const [ThemeMode.light, ThemeMode.dark]) {
        testWidgets('${locale.languageCode} / ${mode.name}: doğru palet, okunur metin ve butonlar', (t) async {
          final l = lookupAppLocalizations(locale);
          await t.pumpWidget(_app(mode: ValueNotifier(mode), locale: locale, child: const VerifyEmailCard()));
          await t.pumpAndSettle();
          final p = mode == ThemeMode.dark ? EkoPalette.dark : EkoPalette.light;
          final card = find.byType(VerifyEmailCard);
          expect(find.text(l.verifyEmailTitle), findsOneWidget);
          expect(find.text(l.verifyEmailBody), findsOneWidget);
          expect(find.text(l.verifyEmailResend), findsOneWidget);
          expect(find.text(l.verifyEmailDone), findsOneWidget);
          final bg = _cardBackground(t, card);
          expect(bg, p.surface);
          final ink = t.widget<Ink>(find.descendant(of: card, matching: find.byType(Ink)).first);
          expect(((ink.decoration! as BoxDecoration).border! as Border).top.color, p.warning);
          // WCAG AA: normal metin ≥ 4.5
          expect(contrast(_textColor(t, const ValueKey('verify-email-title')), bg), greaterThanOrEqualTo(4.5));
          expect(contrast(_textColor(t, const ValueKey('verify-email-body')), bg), greaterThanOrEqualTo(4.5));
          expect(contrast(_buttonColor(t, const ValueKey('verify-email-resend')), bg), greaterThanOrEqualTo(4.5));
          expect(contrast(_buttonColor(t, const ValueKey('verify-email-done')), bg), greaterThanOrEqualTo(4.5));
          // uyarı ikonu (grafik öğe) ≥ 3.0
          final icon = t.widget<Icon>(find.descendant(of: card, matching: find.byIcon(Icons.mark_email_unread_outlined)));
          expect(contrast(icon.color!, bg), greaterThanOrEqualTo(3.0));
          expect(t.takeException(), isNull);
        });
      }
    }

    testWidgets('KÖK NEDEN regresyonu: tema koyu→açık→koyu değişince kart yeni paleti alır', (t) async {
      final mode = ValueNotifier(ThemeMode.dark);
      await t.pumpWidget(_app(mode: mode, locale: const Locale('tr'), child: const VerifyEmailCard()));
      await t.pumpAndSettle();
      final card = find.byType(VerifyEmailCard);
      expect(_cardBackground(t, card), EkoPalette.dark.surface);

      mode.value = ThemeMode.light;
      await t.pumpAndSettle();
      final bg = _cardBackground(t, card);
      expect(bg, EkoPalette.light.surface, reason: 'açık temada kart koyu kalmamalı');
      expect(_textColor(t, const ValueKey('verify-email-body')), EkoPalette.light.text);
      expect(contrast(_textColor(t, const ValueKey('verify-email-body')), bg), greaterThanOrEqualTo(4.5));
      expect(contrast(_buttonColor(t, const ValueKey('verify-email-resend')), bg), greaterThanOrEqualTo(4.5));

      mode.value = ThemeMode.dark;
      await t.pumpAndSettle();
      expect(_cardBackground(t, card), EkoPalette.dark.surface);
      expect(_textColor(t, const ValueKey('verify-email-body')), EkoPalette.dark.text);
    });

    for (final locale in const [Locale('tr'), Locale('en')]) {
      testWidgets('${locale.languageCode}: 320 px + yazı 1.3× taşma yok', (t) async {
        t.view.physicalSize = const Size(320, 700);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        await t.pumpWidget(MediaQuery(
          data: const MediaQueryData(size: Size(320, 700), textScaler: TextScaler.linear(1.3)),
          child: _app(mode: ValueNotifier(ThemeMode.light), locale: locale, child: const VerifyEmailCard(), width: 320),
        ));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      });
    }
  });

  group('ErrorText — ham Firestore hatası kullanıcıya gösterilmez', () {
    const projectId = 'your-firebase-project-id';
    final indexError = FirebaseException(
      plugin: 'cloud_firestore',
      code: 'failed-precondition',
      message: 'The query requires an index. You can create it here: '
          'https://console.firebase.google.com/v1/r/project/$projectId/firestore/indexes?create_composite=ClBwcm9qZWN0cy9la28tb2t1ci00YTIxZS9kYXRhYmFzZXMvKGRlZmF1bHQpL2NvbGxlY3Rpb25Hcm91cHM',
    );
    final forbidden = ['console.firebase', projectId, 'cloud_firestore', 'failed-precondition', 'index', 'http', 'Exception', '#0'];

    Future<String> shown(WidgetTester t, Object error, Locale locale) async {
      await t.pumpWidget(_app(mode: ValueNotifier(ThemeMode.light), locale: locale, child: ErrorText(error)));
      await t.pumpAndSettle();
      final texts = t.widgetList<Text>(find.descendant(of: find.byType(ErrorText), matching: find.byType(Text)));
      return texts.map((x) => x.data ?? '').join(' ');
    }

    for (final locale in const [Locale('tr'), Locale('en')]) {
      testWidgets('${locale.languageCode}: eksik indeks (Console bağlantısı + proje kimliği) → genel metin', (t) async {
        final l = lookupAppLocalizations(locale);
        final s = await shown(t, indexError, locale);
        expect(s, l.errorLoadFailed);
        for (final f in forbidden) {
          expect(s.contains(f), isFalse, reason: f);
        }
      });
      testWidgets('${locale.languageCode}: bilinen kodlar açıklayıcı ve yerelleştirilmiş', (t) async {
        final l = lookupAppLocalizations(locale);
        expect(await shown(t, FirebaseException(plugin: 'cloud_firestore', code: 'permission-denied',
            message: 'Missing or insufficient permissions. projects/$projectId'), locale), l.errorPermissionDenied);
        expect(await shown(t, FirebaseException(plugin: 'cloud_firestore', code: 'unavailable', message: 'x'), locale),
            l.errorServerUnreachable);
        expect(await shown(t, FirebaseException(plugin: 'cloud_firestore', code: 'unauthenticated'), locale),
            l.errorSessionExpired);
        expect(await shown(t, FirebaseException(plugin: 'cloud_firestore', code: 'resource-exhausted'), locale),
            l.errorTooManyRequests);
      });
      testWidgets('${locale.languageCode}: bilinmeyen hata ve yığın izi → güvenli genel metin', (t) async {
        final l = lookupAppLocalizations(locale);
        final s = await shown(t, StateError('Bad state at #0 package:eko_okur/x.dart:12 $projectId'), locale);
        expect(s, l.errorLoadFailed);
        for (final f in forbidden) {
          expect(s.contains(f), isFalse, reason: f);
        }
      });
    }

    test('geliştirici logu maskelenir ama teşhis için kod korunur', () {
      final e = FirebaseException(plugin: 'cloud_firestore', code: 'permission-denied',
          message: 'user ali.veli@example.com token=abcdefghijklmnopqrstuvwxyzABCDEF0123456789 denied');
      final log = redactedErrorForLog(e);
      expect(log, contains('cloud_firestore/permission-denied'));
      expect(log.contains('ali.veli@example.com'), isFalse);
      expect(log.contains('abcdefghijklmnopqrstuvwxyzABCDEF0123456789'), isFalse);
    });

    test('kaynakta ham hata gösterimi kalmadı', () {
      final widgets = File('lib/core/widgets.dart').readAsStringSync();
      expect(widgets.contains("errorWithDetail"), isFalse);
      expect(RegExp(r"Text\([^)]*'\$error'").hasMatch(widgets), isFalse);
      final sites = Directory('lib')
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'))
          .map((f) => RegExp(r'ErrorText\(').allMatches(f.readAsStringSync()).length)
          .fold<int>(0, (a, b) => a + b);
      expect(sites, 16); // 15 çağrı noktası (+ engellenen kullanıcılar, 2026-11-28) + 1 kurucu — hepsi güvenli bileşenden geçer
    });
  });

  group('Bilinmeyen Firebase Auth ve sunucu hataları', () {
    test('bilinmeyen Auth kodu: SDK ham mesajı yerine seçili dilde genel metin', () {
      final e = FirebaseAuthException(
          code: 'internal-error', message: 'An internal error has occurred. [ API key not valid. Please pass a valid API key. ]');
      expect(authErrorMessage(e, tr), tr.authErrorGeneric);
      expect(authErrorMessage(e, en), en.authErrorGeneric);
      expect(authErrorMessage(e), tr.authErrorGeneric);
      // bilinen Auth kodları önceki gibi
      expect(authErrorMessage(FirebaseAuthException(code: 'wrong-password'), en), 'Incorrect email or password.');
      expect(authErrorMessage(FirebaseAuthException(code: 'too-many-requests'), tr), tr.authErrorTooManyRequests);
    });

    test('bilinmeyen sunucu sebebi / sebepsiz hata: her iki dilde güvenli, ham mesaj yok', () {
      const raw = 'INTERNAL: projects/your-firebase-project-id/locations/europe-west3 stack at Object.<anonymous>';
      for (final l in [tr, en]) {
        final unknown = AppException(raw, code: 'failed-precondition', details: {'reason': 'brandNewReason'});
        expect(authErrorMessage(unknown, l), l.errorUnexpected);
        expect(authErrorMessage(AppException(raw, code: 'not-found'), l), l.errorUnexpected);
        expect(authErrorMessage(AppException(raw, code: 'permission-denied'), l), l.errorPermissionDenied);
        expect(authErrorMessage(AppException(raw, code: 'resource-exhausted'), l), l.errorTooManyRequests);
        for (final code in ['failed-precondition', 'not-found', 'permission-denied', 'resource-exhausted', 'aborted']) {
          final m = authErrorMessage(AppException(raw, code: code), l);
          expect(m.contains('your-firebase-project-id') || m.contains('INTERNAL') || m.contains('stack'), isFalse);
        }
      }
    });

    test('81 sabit sunucu sebebinin davranışı korunur', () {
      final ts = File('../functions/src/lib/errors.ts').readAsStringSync();
      final all = RegExp(r'^  ([a-zA-Z]+): \(p?\) =>', multiLine: true).allMatches(ts).map((m) => m[1]!).toList();
      expect(all.length, 81); // 2026-12-04: + closedTestOnly (kapalı test) · 2026-11-30 T-1/T-2: + termsRequired, legalVersionOutdated · + tooManyStarts, bookAlreadyInList (2026-11-28 D2/D10)
      // // 2026-11-27: + adminInvalidProofFile; 2026-11-28: + 6 moderasyon (istemci) + 3 yönetici; + 4 kitap onayı (istemci) + 1 yönetici
      const params = {'field': 'bookTitle', 'min': 2, 'max': 9, 'limit': 10, 'days': 3};
      var specific = 0;
      for (final r in all) {
        for (final l in [tr, en]) {
          final e = AppException('Sunucu: $r', code: 'failed-precondition', details: {'reason': r, 'params': params});
          final m = authErrorMessage(e, l);
          final expected = serverReasonMessage(l, r, params);
          if (expected != null) {
            expect(m, expected, reason: r); // özel çeviri aynen
          } else {
            expect(m, l.errorUnexpected, reason: r); // yalnızca yönetici paneline özgü sebepler
          }
          expect(m.contains('Sunucu: '), isFalse);
        }
        if (serverReasonMessage(tr, r, params) != null) specific++;
      }
      expect(specific, 69); // 2026-12-04: + closedTestOnly (istemci çevirili) · 2026-11-30: + termsRequired, legalVersionOutdated (istemci çevirili) · + tooManyStarts, bookAlreadyInList (D2/D10)
      // // 63 istemci sebebi + internal (2026-11-28: +6 ad filtresi/engelleme/şikâyet; +4 kitap onayı/silme)
      expect(all.where((r) => r.startsWith('admin')).length, 12); // + adminInvalidProofFile; + 3 moderasyon; + adminBookNotApproved (2026-11-28)
    });
  });
}
