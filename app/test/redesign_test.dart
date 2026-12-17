import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:eko_okur/core/constants.dart';
import 'package:eko_okur/core/locale_controller.dart';
import 'package:eko_okur/core/theme.dart';
import 'package:eko_okur/core/widgets.dart';
import 'package:eko_okur/features/books/books_screen.dart';
import 'package:eko_okur/features/home/home_screen.dart';
import 'package:eko_okur/features/map/library_map_screen.dart';
import 'package:eko_okur/features/market/market_screen.dart';
import 'package:eko_okur/features/share/share_card.dart';
import 'package:eko_okur/features/share/share_content.dart';
import 'package:eko_okur/features/shell/home_shell.dart';
import 'package:eko_okur/features/social/leaderboard_screen.dart';
import 'package:eko_okur/services/session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/test_l10n.dart';

Widget _app(Widget child, {ThemeController? tc, LocaleController? lc}) {
  final controller = tc ?? ThemeController(ThemeMode.light);
  return MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: controller),
      ChangeNotifierProvider.value(value: lc ?? LocaleController()),
    ],
    child: Builder(
      builder: (context) => MaterialApp(
        locale: context.watch<LocaleController>().locale,
        supportedLocales: LocaleController.supportedLocales,
        localizationsDelegates: ekoTestLocalizationsDelegates,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: context.watch<ThemeController>().mode,
        builder: (context, c) => EkoThemeScope(child: c!),
        home: child,
      ),
    ),
  );
}

void main() {
  setUpAll(() => AppTheme.useGoogleFonts = false);

  group('Kitap istatistikleri', () {
    final books = [
      {'pages': 250},
      {'pages': 20},
      {'pages': 150, 'deleted': true},
      {'pages': 30, 'deleted': false},
    ];

    test('toplam yalnızca aktif, uygun yalnızca aktif ve ≥30 sayfa', () {
      expect(BookStatsView.fromBooks(books), const BookStatsView(active: 3, activeEligible: 2));
    });

    test('kitap silinince iki sayı birlikte azalır', () {
      final afterDelete = [
        ...books.take(0),
        {'pages': 250, 'deleted': true},
        ...books.skip(1),
      ];
      expect(BookStatsView.fromBooks(afterDelete), const BookStatsView(active: 2, activeEligible: 1));
    });

    test('düzenlemede sayfa 30 eşiğini geçince uygunluk yeniden hesaplanır', () {
      expect(BookStatsView.fromBooks([{'pages': 29}]).activeEligible, 0);
      expect(BookStatsView.fromBooks([{'pages': 30}]).activeEligible, 1);
    });

    test('liste tamamsa listedeki aktif kitaplar, değilse sunucu değeri kullanılır', () {
      const server = BookStatsView(active: 400, activeEligible: 350);
      expect(resolveBookStats(loadedBooks: books, listComplete: true, server: server),
          const BookStatsView(active: 3, activeEligible: 2));
      expect(resolveBookStats(loadedBooks: books, listComplete: false, server: server), server);
      expect(resolveBookStats(loadedBooks: books, listComplete: false), const BookStatsView(active: 3, activeEligible: 2));
    });

    testWidgets('istatistik satırı aktif değerleri gösterir', (tester) async {
      await tester.pumpWidget(_app(const Scaffold(
        body: BookStatsRow(stats: BookStatsView(active: 4, activeEligible: 2), badgeProgress: 7),
      )));
      expect(find.descendant(of: find.byKey(const Key('stat-total-books')), matching: find.text('4')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('stat-eligible-books')), matching: find.text('2')), findsOneWidget);
      expect(find.text('7/10'), findsOneWidget);
    });
  });

  group('Açık / koyu tema', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('ilk açılışta sistem teması, kayıtlı tercih yeniden yüklenir', () async {
      final first = await ThemeController.load();
      expect(first.mode, ThemeMode.system);
      expect(first.effectiveBrightness(Brightness.dark), Brightness.dark);
      await first.setMode(ThemeMode.light);
      final reloaded = await ThemeController.load();
      expect(reloaded.mode, ThemeMode.light);
      expect(reloaded.effectiveBrightness(Brightness.dark), Brightness.light);
    });

    testWidgets('güneş/ay butonu temayı anında değiştirir ve tercihi kaydeder', (tester) async {
      final tc = ThemeController(ThemeMode.light);
      await tester.pumpWidget(_app(
        HomeHeader(displayName: 'Elifnur Test', role: roleById('bookworm')),
        tc: tc,
      ));
      await tester.pumpAndSettle();
      expect(Theme.of(tester.element(find.byType(HomeHeader))).brightness, Brightness.light);
      expect(AppColors.palette.brightness, Brightness.light);
      expect(find.byIcon(Icons.dark_mode_rounded), findsOneWidget);

      await tester.tap(find.byKey(const Key('theme-toggle')));
      await tester.pumpAndSettle();
      expect(tc.mode, ThemeMode.dark);
      expect(Theme.of(tester.element(find.byType(HomeHeader))).brightness, Brightness.dark);
      expect(AppColors.palette.brightness, Brightness.dark);
      expect(find.byIcon(Icons.light_mode_rounded), findsOneWidget);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(ThemeController.prefsKey), 'dark');
    });

    test('her iki palette de metin/zemin kontrastı okunabilir (WCAG AA ≥ 4.5)', () {
      double lum(Color c) => c.computeLuminance();
      double ratio(Color a, Color b) {
        final l1 = lum(a), l2 = lum(b);
        return (math.max(l1, l2) + 0.05) / (math.min(l1, l2) + 0.05);
      }

      for (final p in [EkoPalette.light, EkoPalette.dark]) {
        expect(ratio(p.text, p.background), greaterThan(7), reason: '${p.brightness} metin');
        expect(ratio(p.textSecondary, p.surface), greaterThan(4.5), reason: '${p.brightness} ikincil metin');
        expect(ratio(p.onBrand, p.brand), greaterThan(3), reason: '${p.brightness} buton');
      }
    });

    testWidgets('ana sayfa başlığı ad, rol ve tema butonunu gösterir', (tester) async {
      await tester.pumpWidget(_app(HomeHeader(displayName: 'Elifnur Kaya', role: roleById('bookworm'))));
      expect(find.text('Hoş geldin, Elifnur'), findsOneWidget);
      expect(find.text('Kitap Kurdu'), findsOneWidget);
      expect(find.byKey(const Key('theme-toggle')), findsOneWidget);
      expect(roleById('olmayan').id, 'general');
    });
  });

  group('Navigasyon', () {
    testWidgets('beş ana sekme korunur ve sekmeler arasında geçiş yapılır', (tester) async {
      final pages = [for (final n in ['Ana', 'Kitap', 'Oyun', 'Market', 'Profil']) Center(child: Text('sayfa-$n'))];
      await tester.pumpWidget(_app(HomeShell(pages: pages, showProfileDot: false)));
      expect(find.byType(NavigationDestination), findsNWidgets(5));
      for (final l in ['Ana Sayfa', 'Kitaplar', 'Oyun', 'Market', 'Profil']) {
        expect(find.text(l), findsOneWidget);
      }
      expect(find.text('sayfa-Ana'), findsOneWidget);
      await tester.tap(find.text('Market'));
      await tester.pumpAndSettle();
      final state = tester.state<HomeShellState>(find.byType(HomeShell));
      expect(state.index, HomeTab.market.index);
      state.goTo(HomeTab.profile);
      await tester.pump();
      expect(state.index, 4);
    });
  });

  group('Paylaşım kartları', () {
    final def = badgeDefs.firstWhere((b) => b.id == 'bookworm');

    test('kazanılmamış rozet için kart üretilmez', () {
      expect(ShareContent.badge(def: def, earned: false, displayName: 'A'), isNull);
    });

    test('rozet kartı ad, mesaj, kullanıcı ve tarih içerir', () {
      final c = ShareContent.badge(
          def: def, earned: true, displayName: 'Elifnur', username: 'elif', earnedAt: DateTime(2026, 11, 13))!;
      expect(c.headline, 'Kitap Kurdu rozetini kazandım!');
      expect(c.displayName, 'Elifnur');
      expect(c.dateText, contains('2026'));
      expect(c.fileName, endsWith('.png'));
    });

    test('market kartı duruma göre değişir; ret/iptal paylaşılamaz', () {
      final pending = ShareContent.reward(status: 'pending', rewardName: 'Fidan Dikme', icon: 'tree', displayName: 'E')!;
      expect(pending.headline, 'Doğaya bir fidan kazandırmak için ilk adımı attım!');
      expect(pending.statusText, 'Ödül talebimi oluşturdum');
      // Bekleyen fidan, dikilmiş gibi gösterilmez
      expect(pending.headline.toLowerCase(), isNot(contains('diktim')));
      expect(pending.message, contains('değerlendiriliyor'));
      final done = ShareContent.reward(status: 'completed', rewardName: 'Fidan Dikme', icon: 'tree', displayName: 'E')!;
      expect(done.statusText, 'Ödüle katkı sağladım');
      expect(ShareContent.reward(status: 'rejected', rewardName: 'Fidan', icon: 'tree', displayName: 'E'), isNull);
      expect(ShareContent.reward(status: 'cancelled', rewardName: 'Fidan', icon: 'tree', displayName: 'E'), isNull);
    });

    testWidgets('kart 1080×1350 PNG olarak üretilir (tema bağımsız)', (tester) async {
      final key = GlobalKey();
      final data = ShareContent.badge(def: def, earned: true, displayName: 'Elifnur', username: 'elif')!;
      await tester.pumpWidget(_app(Center(child: RepaintBoundary(key: key, child: ShareCard(data: data)))));
      expect(find.text('Kitap Kurdu rozetini kazandım!'), findsOneWidget);
      expect(find.text('Eko Okur'), findsOneWidget);
      expect(find.text('Elifnur'), findsOneWidget);
      late Uint8List png;
      await tester.runAsync(() async {
        final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: 3);
        expect(image.width, 1080);
        expect(image.height, 1350);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        png = bytes!.buffer.asUint8List();
        image.dispose();
      });
      // PNG imzası
      expect(png.sublist(0, 4), [0x89, 0x50, 0x4E, 0x47]);
    });
  });

  group('Market', () {
    testWidgets('yetersiz bakiyede talep butonu kapalı ve kalan XP gösterilir', (tester) async {
      await tester.pumpWidget(_app(Scaffold(
        body: SingleChildScrollView(
          child: RedeemableRewardCard(
            id: 'tree',
            data: const {'name': 'Fidan Dikme', 'priceXp': 10000, 'icon': 'tree', 'stock': null},
            balance: 4000,
          ),
        ),
      )));
      expect(find.text('Yetersiz XP'), findsOneWidget);
      expect(find.textContaining('6.000 XP daha'), findsOneWidget);
      final btn = tester.widget<FilledButton>(find.byType(FilledButton));
      expect(btn.onPressed, isNull);
    });

    testWidgets('çift tıklama tek istek gönderir; istek kimliği sabittir', (tester) async {
      final payloads = <Map<String, dynamic>>[];
      await tester.pumpWidget(_app(Scaffold(
        body: SingleChildScrollView(
          child: RedeemableRewardCard(
            id: 'tree',
            data: const {'name': 'Fidan Dikme', 'priceXp': 10000, 'icon': 'tree', 'stock': null},
            balance: 12000,
            redeem: (p) async {
              payloads.add(p);
              await Future<void>.delayed(const Duration(milliseconds: 200));
              return {'claimId': 'c1', 'spendableXp': 2000};
            },
          ),
        ),
      )));
      await tester.tap(find.text('Talep Et'));
      await tester.pumpAndSettle();
      // Onay penceresi
      await tester.tap(find.widgetWithText(FilledButton, 'Talep Et').last);
      await tester.pump();
      // İstek sürerken buton kilitli; ikinci tıklama yeni istek göndermez
      final btn = tester.widget<FilledButton>(find.byType(FilledButton).first);
      expect(btn.onPressed, isNull);
      await tester.tap(find.byType(FilledButton).first, warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(payloads.length, 1);
      expect(payloads.first['rewardId'], 'tree');
      expect((payloads.first['requestId'] as String).length, greaterThanOrEqualTo(8));
      // 2026-11-27: başarı bildirimi kısa mesaj yerine bilgilendirme penceresi (reward_claim_success_test.dart).
      expect(find.text('Talebin başarıyla alındı!'), findsOneWidget);
    });

    test('talep simgesi eski kayıtlarda kimlikten bulunur', () {
      expect(claimIconKey({'rewardId': 'tree'}), 'tree');
      expect(claimIconKey({'rewardId': 'x', 'rewardIcon': 'pet'}), 'pet');
      expect(claimIconKey({'rewardId': 'x'}), isNull);
    });
  });

  group('Kütüphaneler (Google Maps bağlantısı)', () {
    test('resmî "search" eylemini kullanır; sorgu "yakınımda" ifadesiyle konum bağlamını Maps\'in '
        'kendi farkındalığına bırakır (kesin koordinat/sıralama vaat edilmez)', () {
      final uri = nearbyLibrariesMapsUri();
      expect(uri.scheme, 'https');
      expect(uri.host, 'www.google.com');
      expect(uri.path, '/maps/search/');
      expect(uri.queryParameters['api'], '1');
      expect(uri.queryParameters['query'], 'kütüphaneler yakınımda');
      // Hiçbir lat/lng parametresi yok: koordinat aktarımı için resmî bir alan olmadığından
      // böyle bir parametre eklenmedi (belgesiz/güvenilmez bir varsayım yapılmadı).
      expect(uri.queryParameters.containsKey('ll'), isFalse);
      expect(uri.queryParameters.containsKey('center'), isFalse);
    });

    testWidgets('ekran başlık, buton ve bilgilendirme metnini gösterir; manuel arama kutusu yok', (tester) async {
      await tester.pumpWidget(_app(const LibraryMapScreen()));
      expect(find.text('Kütüphaneler'), findsOneWidget);
      expect(find.text("Google Maps'te Kütüphaneleri Bul"), findsOneWidget);
      expect(find.byIcon(Icons.map_rounded), findsOneWidget);
      expect(find.textContaining('Google Maps'), findsWidgets);
      expect(find.byType(TextField), findsNothing); // eski manuel şehir/semt arama kutusu kaldırıldı
    });

    testWidgets('koyu temada da doğru render edilir', (tester) async {
      await tester.pumpWidget(_app(const LibraryMapScreen(), tc: ThemeController(ThemeMode.dark)));
      await tester.pumpAndSettle();
      expect(find.text("Google Maps'te Kütüphaneleri Bul"), findsOneWidget);
    });
  });

  group('Arkadaşlık bildirim noktası', () {
    testWidgets('bekleyen istek varken Profil sekmesinde kırmızı nokta görünür, yoksa görünmez', (tester) async {
      await tester.pumpWidget(_app(HomeShell(showProfileDot: true, pages: const [SizedBox()])));
      expect(find.byType(NotificationDot), findsOneWidget);

      await tester.pumpWidget(_app(HomeShell(showProfileDot: false, pages: const [SizedBox()])));
      expect(find.byType(NotificationDot), findsNothing);
    });

    test('varsayılan sekmeler const DEĞİLDİR (aksi hâlde tema değişince/bildirim gelince IndexedStack '
        'bunları atlar ve ekran bayatlar — önceki sürümün asıl kasma/donukluk sebebi)', () {
      final state = HomeShellState();
      final a = state.defaultPagesForTest;
      final b = state.defaultPagesForTest;
      for (var i = 0; i < a.length; i++) {
        expect(identical(a[i], b[i]), isFalse, reason: '${a[i].runtimeType} const olmamalı');
      }
    });
  });

  group('Tema geçişi tek frame\'de yayılır (performans düzeltmesi)', () {
    testWidgets('IndexedStack\'teki görünmeyen bir sekme bile (eski sürümde olduğu gibi) bayatlamadan '
        'yeni temayı yansıtır', (tester) async {
      // HomeShell ile aynı desen: Theme'e bağımlı bir üst widget + IndexedStack + içinde
      // AppColors'ı BUILD ANINDA okuyan, const OLMAYAN alt widget'lar. (Flutter'ın kendi
      // ThemeData geçiş animasyonu birkaç frame sürebildiğinden `pumpAndSettle` kullanılır;
      // asıl fix, bunun ÜSTÜNE eklenen elle tüm-ağaç-yeniden-derleme zorlamasını kaldırmaktır
      // — bkz. aşağıdaki "EkoThemeScope artık ağır bir hack içermiyor" testi.)
      final tc = ThemeController(ThemeMode.light);
      await tester.pumpWidget(_app(
        Builder(builder: (context) {
          Theme.of(context); // Scaffold/AppBar/HomeShellState gibi Theme'e bağımlı
          return IndexedStack(index: 0, children: [
            Container(key: const Key('visible'), width: 10, height: 10, color: AppColors.card),
            Container(key: const Key('hidden'), width: 10, height: 10, color: AppColors.card),
          ]);
        }),
        tc: tc,
      ));
      await tester.pumpAndSettle();
      final lightCard = (tester.widget(find.byKey(const Key('hidden'), skipOffstage: false)) as Container).color;
      expect(lightCard, AppColors.palette.surface);

      await tc.setMode(ThemeMode.dark);
      await tester.pumpAndSettle();
      final darkCard = (tester.widget(find.byKey(const Key('hidden'), skipOffstage: false)) as Container).color;
      expect(darkCard, isNot(lightCard));
      expect(darkCard, AppColors.palette.surface);
    });

    test('EkoThemeScope artık ağır bir hack içermiyor (yalnızca durumsuz bir StatelessWidget)', () {
      // Önceki sürüm StatefulWidget'tı ve tema her değiştiğinde `Element.visitChildren` ile
      // TÜM widget ağacını elle `markNeedsBuild()` yapıp bunu bir `postFrameCallback` ile BİR
      // FRAME SONRA tetikliyordu — Chrome'da hissedilen kasmanın gerçek sebebi buydu. Artık
      // yalnızca AppColors.use(...) çağıran durumsuz bir widget; bu, geriye dönüşü yakalar.
      expect(const EkoThemeScope(child: SizedBox()), isA<StatelessWidget>());
    });
  });

  group('Liderlik tablosu paylaşım kartları (ilk üç)', () {
    test('yalnızca 1-3. sıralar için kart üretilir; diğerleri null döner', () {
      expect(ShareContent.leaderboardRank(rank: 4, displayName: 'A', weekly: true, friendsOnly: false, xp: 100), isNull);
      expect(ShareContent.leaderboardRank(rank: 0, displayName: 'A', weekly: true, friendsOnly: false, xp: 100), isNull);
      for (final rank in [1, 2, 3]) {
        expect(
          ShareContent.leaderboardRank(rank: rank, displayName: 'A', weekly: true, friendsOnly: false, xp: 100),
          isNotNull,
        );
      }
    });

    test('gerçek sırayı ve altın/gümüş/bronz stilini kullanır, uydurma yapmaz', () {
      final gold = ShareContent.leaderboardRank(
          rank: 1, displayName: 'Elifnur', username: 'elif', weekly: true, friendsOnly: false, xp: 12345)!;
      expect(gold.style, ShareStyle.gold);
      expect(gold.statusText, '1. SIRA');
      expect(gold.message, contains('12.345'));
      expect(gold.message, contains('1. sıradayım'));

      final silver = ShareContent.leaderboardRank(
          rank: 2, displayName: 'B', weekly: false, friendsOnly: true, xp: 500)!;
      expect(silver.style, ShareStyle.silver);
      expect(silver.message, contains('Arkadaşlar'));
      expect(silver.message, contains('Tüm Zamanlar'));

      final bronze = ShareContent.leaderboardRank(rank: 3, displayName: 'C', weekly: true, friendsOnly: false, xp: 10)!;
      expect(bronze.style, ShareStyle.bronze);
      // Altın en gösterişli, bronz en sade olmalı (DECISIONS.md D-28)
      expect(ShareStyle.gold.ornament, greaterThan(ShareStyle.silver.ornament));
      expect(ShareStyle.silver.ornament, greaterThan(ShareStyle.bronze.ornament));
    });

    testWidgets('paylaşım düğmesi yalnızca kendi gerçek ilk-3 sırası için görünür', (tester) async {
      Widget row({required int rank, required bool me}) =>
          LeaderRow(rank: rank, name: 'Kullanıcı', username: 'kullanici', xp: 100, me: me);

      // Kendim, 1. sıra → düğme var.
      await tester.pumpWidget(_app(Scaffold(body: row(rank: 1, me: true))));
      expect(find.byTooltip('Dereceni paylaş'), findsOneWidget);

      // Kendim ama 4. sıra → düğme yok (gerçek ilk üç değil).
      await tester.pumpWidget(_app(Scaffold(body: row(rank: 4, me: true))));
      expect(find.byTooltip('Dereceni paylaş'), findsNothing);

      // Başka bir kullanıcının 1. sırası → düğme yok (başkası adına kart oluşturulmaz).
      await tester.pumpWidget(_app(Scaffold(body: row(rank: 1, me: false))));
      expect(find.byTooltip('Dereceni paylaş'), findsNothing);
    });
  });
}

