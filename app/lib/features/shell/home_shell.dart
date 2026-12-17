import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/widgets.dart';
import '../../services/repo.dart';
import '../../services/session.dart';
import '../books/books_screen.dart';
import '../game/game_hub_screen.dart';
import '../home/home_screen.dart';
import '../market/market_screen.dart';
import '../profile/profile_screen.dart';
import '../auth/legal_update_screen.dart';
import '../social/duels_tab.dart';
import '../../core/l10n.dart';

/// Ana sekmeler (sabit beşli yapı).
enum HomeTab { home, books, game, market, profile }

/// Alt navigasyon: tam olarak 5 sekme. Ekranlar arası geçişte durum korunur (IndexedStack).
class HomeShell extends StatefulWidget {
  /// Testlerde sayfaları değiştirmek için (Firebase gerektirmeden navigasyon testi).
  final List<Widget>? pages;
  /// Testlerde "Profil" ikonundaki bildirim noktasını kontrol etmek için (ör. gerçek
  /// `AppSession`/Firestore olmadan navigasyon testi). Verilmezse gerçek oturumdaki
  /// bekleyen arkadaşlık isteklerinden türetilir.
  final bool? showProfileDot;
  const HomeShell({super.key, this.pages, this.showProfileDot});

  static HomeShellState? of(BuildContext context) => context.findAncestorStateOfType<HomeShellState>();

  /// [showProfileDot]: bekleyen arkadaşlık isteği olduğunda "Profil" ikonunun üzerinde
  /// küçük kırmızı bir bildirim noktası gösterir (istek kabul/reddedilince otomatik kaybolur).
  /// [showBooksDot] (2026-11-28): kitap talebi onaylandığında/reddedildiğinde ve kullanıcı sonucu henüz görmediğinde
  /// "Kitaplar" ikonunda aynı bildirim noktası (Kitaplar ekranındaki sonuç kartında "Anladım" ile kalkar).
  static List<Widget> destinations(AppLocalizations l10n, {bool showProfileDot = false, bool showBooksDot = false}) => [
        NavigationDestination(
            icon: const Icon(Icons.home_outlined), selectedIcon: const Icon(Icons.home_rounded), label: l10n.navHome),
        NavigationDestination(
            icon: _DotIcon(icon: Icons.menu_book_outlined, showDot: showBooksDot),
            selectedIcon: _DotIcon(icon: Icons.menu_book_rounded, showDot: showBooksDot),
            label: l10n.navBooks),
        NavigationDestination(
            icon: const Icon(Icons.sports_esports_outlined),
            selectedIcon: const Icon(Icons.sports_esports_rounded),
            label: l10n.navGame),
        NavigationDestination(
            icon: const Icon(Icons.storefront_outlined), selectedIcon: const Icon(Icons.storefront_rounded), label: l10n.navMarket),
        NavigationDestination(
          icon: _ProfileIcon(selected: false, showDot: showProfileDot),
          selectedIcon: _ProfileIcon(selected: true, showDot: showProfileDot),
          label: l10n.profileTitle,
        ),
      ];

  @override
  State<HomeShell> createState() => HomeShellState();
}

/// Bildirim noktalı sekme ikonu (Kitaplar). Profil ikonundaki noktayla aynı görünüm.
class _DotIcon extends StatelessWidget {
  final IconData icon;
  final bool showDot;
  const _DotIcon({required this.icon, required this.showDot});
  @override
  Widget build(BuildContext context) {
    if (!showDot) return Icon(icon);
    return Stack(clipBehavior: Clip.none, children: [
      Icon(icon),
      const Positioned(top: -2, right: -3, child: NotificationDot()),
    ]);
  }
}

class _ProfileIcon extends StatelessWidget {
  final bool selected;
  final bool showDot;
  const _ProfileIcon({required this.selected, required this.showDot});
  @override
  Widget build(BuildContext context) {
    final icon = Icon(selected ? Icons.person_rounded : Icons.person_outline_rounded);
    if (!showDot) return icon;
    return Stack(clipBehavior: Clip.none, children: [
      icon,
      const Positioned(top: -2, right: -3, child: NotificationDot()),
    ]);
  }
}

class HomeShellState extends State<HomeShell> {
  int _index = 0;
  int get index => _index;

  void goTo(HomeTab tab) => setState(() => _index = tab.index);

  // Kasıtlı olarak `const` DEĞİL (ne liste ne de widget'ların kendisi): IndexedStack bu
  // widget'ları oturum boyunca canlı tutar. `const` olsalardı Dart'ın sabit değer eşitliği
  // yüzünden Flutter onları HomeShell her yeniden derlendiğinde (ör. tema değişince) aynı
  // nesne sayıp atlardı ve sekmeler yeni temayı hiç görmezdi (bkz. core/theme.dart
  // EkoThemeScope açıklaması). Aynı nedenle `MarketScreen`/`FriendsScreen` sekme
  // içerikleri de const değildir.
  List<Widget> get _defaultPages => [
        HomeScreen(),
        BooksScreen(),
        GameHubScreen(),
        MarketScreen(),
        ProfileScreen(),
      ];

  /// Yalnızca testler için: `_defaultPages`in her çağrıda YENİ (const olmayan) nesneler
  /// döndürdüğünü doğrulamayı sağlar (bkz. core/theme.dart EkoThemeScope açıklaması).
  @visibleForTesting
  List<Widget> get defaultPagesForTest => _defaultPages;

  Widget _navigationBar(BuildContext context, bool showDot, [bool showBooksDot = false]) => NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: HomeShell.destinations(context.l10n, showProfileDot: showDot, showBooksDot: showBooksDot),
      );

  @override
  Widget build(BuildContext context) {
    final pages = widget.pages ?? _defaultPages;
    final bottomBar = DecoratedBox(
      decoration: BoxDecoration(border: Border(top: BorderSide(color: Theme.of(context).colorScheme.outline))),
      child: widget.showProfileDot != null
          // Test seçeneği: gerçek oturum/Firestore olmadan bildirim noktasını zorlar.
          ? _navigationBar(context, widget.showProfileDot!)
          : Builder(builder: (context) {
              final uid = context.watch<AppSession>().uid;
              // Profil ikonundaki tek bildirim noktası iki kaynağı birleştirir: bekleyen
              // arkadaşlık istekleri VE henüz başlanmamış açık düello davetleri (Arkadaşlar
              // ekranına girmeden de fark edilsin — mevcut İstekler dot'uyla birebir aynı
              // mimari, ayrı bir bildirim/push sistemi değil).
              return StreamBuilder(
                stream: uid == null ? null : Repo.incomingRequests(uid),
                builder: (context, requestsSnap) {
                  final hasRequests = requestsSnap.data?.docs.isNotEmpty ?? false;
                  if (uid == null) return _navigationBar(context, hasRequests);
                  return StreamBuilder(
                    stream: duelsStream(uid),
                    builder: (context, duelsSnap) {
                      final pendingDuel = duelsSnap.hasData && hasPendingDuelAttention(duelsSnap.data!.docs.map((d) => d.data()));
                      return StreamBuilder(
                        stream: Repo.unseenBookDecisions(uid),
                        builder: (context, booksSnap) =>
                            _navigationBar(context, hasRequests || pendingDuel, booksSnap.data?.docs.isNotEmpty ?? false),
                      );
                    },
                  );
                },
              );
            }),
    );
    return Scaffold(
      // T-2: yeniden bilgilendirme katmanı — anahtar KAPALI (legalUpdatePromptEnabled = false) → etkisiz; test sayfalarında yok.
      body: widget.pages == null
          ? LegalUpdateGate(child: IndexedStack(index: _index, children: pages))
          : IndexedStack(index: _index, children: pages),
      bottomNavigationBar: bottomBar,
    );
  }
}
