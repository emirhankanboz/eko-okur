// 2026-12-04 (2. paket: dil seçici ×2.0 taşması + giriş ekranı göz düğmesine ekran okuyucu açıklaması).
// 2026-12-04: Kayıt ekranında şifre ve şifre tekrarı alanlarına giriş ekranındakiyle aynı göster/gizle (göz) düğmesi.
// Kayıt mantığı, şifre kuralları ve Firebase çağrıları DEĞİŞMEDİ (son grup bunu kaynak düzeyinde denetler).
import 'dart:io';

import 'package:eko_okur/core/language_picker.dart';
import 'package:eko_okur/core/locale_controller.dart';
import 'package:eko_okur/core/theme.dart';
import 'package:eko_okur/features/auth/login_screen.dart';
import 'package:eko_okur/features/auth/register_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/test_l10n.dart';

Widget _app(Widget home, {String lang = 'tr', ThemeMode mode = ThemeMode.light, double textScale = 1.0}) {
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
        builder: (context, c) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
          child: EkoThemeScope(child: c!),
        ),
        home: home,
      ),
    ),
  );
}

const _pwToggle = ValueKey('register-password-visibility');
const _pw2Toggle = ValueKey('register-password2-visibility');

/// Kayıt ekranındaki alanlar sırasıyla: e-posta (0), şifre (1), şifre tekrarı (2), kullanıcı adı, görünen ad.
Finder _field(int i) => find.byType(TextField).at(i);
TextField _tf(WidgetTester t, int i) => t.widget<TextField>(_field(i));

/// Liste tembel kurulduğundan (ListView) hedef görünene kadar kaydırır.
Future<void> _reveal(WidgetTester t, Finder f) async {
  await t.scrollUntilVisible(f, 120, scrollable: find.byType(Scrollable).first);
  await t.pumpAndSettle();
}

/// Simgenin gerçekte çizildiği renk ve boyut (IconTheme'den çözümlenmiş).
({Color? color, double? size, Size box}) _iconLook(WidgetTester t, Finder button) {
  final icon = find.descendant(of: button, matching: find.byType(Icon));
  final rich = t.widget<RichText>(find.descendant(of: icon, matching: find.byType(RichText)));
  return (color: rich.text.style?.color, size: rich.text.style?.fontSize, box: t.getSize(button));
}

void main() {
  setUpAll(() {
    AppTheme.useGoogleFonts = false;
    SharedPreferences.setMockInitialValues({});
  });

  group('Kayıt ekranı — şifre göster/gizle', () {
    testWidgets('iki alan da varsayılan olarak gizli; iki ayrı göz düğmesi var', (tester) async {
      await tester.pumpWidget(_app(const RegisterScreen()));
      await tester.pumpAndSettle();
      expect(_tf(tester, 1).obscureText, isTrue);
      expect(_tf(tester, 2).obscureText, isTrue);
      for (final k in [_pwToggle, _pw2Toggle]) {
        expect(find.byKey(k), findsOneWidget);
        expect(find.descendant(of: find.byKey(k), matching: find.byIcon(Icons.visibility_off)), findsOneWidget);
      }
      // E-posta alanında göz düğmesi yok.
      expect(find.descendant(of: _field(0), matching: find.byType(IconButton)), findsNothing);
    });

    testWidgets('basınca görünür, tekrar basınca gizli; düğmeler birbirinden bağımsız', (tester) async {
      await tester.pumpWidget(_app(const RegisterScreen()));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(_pwToggle));
      await tester.pump();
      expect(_tf(tester, 1).obscureText, isFalse);
      expect(_tf(tester, 2).obscureText, isTrue, reason: 'tekrar alanı etkilenmemeli');
      expect(find.descendant(of: find.byKey(_pwToggle), matching: find.byIcon(Icons.visibility)), findsOneWidget);

      await tester.tap(find.byKey(_pw2Toggle));
      await tester.pump();
      expect(_tf(tester, 1).obscureText, isFalse);
      expect(_tf(tester, 2).obscureText, isFalse);

      await tester.tap(find.byKey(_pwToggle));
      await tester.pump();
      expect(_tf(tester, 1).obscureText, isTrue);
      expect(_tf(tester, 2).obscureText, isFalse, reason: 'tekrar alanı etkilenmemeli');

      await tester.tap(find.byKey(_pw2Toggle));
      await tester.pump();
      expect(_tf(tester, 2).obscureText, isTrue);
    });

    testWidgets('yazılan şifre, klavye odağı ve imleç korunur', (tester) async {
      await tester.pumpWidget(_app(const RegisterScreen()));
      await tester.pumpAndSettle();
      await tester.enterText(_field(1), 'Gizli1234');
      await tester.enterText(_field(2), 'Gizli1234');
      await tester.tap(_field(1));
      await tester.pump();
      final focus = _tf(tester, 1).focusNode;
      final controller = _tf(tester, 1).controller!;
      expect(controller.text, 'Gizli1234');
      final hadFocus = tester.binding.focusManager.primaryFocus;
      expect(hadFocus, isNotNull);

      for (var i = 0; i < 2; i++) {
        await tester.tap(find.byKey(_pwToggle));
        await tester.pump();
        expect(_tf(tester, 1).controller!.text, 'Gizli1234');
        expect(_tf(tester, 2).controller!.text, 'Gizli1234');
        expect(identical(_tf(tester, 1).controller, controller), isTrue);
        expect(tester.binding.focusManager.primaryFocus, same(hadFocus), reason: 'odak şifre alanında kalmalı');
        if (focus != null) expect(focus.hasFocus, isTrue);
      }
      expect(tester.testTextInput.isVisible, isTrue, reason: 'klavye kapanmamalı');
    });

    testWidgets('doğrulama hataları göz düğmesine basınca kaybolmaz', (tester) async {
      await tester.pumpWidget(_app(const RegisterScreen()));
      await tester.pumpAndSettle();
      await tester.enterText(_field(1), 'Gizli1234');
      await tester.enterText(_field(2), 'Baska9876');
      // "Hesap Oluştur" ile aynı doğrulama (`_form.currentState!.validate()`); düğmeye kaydırmadan çağrılır ki
      // alanlar ekranda kalsın. Gönderim (Firebase) yapılmaz.
      expect(tester.state<FormState>(find.byType(Form)).validate(), isFalse);
      await tester.pump();
      expect(find.text('Şifreler eşleşmiyor'), findsOneWidget);
      expect(find.text('E-posta gerekli'), findsOneWidget);

      await tester.tap(find.byKey(_pw2Toggle));
      await tester.pump();
      await tester.pump();
      await tester.tap(find.byKey(_pwToggle));
      await tester.pump();
      expect(find.text('Şifreler eşleşmiyor'), findsOneWidget);
      expect(find.text('E-posta gerekli'), findsOneWidget);
      expect(_tf(tester, 2).controller!.text, 'Baska9876');
    });

    for (final (lang, show, hide) in [('tr', 'Şifreyi göster', 'Şifreyi gizle'), ('en', 'Show password', 'Hide password')]) {
      testWidgets('erişilebilirlik açıklaması ($lang)', (tester) async {
        final semantics = tester.ensureSemantics();
        await tester.pumpWidget(_app(const RegisterScreen(), lang: lang));
        await tester.pumpAndSettle();
        expect(find.bySemanticsLabel(show), findsNWidgets(2));
        expect(find.bySemanticsLabel(hide), findsNothing);
        await tester.tap(find.byKey(_pwToggle));
        await tester.pump();
        expect(find.bySemanticsLabel(show), findsOneWidget);
        expect(find.bySemanticsLabel(hide), findsOneWidget);
        final node = tester.getSemantics(find.byKey(_pwToggle));
        expect(node.label, contains(hide));
        expect(node.flagsCollection.isButton, isTrue);
        semantics.dispose();
      });

      testWidgets('giriş ekranı göz düğmesi: aynı anahtarlarla açıklama ($lang)', (tester) async {
        final semantics = tester.ensureSemantics();
        await tester.pumpWidget(_app(const LoginScreen(), lang: lang));
        await tester.pumpAndSettle();
        const k = ValueKey('login-password-visibility');
        expect(find.bySemanticsLabel(show), findsOneWidget);
        expect(find.bySemanticsLabel(hide), findsNothing);
        expect(find.byType(TextField).at(1).evaluate().single.widget, isA<TextField>());
        expect(tester.widget<TextField>(find.byType(TextField).at(1)).obscureText, isTrue);
        await tester.tap(find.byKey(k));
        await tester.pump();
        expect(tester.widget<TextField>(find.byType(TextField).at(1)).obscureText, isFalse);
        expect(find.bySemanticsLabel(hide), findsOneWidget);
        final node = tester.getSemantics(find.byKey(k));
        expect(node.label, contains(hide));
        expect(node.flagsCollection.isButton, isTrue);
        await tester.tap(find.byKey(k));
        await tester.pump();
        expect(tester.widget<TextField>(find.byType(TextField).at(1)).obscureText, isTrue);
        expect(find.bySemanticsLabel(show), findsOneWidget);
        semantics.dispose();
      });
    }
  });

  group('Giriş ekranıyla tutarlılık (simge, boyut, renk, konum) — açık/koyu tema', () {
    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      testWidgets('aynı görünüm ($mode)', (tester) async {
        await tester.pumpWidget(_app(const LoginScreen(), mode: mode));
        await tester.pumpAndSettle();
        final loginField = find.byType(TextField).at(1);
        final loginBtn = find.descendant(of: loginField, matching: find.byType(IconButton));
        expect(loginBtn, findsOneWidget);
        final login = _iconLook(tester, loginBtn);
        final loginRightGap = tester.getRect(loginField).right - tester.getRect(loginBtn).right;
        final loginCenterOffset = tester.getCenter(loginBtn).dy - tester.getCenter(loginField).dy;
        expect(find.descendant(of: loginBtn, matching: find.byIcon(Icons.visibility_off)), findsOneWidget);

        await tester.pumpWidget(_app(const RegisterScreen(), mode: mode));
        await tester.pumpAndSettle();
        for (final (i, k) in [(1, _pwToggle), (2, _pw2Toggle)]) {
          final btn = find.byKey(k);
          final reg = _iconLook(tester, btn);
          expect(reg.color, login.color);
          expect(reg.size, login.size);
          expect(reg.box, login.box);
          expect(tester.getRect(_field(i)).right - tester.getRect(btn).right, closeTo(loginRightGap, 0.01));
          expect(tester.getCenter(btn).dy - tester.getCenter(_field(i)).dy, closeTo(loginCenterOffset, 0.01));
        }
        // Görünür durumda da aynı simge (visibility).
        await tester.tap(find.byKey(_pwToggle));
        await tester.pump();
        expect(find.descendant(of: find.byKey(_pwToggle), matching: find.byIcon(Icons.visibility)), findsOneWidget);
      });
    }

    testWidgets('tema değişince göz simgesinin rengi yeni temaya uyar', (tester) async {
      final theme = ThemeController(ThemeMode.light);
      await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: theme),
          ChangeNotifierProvider.value(value: LocaleController(LocaleController.byCode('tr'))),
        ],
        child: Builder(
          builder: (context) => MaterialApp(
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: context.watch<ThemeController>().mode,
            supportedLocales: LocaleController.supportedLocales,
            localizationsDelegates: ekoTestLocalizationsDelegates,
            builder: (context, c) => EkoThemeScope(child: c!),
            home: const RegisterScreen(),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      await tester.enterText(_field(1), 'Gizli1234');
      final light = _iconLook(tester, find.byKey(_pwToggle)).color;
      await theme.setMode(ThemeMode.dark);
      await tester.pumpAndSettle();
      final dark = _iconLook(tester, find.byKey(_pwToggle)).color;
      expect(dark, isNot(light));
      expect(_tf(tester, 1).controller!.text, 'Gizli1234');
      expect(_tf(tester, 1).obscureText, isTrue);
    });
  });

  // ×2.0 (Android'in en büyük yazı boyutu) ve ×3.0 (iOS erişilebilirlik boyutlarına yakın) dahil; iki küçük ekran,
  // TR/EN, açık/koyu tema; kayıt ve giriş ekranları. Taşma (RenderFlex overflow) dahil hiçbir hata olmamalı.
  group('Küçük ekran ve büyük yazı', () {
    for (final (w, h) in [(320.0, 568.0), (360.0, 640.0)]) {
      for (final scale in [1.0, 1.3, 1.6, 2.0, 3.0]) {
        for (final lang in ['tr', 'en']) {
          for (final mode in [ThemeMode.light, ThemeMode.dark]) {
            final tag = '${w.toInt()}x${h.toInt()} ×$scale $lang ${mode.name}';
            testWidgets('kayıt $tag: taşma yok, iki göz düğmesi çalışır', (tester) async {
              tester.view.physicalSize = Size(w, h);
              tester.view.devicePixelRatio = 1;
              addTearDown(tester.view.reset);
              await tester.pumpWidget(_app(const RegisterScreen(), lang: lang, mode: mode, textScale: scale));
              await tester.pumpAndSettle();
              expect(tester.takeException(), isNull);
              for (final k in [_pwToggle, _pw2Toggle]) {
                await _reveal(tester, find.byKey(k));
                final size = tester.getSize(find.byKey(k));
                expect(size.width, greaterThanOrEqualTo(40));
                expect(size.height, greaterThanOrEqualTo(40));
                await tester.tap(find.byKey(k));
                await tester.pump();
              }
              expect(_tf(tester, 1).obscureText, isFalse);
              expect(_tf(tester, 2).obscureText, isFalse);
              expect(tester.takeException(), isNull);
            });

            testWidgets('giriş $tag: taşma yok, göz düğmesi çalışır', (tester) async {
              tester.view.physicalSize = Size(w, h);
              tester.view.devicePixelRatio = 1;
              addTearDown(tester.view.reset);
              await tester.pumpWidget(_app(const LoginScreen(), lang: lang, mode: mode, textScale: scale));
              await tester.pumpAndSettle();
              expect(tester.takeException(), isNull);
              const k = ValueKey('login-password-visibility');
              await tester.ensureVisible(find.byKey(k));
              await tester.pumpAndSettle();
              await tester.tap(find.byKey(k));
              await tester.pump();
              expect(tester.widget<TextField>(find.byType(TextField).at(1)).obscureText, isFalse);
              expect(tester.takeException(), isNull);
            });
          }
        }
      }
    }
  });

  group('Dil seçici — büyük yazı', () {
    Future<void> pumpPicker(WidgetTester tester, double size, double scale, {ThemeMode mode = ThemeMode.light}) async {
      await tester.pumpWidget(_app(
        Scaffold(appBar: AppBar(actions: [LanguagePickerButton(size: size)])),
        mode: mode,
        textScale: scale,
      ));
      await tester.pumpAndSettle();
    }

    Finder inPicker(Finder f) => find.descendant(of: find.byType(LanguagePickerButton), matching: f);

    for (final size in [40.0, 46.0]) {
      for (final mode in [ThemeMode.light, ThemeMode.dark]) {
        testWidgets('normal boyutta görünüm aynı: daire, bayrak, kod (size $size, ${mode.name})', (tester) async {
          await pumpPicker(tester, size, 1.0, mode: mode);
          expect(tester.takeException(), isNull);
          expect(tester.getSize(find.byKey(const Key('language-picker'))), Size(size, size));
          expect(tester.getSize(find.byType(LanguagePickerButton)), const Size(48, 48));
          final flag = inPicker(find.byType(FlagImage));
          expect(flag, findsOneWidget);
          expect(tester.getSize(flag).height, closeTo(size * 0.3, 0.01));
          final code = inPicker(find.byKey(const Key('language-picker-code')));
          expect(tester.getSize(code).height, closeTo((size * 0.22).clamp(10.0, 12.0), 0.5)); // satır yüksekliği tam piksele yuvarlanır
          // Bayrak üstte, kod altta; ikisi birlikte dairede dikey ortalı (önceki yerleşim).
          final circle = tester.getRect(find.byKey(const Key('language-picker')));
          final top = tester.getRect(flag).top, bottom = tester.getRect(code).bottom;
          expect((top - circle.top) - (circle.bottom - bottom), closeTo(0, 0.01));
          expect(tester.getRect(code).top - tester.getRect(flag).bottom, closeTo(2, 0.01));
        });
      }

      testWidgets('×2.0: taşma yok, kod tek satır ve TAM boyutta, bayrak korunur (size $size)', (tester) async {
        await pumpPicker(tester, size, 2.0);
        expect(tester.takeException(), isNull);
        final code = inPicker(find.byKey(const Key('language-picker-code')));
        final expected = 2.0 * (size * 0.22).clamp(10.0, 12.0);
        expect(tester.getSize(code).height, closeTo(expected, 0.5), reason: 'yazı küçültülmez, tek satır');
        expect(inPicker(find.byType(FlagImage)), findsOneWidget);
        expect(tester.getSize(find.byKey(const Key('language-picker'))), Size(size, size));
      });

      testWidgets('×3.0: taşma yok; yer yoksa yalnızca bayrak gizlenir, kod tam boyutta (size $size)', (tester) async {
        await pumpPicker(tester, size, 3.0);
        expect(tester.takeException(), isNull);
        final code = inPicker(find.byKey(const Key('language-picker-code')));
        expect(tester.getSize(code).height, closeTo(3.0 * (size * 0.22).clamp(10.0, 12.0), 0.5));
        expect(inPicker(find.byType(FlagImage)), findsNothing);
      });
    }

    testWidgets('ekran okuyucu etiketi büyük yazıda da aynı (TR/EN)', (tester) async {
      final semantics = tester.ensureSemantics();
      for (final (lang, name) in [('tr', 'Türkçe'), ('en', 'English')]) {
        await tester.pumpWidget(_app(
          const Scaffold(body: Center(child: LanguagePickerButton(size: 40))),
          lang: lang,
          textScale: 3.0,
        ));
        await tester.pumpAndSettle();
        expect(tester.getSemantics(find.byType(LanguagePickerButton)).label, contains(name));
      }
      semantics.dispose();
    });
  });

  group('Değişmeyenler (kaynak denetimi)', () {
    final src = File('lib/features/auth/register_screen.dart').readAsStringSync().replaceAll('\r\n', '\n');
    test('kayıt mantığı ve şifre kuralları aynı', () {
      expect(src, contains('validator: (v) => Validators.password(v, l10n: l10n),'));
      expect(src, contains('validator: (v) => v != _password.text ? l10n.registerPasswordMismatch : null,'));
      expect(src, contains('FirebaseAuth.instance.createUserWithEmailAndPassword(\n        email: _email.text.trim(),\n        password: _password.text,\n      );'));
      expect(src, contains("await Api.call('completeRegistration', {"));
      expect(RegExp(r'obscureText: true').hasMatch(src), isFalse, reason: 'sabit gizleme yerine durum değişkeni');
      expect(src, contains('bool _obscure = true;'));
      expect(src, contains('bool _obscure2 = true;'));
    });

    test('giriş ekranı: ortak göz düğmesi, giriş mantığı aynı', () {
      final login = File('lib/features/auth/login_screen.dart').readAsStringSync().replaceAll('\r\n', '\n');
      expect(login, contains('suffixIcon: PasswordVisibilityButton('));
      expect(login, contains('onPressed: () => setState(() => _obscure = !_obscure),'));
      expect(login, contains('bool _obscure = true;'));
      expect(login, contains('obscureText: _obscure,'));
      expect(login, contains('await FirebaseAuth.instance.signInWithEmailAndPassword(email: _email.text.trim(), password: _password.text);'));
    });

    test('göz düğmesi giriş ekranındaki eski düğmeyle aynı simgeleri kullanır, renk/boyut vermez', () {
      final start = src.indexOf('class PasswordVisibilityButton');
      final body = src.substring(start, src.indexOf('class RegisterScreen'));
      expect(body, contains('obscured ? Icons.visibility_off : Icons.visibility'));
      expect(body, contains('semanticLabel: obscured ? l10n.authShowPassword : l10n.authHidePassword'));
      expect(body.contains('color:'), isFalse);
      expect(body.contains('iconSize'), isFalse);
      expect(RegExp(r'size:').hasMatch(body), isFalse);
    });
  });
}
