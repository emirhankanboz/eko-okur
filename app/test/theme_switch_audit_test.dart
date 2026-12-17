// Açık/koyu tema GEÇİŞ denetimi (2026-11-28).
//
// Yöntem: her ekran/bileşen uygulamadaki gibi (MaterialApp + EkoThemeScope + rota olarak `home`) bir temada açılır,
// tema değiştirilir (1) uygulama içi tercih ile ve (2) "Sistem" modunda cihaz teması değişerek; ardından ağaçtaki TÜM
// görünür renkler (Material, Container/BoxDecoration, kenarlık, Text, Icon, ColoredBox) aynı bileşenin hedef temada
// SIFIRDAN açılmış haliyle karşılaştırılır. Fark = tema değişiminde yeniden çizilmeyen (bayat renkli) widget.
// Kök neden deseni (§0.3.3): `const` oluşturulan / önbelleğe alınmış (Navigator sayfası) ve renklerini statik
// `AppColors`'tan alan ama `Theme.of(context)` bağımlılığı kaydetmeyen widget.
import 'dart:io';

import 'package:eko_okur/core/constants.dart';
import 'package:eko_okur/core/locale_controller.dart';
import 'package:eko_okur/core/theme.dart';
import 'package:eko_okur/core/widgets.dart';
import 'package:eko_okur/features/auth/forgot_password_screen.dart';
import 'package:eko_okur/features/auth/login_screen.dart';
import 'package:eko_okur/features/auth/register_screen.dart';
import 'package:eko_okur/features/books/add_book_screen.dart';
import 'package:eko_okur/features/books/books_screen.dart';
import 'package:eko_okur/features/eco/eco_screen.dart';
import 'package:eko_okur/features/home/home_screen.dart';
import 'package:eko_okur/features/map/library_map_screen.dart';
import 'package:eko_okur/features/market/market_screen.dart';
import 'package:eko_okur/features/profile/avatar_picker.dart';
import 'package:eko_okur/features/profile/profile_screen.dart';
import 'package:eko_okur/features/shell/home_shell.dart';
import 'package:eko_okur/features/social/leaderboard_screen.dart';
import 'package:eko_okur/services/session.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/test_l10n.dart';

Widget _app(Widget home, ThemeController tc) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: tc),
      ChangeNotifierProvider.value(value: LocaleController()),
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

String _c(Color? c) => c == null ? '-' : '#${c.toARGB32().toRadixString(16).padLeft(8, '0')}';

/// Ağaçtaki görünür renklerin sıralı listesi (widget türü + renk).
List<String> _colors(WidgetTester tester) {
  final out = <String>[];
  void deco(String t, Decoration? d) {
    if (d is BoxDecoration) {
      out.add('$t.bg ${_c(d.color)}');
      final b = d.border;
      if (b is Border) out.add('$t.border ${_c(b.top.color)}');
      if (d.gradient is LinearGradient) out.add('$t.grad ${(d.gradient! as LinearGradient).colors.map(_c).join(",")}');
    } else if (d is ShapeDecoration) {
      out.add('$t.shape ${_c(d.color)}');
    }
  }

  for (final w in tester.allWidgets) {
    switch (w) {
      case Material m:
        out.add('Material ${_c(m.color)}');
        final s = m.shape;
        if (s is OutlinedBorder) out.add('Material.side ${_c(s.side.color)}');
      case Container c:
        out.add('Container ${_c(c.color)}');
        deco('Container', c.decoration);
      case DecoratedBox d:
        deco('DecoratedBox', d.decoration);
      case ColoredBox b:
        out.add('ColoredBox ${_c(b.color)}');
      case Text t:
        out.add('Text "${t.data ?? ''}" ${_c(t.style?.color)}');
      case Icon i:
        out.add('Icon ${i.icon?.codePoint} ${_c(i.color)}');
    }
  }
  return out;
}

/// [build] uygulamadaki gibi açılır, temaya geçirilir ve hedef temada sıfırdan açılmış hâliyle karşılaştırılır.
Future<List<String>> _staleAfterSwitch(
  WidgetTester tester,
  Widget Function() build, {
  required bool viaSystem,
  required Brightness from,
}) async {
  final to = from == Brightness.light ? Brightness.dark : Brightness.light;
  ThemeMode modeOf(Brightness b) => b == Brightness.dark ? ThemeMode.dark : ThemeMode.light;

  // Hedef temada sıfırdan (referans)
  tester.platformDispatcher.platformBrightnessTestValue = to;
  await tester.pumpWidget(_app(build(), ThemeController(viaSystem ? ThemeMode.system : modeOf(to))), duration: Duration.zero);
  await tester.pumpAndSettle();
  final fresh = _colors(tester);

  // Başlangıç temasında aç, sonra değiştir
  await tester.pumpWidget(const SizedBox());
  tester.platformDispatcher.platformBrightnessTestValue = from;
  final tc = ThemeController(viaSystem ? ThemeMode.system : modeOf(from));
  await tester.pumpWidget(_app(build(), tc));
  await tester.pumpAndSettle();
  if (viaSystem) {
    tester.platformDispatcher.platformBrightnessTestValue = to;
  } else {
    await tc.setMode(modeOf(to));
  }
  await tester.pumpAndSettle();
  expect(AppColors.palette.brightness, to);
  final switched = _colors(tester);
  tester.platformDispatcher.clearPlatformBrightnessTestValue();

  if (switched.length != fresh.length) return ['YAPI FARKLI: ${switched.length} != ${fresh.length}'];
  return [
    for (var i = 0; i < fresh.length; i++)
      if (switched[i] != fresh[i]) 'geçiş sonrası ${switched[i]}  ≠  sıfırdan ${fresh[i]}',
  ];
}

/// Ana sayfa sekmesi içeriği gibi: temaya bağımlı bir üst widget (HomeShellState) her tema değişiminde içeriği YENİDEN
/// oluşturur; bu durumda yalnızca `const`/önbellekli alt widget'lar bayatlayabilir.
Widget _tab(Widget Function() content) => Builder(builder: (context) {
      Theme.of(context);
      return Scaffold(body: content());
    });

/// (ad, oluşturucu, Navigator ile sonradan açılan sayfa mı?) — sonradan açılan sayfalarda tema yalnızca "Sistem"
/// modunda cihaz teması değişerek değişebilir (uygulama içi tercih yalnızca ana sayfa/Profil sekmesinde).
final List<(String, Widget Function(), bool)> _subjects = [
  ('giriş ekranı', () => const LoginScreen(), true),
  ('kayıt ekranı', () => const RegisterScreen(), true),
  ('şifre sıfırlama', () => const ForgotPasswordScreen(), true),
  ('kitap ekleme', () => const AddBookScreen(), true),
  ('kütüphaneler', () => const LibraryMapScreen(), true),
  ('avatar seçimi (alt sayfa)', () => const Scaffold(body: AvatarPickerSheet(initialAvatarId: 'avatar_03', name: 'Elifnur')), true),
  ('profil e-posta doğrulama kartı', () => _tab(() => const VerifyEmailCard()), false),
  ('ana sayfa başlığı (tema + dil düğmesi)', () => _tab(() => HomeHeader(displayName: 'Elifnur Kaya', role: roleById('bookworm'))), false),
  ('alt menü + profil bildirim noktası', () => HomeShell(showProfileDot: true, pages: const [SizedBox()]), false),
  (
    'sekme içi ortak bileşenler',
    // Uygulamadaki gibi: bileşenler const OLMADAN oluşturulur (yalnızca uygulamada da const olan nokta satırı const).
    () => _tab(() => ListView(children: [
          BookStatsRow(stats: const BookStatsView(active: 12, activeEligible: 9), badgeProgress: 9),
          EcoImpactCard(co2Kg: 12.5, activities: 7),
          RedeemableRewardCard(id: 'cloth_bag', data: const {'name': 'Bez Çanta', 'priceXp': 1500, 'stock': 3}, balance: 900),
          RedeemableRewardCard(id: 'tree', data: const {'name': 'Fidan', 'priceXp': 100, 'icon': 'tree'}, balance: 900, emailVerified: false),
          LeaderRow(rank: 1, name: 'Elifnur Kaya', username: 'elif', xp: 12345, me: true),
          LeaderRow(rank: 4, name: 'Ayşe', username: 'ayse', xp: 10),
          StatusPill(label: 'Durum', color: Colors.teal),
          ProgressBar(value: 0.4),
          EmptyState(icon: Icons.inbox, title: 'Boş', subtitle: 'Alt'),
          // Profil listesindeki "bekleyen istek" satırıyla aynı kullanım (const nokta)
          const Row(children: [NotificationDot(), SizedBox(width: 8), Icon(Icons.chevron_right_rounded)]),
          SectionTitle('Bölüm', subtitle: 'Alt başlık'),
          XpChip(xp: 1500),
        ])),
    false,
  ),
  (
    'başarılı talep penceresi (diyalog)',
    () => Builder(builder: (context) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (Navigator.of(context).canPop()) return;
            showClaimSuccessDialog(context);
          });
          return const Scaffold(body: SizedBox());
        }),
    true,
  ),
];

void main() {
  setUpAll(() => AppTheme.useGoogleFonts = false);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final viaSystem in [false, true]) {
    for (final from in [Brightness.light, Brightness.dark]) {
      final how = viaSystem ? 'cihaz teması (Sistem modu)' : 'uygulama içi tercih';
      for (final (name, build, pushed) in _subjects) {
        // Sonradan açılan sayfa açıkken uygulama içi tercih değiştirilemez (ayar yalnızca ana sayfa/Profil'de).
        if (pushed && !viaSystem) continue;
        testWidgets('$name: ${from.name} → ${from == Brightness.light ? 'dark' : 'light'} ($how) — bayat renk yok',
            (tester) async {
          // Geniş görünüm: renk denetimi tüm içeriği çizmeli; test fontu (Ahem, her harf kare) dar ekranda kayıt
          // ekranındaki emojili rol listesini yapay olarak taşırır (yerleşim/taşma ayrıca l10n_coverage_test'te denetlenir).
          tester.view.physicalSize = const Size(700, 1600);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.reset);
          final stale = await _staleAfterSwitch(tester, build, viaSystem: viaSystem, from: from);
          expect(stale, isEmpty, reason: stale.take(12).join('\n'));
        });
      }
    }
  }

  testWidgets('gerçek akış: ana sayfa başlığındaki tema düğmesine dokununca dil seçici de yeni temayı alır', (tester) async {
    final tc = ThemeController(ThemeMode.light);
    await tester.pumpWidget(_app(Scaffold(body: HomeHeader(displayName: 'Elifnur', role: roleById('bookworm'))), tc));
    await tester.pumpAndSettle();
    Material circle() => tester.widget<Material>(
        find.ancestor(of: find.byKey(const Key('language-picker')), matching: find.byType(Material)).first);
    expect(circle().color, EkoPalette.light.surface);
    await tester.tap(find.byKey(const Key('theme-toggle')));
    await tester.pumpAndSettle();
    expect(tc.mode, ThemeMode.dark);
    expect(circle().color, EkoPalette.dark.surface);
    expect((circle().shape as CircleBorder).side.color, EkoPalette.dark.border);
    await tester.tap(find.byKey(const Key('theme-toggle')));
    await tester.pumpAndSettle();
    expect(circle().color, EkoPalette.light.surface);
  });

  testWidgets('AppColors.watch geçiş başına YALNIZCA bir kez yeniden derletir (Theme.of her animasyon karesinde)',
      (tester) async {
    var watchBuilds = 0, themeBuilds = 0;
    final tc = ThemeController(ThemeMode.light);
    await tester.pumpWidget(_app(
      Column(children: [
        _Counter(onBuild: () => watchBuilds++, useWatch: true),
        _Counter(onBuild: () => themeBuilds++, useWatch: false),
      ]),
      tc,
    ));
    await tester.pumpAndSettle();
    watchBuilds = 0;
    themeBuilds = 0;
    await tc.setMode(ThemeMode.dark);
    await tester.pumpAndSettle();
    expect(watchBuilds, 1, reason: 'açık→koyu: tek yeniden derleme');
    expect(themeBuilds, greaterThan(1), reason: 'karşılaştırma: Theme.of animasyon boyunca tekrar tekrar derletir');
    await tc.setMode(ThemeMode.dark); // aynı tema: derleme yok
    await tester.pumpAndSettle();
    expect(watchBuilds, 1);
  });

  test('kaynak denetimi: Navigator ile açılan her sayfanın kökü ve const kullanılan bileşenler tema değişimine bağlı', () {
    String read(String p) => File(p).readAsStringSync().replaceAll('\r\n', '\n');
    String classBody(String src, String name) {
      final m = RegExp('class $name extends (StatelessWidget|StatefulWidget)').firstMatch(src)!;
      var start = m.start;
      if (m.group(1) == 'StatefulWidget') start = RegExp('class \\w+ extends State<$name>').firstMatch(src)!.start;
      var depth = 0;
      for (var i = src.indexOf('{', start); i < src.length; i++) {
        if (src[i] == '{') depth++;
        if (src[i] == '}' && --depth == 0) return src.substring(start, i + 1);
      }
      throw StateError(name);
    }

    // Uygulamadaki tüm `MaterialPageRoute(builder: (_) => X(...))` ve `_open(context, X())` hedefleri.
    final libFiles = Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'));
    final pushed = <String>{};
    final all = {for (final f in libFiles) f.path: read(f.path)};
    for (final s in all.values) {
      for (final m in RegExp(r'(?:MaterialPageRoute\(builder: \(_\) => |_open\((?:context|c), )(?:const )?(\w+)\(').allMatches(s)) {
        pushed.add(m.group(1)!);
      }
    }
    expect(pushed.length, greaterThanOrEqualTo(18), reason: '$pushed');
    // Kökünde tema bağımlılığı gerekmeyenler (dinamik denetimle doğrulandı: AppColors'ı yalnızca kendi kendini
    // güncelleyen alt bileşenler üzerinden kullanır) — AuthGate, giriş ve şifre sıfırlama.
    const exempt = {'AuthGate', 'LoginScreen', 'ForgotPasswordScreen'};
    for (final name in pushed.difference(exempt)) {
      final src = all.values.firstWhere((s) => RegExp('class $name extends').hasMatch(s));
      final body = classBody(src, name);
      final build = body.substring(body.indexOf('Widget build(BuildContext context) {'));
      expect(build.contains('AppColors.watch(context)') || build.contains('Theme.of(context)'), isTrue,
          reason: '$name: Navigator sayfası kökü açık/koyu değişiminde yeniden çizilmeli');
    }
    // `const` kullanılan ve rengini AppColors'tan okuyan ortak bileşenler
    expect(classBody(read('lib/core/widgets.dart'), 'NotificationDot'), contains('AppColors.watch(context)'));
    expect(classBody(read('lib/core/language_picker.dart'), 'LanguagePickerButton'), contains('AppColors.watch(context)'));
    // EkoThemeScope durumsuz kalır (eski "tüm ağacı elle yeniden derle" yaklaşımı geri gelmez)
    expect(const EkoThemeScope(child: SizedBox()), isA<StatelessWidget>());
    final code = read('lib/core/theme.dart').split('\n').where((l) => !l.trimLeft().startsWith('//')).join('\n');
    expect(code, isNot(contains('markNeedsBuild')), reason: 'açıklama satırları hariç');
  });
}

class _Counter extends StatelessWidget {
  final VoidCallback onBuild;
  final bool useWatch;
  const _Counter({required this.onBuild, required this.useWatch});
  @override
  Widget build(BuildContext context) {
    if (useWatch) {
      AppColors.watch(context);
    } else {
      Theme.of(context);
    }
    onBuild();
    return SizedBox(height: 10, child: ColoredBox(color: AppColors.card));
  }
}
