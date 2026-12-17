import 'package:flutter/material.dart';

import 'core.dart';
import 'responsive.dart';

/// Menü öğesi (yan menü ve telefon açılır menüsü aynı listeden üretilir).
class AdminNavItem {
  final IconData icon;
  final String label;

  /// Sayaç rozeti (0 → gizli) ve rozetin test anahtarı.
  final int badge;
  final Key? badgeKey;
  const AdminNavItem(this.icon, this.label, {this.badge = 0, this.badgeKey});
}

/// Panel kabuğunun yerleşimi (2026-12-05, duyarlı). Ekran sınıfı PENCERE genişliğinden belirlenir:
/// * Bilgisayar (≥ 1024): önceki tasarımın aynısı — 92 px yan menü + "Eko Okur Yönetim · sayfa" üst çubuğu.
/// * Tablet (600–1023): aynı yan menü; ayrı üst çubuk yok (çift başlık kalkar), zil sayfa başlık çubuğunda.
/// * Telefon (< 600): yan menü yerine soldan açılan menü; başlık çubuğunda menü düğmesi + zil.
/// Yan menü kısa ekranlarda kaydırılabilir. Sayfalar genel anahtarlarla tutulur: pencere boyutu değişip yerleşim
/// değiştiğinde açık sayfa, filtreler ve form verileri KAYBOLMAZ.
class AdminScaffold extends StatefulWidget {
  final List<AdminNavItem> items;
  final List<Widget> pages;
  final int index;
  final ValueChanged<int> onSelect;
  final String email;
  final bool emulator;
  final VoidCallback onSignOut;

  /// Bildirim zili; verilen fonksiyon bildirim panelini açar.
  final Widget Function(VoidCallback openNotifications) bellBuilder;
  final Widget? notificationPanel;

  const AdminScaffold({
    super.key,
    required this.items,
    required this.pages,
    required this.index,
    required this.onSelect,
    required this.email,
    required this.onSignOut,
    required this.bellBuilder,
    this.notificationPanel,
    this.emulator = false,
  }) : assert(items.length == pages.length);

  @override
  State<AdminScaffold> createState() => _AdminScaffoldState();
}

class _AdminScaffoldState extends State<AdminScaffold> {
  final _scaffold = GlobalKey<ScaffoldState>();
  late final List<GlobalKey> _pageKeys = [
    for (var i = 0; i < widget.pages.length; i++) GlobalKey(debugLabel: 'page-$i')
  ];

  /// Zil tek bir öğe olarak taşınır (üst çubuk ↔ sayfa başlık çubuğu, sayfa değişimi): bildirim dinleyicisi
  /// yeniden kurulmaz, okuma davranışı önceki tasarımla aynı kalır.
  final _bellKey = GlobalKey(debugLabel: 'bell');
  Widget _bell() => KeyedSubtree(key: _bellKey, child: widget.bellBuilder(_openNotifications));

  void _openNotifications() => _scaffold.currentState?.openEndDrawer();
  void _openMenu() => _scaffold.currentState?.openDrawer();

  void _selectFromDrawer(int i) {
    _scaffold.currentState?.closeDrawer();
    widget.onSelect(i);
  }

  Widget _emulatorChip() => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: C.warningSoft, borderRadius: BorderRadius.circular(8)),
        child: const Text('EMULATOR', style: TextStyle(color: C.warning, fontSize: 11, fontWeight: FontWeight.w800)),
      );

  Widget _logo() => Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(color: const Color(0xFF4DBB8A), borderRadius: BorderRadius.circular(14)),
        child: const Icon(Icons.menu_book_rounded, color: Color(0xFF07130D)),
      );

  Widget _badgeIcon(AdminNavItem it) => it.badgeKey == null && it.badge == 0
      ? Icon(it.icon)
      : Badge(
          key: it.badgeKey,
          isLabelVisible: it.badge > 0,
          label: Text('${it.badge}'),
          backgroundColor: C.danger,
          child: Icon(it.icon),
        );

  Widget _rail({required bool showEmailInTooltip}) => NavigationRail(
        key: const Key('admin-rail'),
        selectedIndex: widget.index,
        onDestinationSelected: widget.onSelect,
        labelType: NavigationRailLabelType.all,
        minWidth: 92,
        scrollable: true, // kısa ekranlarda menü alttan taşmaz
        leading: Padding(
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: Column(children: [
            _logo(),
            // Tablette ayrı üst çubuk olmadığından ortam işareti menüde gösterilir.
            if (showEmailInTooltip && widget.emulator) ...[const SizedBox(height: 8), _emulatorChip()],
          ]),
        ),
        trailing: Padding(
          padding: const EdgeInsets.only(top: 24, bottom: 12),
          child: IconButton(
            tooltip: showEmailInTooltip && widget.email.isNotEmpty ? 'Çıkış (${widget.email})' : 'Çıkış',
            icon: const Icon(Icons.logout, color: Color(0xFFA3ACA8)),
            onPressed: widget.onSignOut,
          ),
        ),
        destinations: [
          for (final it in widget.items) NavigationRailDestination(icon: _badgeIcon(it), label: Text(it.label)),
        ],
      );

  /// Bilgisayar üst çubuğu (önceki tasarım). Dar pencerede e-posta kısaltılır; satır taşmaz.
  Widget _topBar() => Container(
        key: const Key('admin-top-bar'),
        height: 64,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        decoration: const BoxDecoration(color: C.card, border: Border(bottom: BorderSide(color: C.border))),
        child: Row(children: [
          const Text('Eko Okur Yönetim', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          const SizedBox(width: 8),
          Expanded(
            child: Row(children: [
              Flexible(
                child: Text('· ${widget.items[widget.index].label}',
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.text2)),
              ),
              if (widget.emulator) ...[const SizedBox(width: 12), _emulatorChip()],
            ]),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320),
            child: Text(widget.email,
                maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.text2, fontSize: 13)),
          ),
          const SizedBox(width: 8),
          _bell(),
        ]),
      );

  /// Telefon menüsü: yan menüyle aynı koyu renk, aynı öğeler ve rozetler; e-posta ve çıkış da burada.
  Widget _drawer() => Drawer(
        key: const Key('admin-nav-drawer'),
        backgroundColor: C.sidebar,
        width: 304,
        child: SafeArea(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 12, 12),
              child: Row(children: [
                _logo(),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text('Eko Okur Yönetim',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 17)),
                ),
              ]),
            ),
            if (widget.email.isNotEmpty || widget.emulator)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  if (widget.email.isNotEmpty)
                    Text(widget.email, style: const TextStyle(color: Color(0xFFA3ACA8), fontSize: 13.5)),
                  if (widget.emulator) _emulatorChip(),
                ]),
              ),
            const Divider(height: 1, color: Color(0xFF24382D)),
            Expanded(
              child: ListView(padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12), children: [
                for (var i = 0; i < widget.items.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: ListTile(
                      key: Key('drawer-item-$i'),
                      minTileHeight: 48,
                      selected: i == widget.index,
                      selectedTileColor: const Color(0xFF24382D),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      iconColor: const Color(0xFFA3ACA8),
                      selectedColor: const Color(0xFF7ED6AE),
                      leading: _badgeIcon(widget.items[i]),
                      title: Text(
                        widget.items[i].label,
                        style: TextStyle(
                          color: i == widget.index ? Colors.white : const Color(0xFFD5DBD8),
                          fontWeight: i == widget.index ? FontWeight.w700 : FontWeight.w500,
                          fontSize: 15,
                        ),
                      ),
                      onTap: () => _selectFromDrawer(i),
                    ),
                  ),
              ]),
            ),
            const Divider(height: 1, color: Color(0xFF24382D)),
            Padding(
              padding: const EdgeInsets.all(12),
              child: ListTile(
                key: const Key('drawer-sign-out'),
                minTileHeight: 52,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                leading: const Icon(Icons.logout, color: Color(0xFFA3ACA8)),
                title: const Text('Çıkış yap', style: TextStyle(color: Color(0xFFD5DBD8), fontSize: 15)),
                onTap: widget.onSignOut,
              ),
            ),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final screen = screenClassOf(context);
    final page = KeyedSubtree(key: _pageKeys[widget.index], child: widget.pages[widget.index]);
    final Widget body;
    switch (screen) {
      case ScreenClass.expanded:
        body = Row(children: [
          _rail(showEmailInTooltip: false),
          Expanded(
            child: Column(children: [
              _topBar(),
              Expanded(child: AdminChrome(screen: screen, child: page)),
            ]),
          ),
        ]);
      case ScreenClass.medium:
        body = Row(children: [
          _rail(showEmailInTooltip: true),
          Expanded(child: AdminChrome(screen: screen, bell: _bell(), child: page)),
        ]);
      case ScreenClass.compact:
        body = AdminChrome(
            screen: screen,
            openMenu: _openMenu,
            bell: _bell(),
            menuBadge: widget.items.fold(0, (n, it) => n + it.badge),
            child: page);
    }
    return Scaffold(
      key: _scaffold,
      drawer: screen.isCompact ? _drawer() : null,
      endDrawer: widget.notificationPanel,
      body: body,
    );
  }
}
