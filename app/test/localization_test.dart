import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:eko_okur/core/constants.dart';
import 'package:eko_okur/core/l10n.dart';
import 'package:eko_okur/core/language_picker.dart';
import 'package:eko_okur/core/locale_controller.dart';
import 'package:eko_okur/core/theme.dart';
import 'package:eko_okur/features/auth/login_screen.dart';
import 'package:eko_okur/features/auth/register_screen.dart';
import 'package:eko_okur/features/home/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/test_l10n.dart';

/// Gerçek uygulamadaki (main.dart → EkoOkurApp) sağlayıcı + MaterialApp bağlantısının aynısı.
Widget _app(Widget home, {ThemeController? tc, LocaleController? lc, GlobalKey<NavigatorState>? navKey}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: tc ?? ThemeController(ThemeMode.light)),
      ChangeNotifierProvider.value(value: lc ?? LocaleController()),
    ],
    child: Builder(
      builder: (context) => MaterialApp(
        navigatorKey: navKey,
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

Widget _header() => Scaffold(body: SafeArea(child: HomeHeader(displayName: 'Elifnur Kaya', role: roleById('bookworm'))));

Future<void> _pickLanguage(WidgetTester tester, String code) async {
  await tester.tap(find.byKey(const Key('language-picker')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(Key('language-option-$code')));
  await tester.pumpAndSettle();
}

Map<String, dynamic> _arb(String name) =>
    jsonDecode(File('lib/l10n/$name').readAsStringSync()) as Map<String, dynamic>;

void main() {
  setUpAll(() => AppTheme.useGoogleFonts = false);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('LocaleController', () {
    test('varsayılan dil Türkçe; desteklenen diller tr_TR ve en_GB', () {
      final c = LocaleController();
      expect(c.language.code, 'tr');
      expect(c.locale, const Locale('tr', 'TR'));
      expect(LocaleController.supportedLocales, const [Locale('tr', 'TR'), Locale('en', 'GB')]);
      expect(LocaleController.supported.first, LocaleController.turkish);
    });

    test('kayıt yoksa, bilinmeyen veya bozuk değerde Türkçe yüklenir', () async {
      expect((await LocaleController.load()).language.code, 'tr');
      SharedPreferences.setMockInitialValues({LocaleController.prefsKey: 'xx'});
      expect((await LocaleController.load()).language.code, 'tr');
      SharedPreferences.setMockInitialValues({LocaleController.prefsKey: ''});
      expect((await LocaleController.load()).language.code, 'tr');
    });

    test('seçim eko_locale anahtarıyla kalıcı saklanır ve yeniden açılışta korunur; tema tercihine dokunmaz', () async {
      SharedPreferences.setMockInitialValues({ThemeController.prefsKey: 'dark'});
      final c = await LocaleController.load();
      var notified = 0;
      c.addListener(() => notified++);
      await c.setLanguage(LocaleController.english);
      expect(notified, 1);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(LocaleController.prefsKey), 'en');
      expect(prefs.getString(ThemeController.prefsKey), 'dark'); // tema tercihi aynen
      // "Uygulama kapatılıp açıldı": tercih yeniden okunur
      final reopened = await LocaleController.load();
      expect(reopened.language, LocaleController.english);
      expect(reopened.locale, const Locale('en', 'GB'));
      // Aynı dile tekrar geçmek gereksiz bildirim üretmez
      await c.setLanguage(LocaleController.english);
      expect(notified, 1);
      await c.setLanguage(LocaleController.turkish);
      expect(prefs.getString(LocaleController.prefsKey), 'tr');
    });
  });

  group('ARB dosyaları', () {
    test('Türkçe ve İngilizce anahtarlar ve yer tutucular birebir eşleşir', () {
      final tr = _arb('app_tr.arb'), en = _arb('app_en.arb');
      Set<String> keys(Map<String, dynamic> m) => m.keys.where((k) => !k.startsWith('@')).toSet();
      expect(keys(en), keys(tr), reason: 'eksik veya fazla çeviri anahtarı');
      final ph = RegExp(r'\{(\w+)\}');
      for (final k in keys(tr)) {
        final a = ph.allMatches(tr[k] as String).map((m) => m[1]).toSet();
        final b = ph.allMatches(en[k] as String).map((m) => m[1]).toSet();
        expect(b, a, reason: '$k yer tutucuları farklı');
        expect((en[k] as String).trim(), isNotEmpty, reason: '$k boş');
      }
    });

    test('marka adı ve kimlikler çevrilmez (dil adları kendi dilinde)', () {
      expect(LocaleController.turkish.nativeName, 'Türkçe');
      expect(LocaleController.english.nativeName, 'English');
      final en = _arb('app_en.arb').values.whereType<String>().join(' ');
      expect(en.contains('Eko Okur') || !en.contains('Eco Reader'), isTrue);
    });
  });

  group('Dil seçici', () {
    testWidgets('Türkçe seçiliyken Türk bayrağı ve TR gösterilir; ekran okuyucu etiketi var', (tester) async {
      await tester.pumpWidget(_app(_header()));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('language-picker')), findsOneWidget);
      expect(find.text('TR'), findsOneWidget);
      expect(find.image(const AssetImage('assets/flags/flag_tr.png')), findsOneWidget);
      expect(find.bySemanticsLabel('Dil: Türkçe. Değiştirmek için dokun.'), findsOneWidget);
      expect(find.text('Hoş geldin, Elifnur'), findsOneWidget);
      // Tema butonu yerinde ve dil seçici onun hemen solunda
      final picker = tester.getCenter(find.byKey(const Key('language-picker')));
      final theme = tester.getCenter(find.byKey(const Key('theme-toggle')));
      expect(picker.dx, lessThan(theme.dx));
      expect((picker.dy - theme.dy).abs(), lessThan(1));
    });

    testWidgets('menü iki dili bayraklarıyla gösterir; aktif dilde onay işareti var', (tester) async {
      await tester.pumpWidget(_app(_header()));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('language-picker')));
      await tester.pumpAndSettle();
      expect(find.text('Türkçe'), findsOneWidget);
      expect(find.text('English'), findsOneWidget);
      expect(find.image(const AssetImage('assets/flags/flag_gb.png')), findsOneWidget);
      expect(find.byKey(const Key('language-check-tr')), findsOneWidget);
      expect(find.byKey(const Key('language-check-en')), findsNothing);
    });

    testWidgets('Türkçeden İngilizceye ve geri: anında değişir, kaydedilir, tema değişmez', (tester) async {
      final tc = ThemeController(ThemeMode.light);
      final lc = LocaleController();
      await tester.pumpWidget(_app(_header(), tc: tc, lc: lc));
      await tester.pumpAndSettle();

      await _pickLanguage(tester, 'en');
      expect(lc.language, LocaleController.english);
      expect(find.text('Welcome, Elifnur'), findsOneWidget);
      expect(find.text('Hoş geldin, Elifnur'), findsNothing);
      expect(find.text('EN'), findsOneWidget);
      expect(find.image(const AssetImage('assets/flags/flag_gb.png')), findsOneWidget);
      expect(find.bySemanticsLabel('Language: English. Tap to change.'), findsOneWidget);
      expect(tc.mode, ThemeMode.light);
      expect((await SharedPreferences.getInstance()).getString(LocaleController.prefsKey), 'en');

      // Menüde artık İngilizce işaretli
      await tester.tap(find.byKey(const Key('language-picker')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('language-check-en')), findsOneWidget);
      await tester.tap(find.byKey(const Key('language-option-tr')));
      await tester.pumpAndSettle();
      expect(find.text('Hoş geldin, Elifnur'), findsOneWidget);
      expect(find.text('TR'), findsOneWidget);
      expect((await SharedPreferences.getInstance()).getString(LocaleController.prefsKey), 'tr');
      expect(tc.mode, ThemeMode.light);
    });

    testWidgets('kayıtlı İngilizce tercihi ilk karede uygulanır (Türkçe bir an bile görünmez)', (tester) async {
      SharedPreferences.setMockInitialValues({LocaleController.prefsKey: 'en'});
      final lc = await LocaleController.load(); // main(): runApp öncesi
      await tester.pumpWidget(_app(_header(), lc: lc));
      // pumpAndSettle YOK: yalnızca ilk kare
      expect(find.text('Welcome, Elifnur'), findsOneWidget);
      expect(find.text('Hoş geldin, Elifnur'), findsNothing);
    });

    testWidgets('dokunma alanı ≥ 48×48 ve etiketli (erişilebilirlik yönergeleri)', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_app(const Scaffold(body: Center(child: LanguagePickerButton()))));
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(LanguagePickerButton)), const Size(48, 48));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      // AppBar sürümü (40 px görünür daire) de 48 px dokunma alanı korur
      await tester.pumpWidget(_app(const Scaffold(body: Center(child: LanguagePickerButton(size: 40)))));
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(LanguagePickerButton)), const Size(48, 48));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      handle.dispose();
    });

    testWidgets('koyu temada seçici ve menü koyu paleti kullanır', (tester) async {
      await tester.pumpWidget(_app(_header(), tc: ThemeController(ThemeMode.dark)));
      await tester.pumpAndSettle();
      final circle = tester.widget<Material>(
          find.ancestor(of: find.byKey(const Key('language-picker')), matching: find.byType(Material)).first);
      expect(circle.color, EkoPalette.dark.surface); // AppColors.card = palet.surface
      await tester.tap(find.byKey(const Key('language-picker')));
      await tester.pumpAndSettle();
      final label = tester.widget<Text>(find.text('English'));
      expect(label.style?.color, EkoPalette.dark.text);
      expect(tester.takeException(), isNull);
    });
  });

  group('Dil değişiminde uygulama durumu korunur', () {
    testWidgets('form, sayaç, zamanlayıcı, navigasyon ve tek seferlik yükleme sıfırlanmaz', (tester) async {
      final tc = ThemeController(ThemeMode.light);
      final lc = LocaleController();
      final navKey = GlobalKey<NavigatorState>();
      final probeKey = GlobalKey<_ProbeState>();
      await tester.pumpWidget(_app(_Probe(key: probeKey), tc: tc, lc: lc, navKey: navKey));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'yarım kalan kitap notu');
      await tester.tap(find.byKey(const Key('probe-inc')));
      await tester.tap(find.byKey(const Key('probe-inc')));
      await tester.pump(const Duration(seconds: 3)); // zamanlayıcı 3 kez tıkladı
      final stateBefore = probeKey.currentState;
      expect(stateBefore!.ticks, 3);

      // İkinci bir ekran aç (navigasyon geçmişi)
      navKey.currentState!.push(MaterialPageRoute(builder: (_) => const Scaffold(body: Text('ikinci ekran'))));
      await tester.pumpAndSettle();

      await lc.setLanguage(LocaleController.english);
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));

      expect(find.text('ikinci ekran'), findsOneWidget); // hâlâ ikinci ekrandayız
      expect(navKey.currentState!.canPop(), isTrue);
      expect(probeKey.currentState, same(stateBefore)); // State yeniden oluşturulmadı
      expect(stateBefore.loads, 1); // initState'teki "sorgu" tekrar çalışmadı
      expect(stateBefore.counter, 2);
      expect(stateBefore.ticks, 5); // zamanlayıcı sıfırlanmadan devam etti
      expect(stateBefore.text.text, 'yarım kalan kitap notu');
      expect(tc.mode, ThemeMode.light);

      navKey.currentState!.pop();
      await tester.pumpAndSettle();
      expect(find.text('yarım kalan kitap notu'), findsOneWidget);
      expect(find.text('Welcome'), findsOneWidget); // ekran seçili dilde yenilendi
    });
  });

  group('Giriş ve kayıt ekranları', () {
    testWidgets('giriş ekranında seçici var ve metinler dile göre değişir', (tester) async {
      await tester.pumpWidget(_app(const LoginScreen()));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('language-picker')), findsOneWidget);
      expect(find.text('Giriş Yap'), findsOneWidget);
      expect(find.text('Beni Hatırla'), findsOneWidget);
      await _pickLanguage(tester, 'en');
      expect(find.text('Log in'), findsOneWidget);
      expect(find.text('Remember me'), findsOneWidget);
      expect(find.text('Email'), findsOneWidget);
      expect(find.text("Don't have an account? Sign up"), findsOneWidget);
    });

    testWidgets('kayıt ekranında seçici AppBar\'da; başlık dile göre değişir', (tester) async {
      await tester.pumpWidget(_app(const RegisterScreen()));
      await tester.pumpAndSettle();
      expect(find.descendant(of: find.byType(AppBar), matching: find.byKey(const Key('language-picker'))), findsOneWidget);
      expect(find.text('Kayıt Ol'), findsOneWidget);
      await _pickLanguage(tester, 'en');
      expect(find.text('Sign up'), findsOneWidget);
    });

    for (final lang in ['tr', 'en']) {
      testWidgets('küçük ekranda (320×568) taşma yok — $lang', (tester) async {
        tester.view.physicalSize = const Size(320, 568);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        final lc = LocaleController(LocaleController.byCode(lang));
        for (final screen in <Widget>[const LoginScreen(), const RegisterScreen(), _header()]) {
          await tester.pumpWidget(_app(screen, lc: lc));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: '${screen.runtimeType} taşma/hata');
        }
        // Uzun ad: selamlama kısalır, butonlar ekranda kalır
        await tester.pumpWidget(_app(
            Scaffold(body: HomeHeader(displayName: 'Muhammedemin Abdurrahmanoğlu Uzunisim', role: roleById('bookworm'))),
            lc: lc));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(tester.getRect(find.byKey(const Key('theme-toggle'))).right, lessThanOrEqualTo(320));
      });
    }
  });
}

/// Dil değişiminde durum korunmasını ölçmek için örnek ekran: metin alanı, sayaç, periyodik
/// zamanlayıcı (oyun/düello sayacının benzeri) ve initState'te bir kez çalışan "yükleme".
class _Probe extends StatefulWidget {
  const _Probe({super.key});
  @override
  State<_Probe> createState() => _ProbeState();
}

class _ProbeState extends State<_Probe> {
  final text = TextEditingController();
  int counter = 0, ticks = 0, loads = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    loads++; // gerçek ekranlarda Firestore sorgusunun başlatıldığı yer
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => setState(() => ticks++));
  }

  @override
  void dispose() {
    _timer?.cancel();
    text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(children: [
        Text(context.l10n.homeGreetingAnonymous),
        TextField(controller: text),
        TextButton(key: const Key('probe-inc'), onPressed: () => setState(() => counter++), child: Text('$counter')),
      ]),
    );
  }
}
