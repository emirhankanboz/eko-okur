import 'package:flutter/material.dart';

import 'core.dart';

/// Duyarlı (responsive) yerleşim yardımcıları (2026-12-05).
///
/// İki ayrı ölçü kullanılır:
/// * **Ekran sınıfı** PENCERE genişliğinden belirlenir ([screenClassOf]): gezinme biçimi (açılır menü / yan menü),
///   üst çubuk, dokunma hedefi yoğunluğu ve pencere kenar boşlukları.
/// * **Bileşen yerleşimi** KULLANILABİLİR içerik genişliğinden belirlenir (`LayoutBuilder`): tablo mu kart mı,
///   kaç sütun, düğmeler yan yana mı alt alta mı.
///
/// Bilgisayar ([ScreenClass.expanded], ≥ 1024 px) görünümü bu değişiklikten önceki tasarımla aynıdır.
enum ScreenClass { compact, medium, expanded }

/// Telefon üst sınırı (bu değerin altı telefon).
const double compactBreakpoint = 600;

/// Bilgisayar alt sınırı (bu değer ve üstü bilgisayar; aradaki tablet).
const double expandedBreakpoint = 1024;

/// Dokunmatik kullanım için en küçük hedef boyutu (Material yönergesi).
const double minTouchTarget = 48;

ScreenClass screenClassForWidth(double width) => width < compactBreakpoint
    ? ScreenClass.compact
    : width < expandedBreakpoint
        ? ScreenClass.medium
        : ScreenClass.expanded;

ScreenClass screenClassOf(BuildContext context) => screenClassForWidth(MediaQuery.sizeOf(context).width);

extension ScreenClassX on ScreenClass {
  bool get isCompact => this == ScreenClass.compact;
  bool get isExpanded => this == ScreenClass.expanded;
}

/// Sayfa kenar boşluğu: telefonda daha dar, diğerlerinde sayfanın kendi değeri ([wide]).
double pagePadding(BuildContext context, {double wide = 16}) => screenClassOf(context).isCompact ? 12 : wide;

/// Bilgisayar dışındaki ekranlarda dokunmatik kullanıma uygun tema ayarları. Bilgisayarda tema DEĞİŞMEZ.
/// Renkler, yazı tipleri ve köşe yuvarlaklıkları aynıdır; yalnızca dokunma hedefi/yoğunluk ve pencere kenar
/// boşlukları uyarlanır.
ThemeData adaptiveAdminTheme(ThemeData base, ScreenClass screen) {
  if (screen.isExpanded) return base;
  return base.copyWith(
    materialTapTargetSize: MaterialTapTargetSize.padded,
    visualDensity: VisualDensity.standard,
    dialogTheme: base.dialogTheme.copyWith(
      insetPadding: screen.isCompact
          ? const EdgeInsets.symmetric(horizontal: 12, vertical: 16)
          : const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
    ),
  );
}

/// `MaterialApp.builder` için: uyarlanmış temayı HER ZAMAN aynı yerde sarar (pencere boyutu değişince ağaç yapısı
/// değişmez → açık sayfa, filtreler ve form verileri korunur).
Widget adaptiveThemeBuilder(BuildContext context, Widget? child) => Theme(
      data: adaptiveAdminTheme(Theme.of(context), screenClassOf(context)),
      child: child ?? const SizedBox(),
    );

/// Kabuğun (AdminScaffold) sayfalara verdiği bilgi: ekran sınıfı, telefonda menüyü açma ve (bilgisayar dışında)
/// sayfa başlık çubuğuna eklenecek bildirim zili. Bilgisayarda zil kabuğun üst çubuğundadır.
class AdminChrome extends InheritedWidget {
  final ScreenClass screen;
  final VoidCallback? openMenu;
  final Widget? bell;

  /// Telefonda menü düğmesindeki sayaç (ör. bekleyen kitaplar) — menü kapalıyken de görünür.
  final int menuBadge;
  const AdminChrome({
    super.key,
    required this.screen,
    this.openMenu,
    this.bell,
    this.menuBadge = 0,
    required super.child,
  });

  static AdminChrome? maybeOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<AdminChrome>();

  @override
  bool updateShouldNotify(AdminChrome old) =>
      old.screen != screen || old.openMenu != openMenu || old.bell != bell || old.menuBadge != menuBadge;
}

/// Panel sayfalarının ortak iskeleti. Bilgisayarda (veya kabuk dışında, ör. ayrıntı sayfası) önceki
/// `Scaffold(appBar: AppBar(title, actions))` yapısının aynısıdır. Telefon ve tablette kabuğun ayrı üst çubuğu
/// kaldırılır; tek başlık çubuğuna menü düğmesi (telefon) ve bildirim zili eklenir.
class AdminPage extends StatelessWidget {
  final String title;
  final List<Widget>? actions;
  final Widget? floatingActionButton;
  final Widget body;
  const AdminPage({super.key, required this.title, this.actions, this.floatingActionButton, required this.body});

  @override
  Widget build(BuildContext context) {
    final chrome = AdminChrome.maybeOf(context);
    if (chrome == null || chrome.screen.isExpanded) {
      return Scaffold(
        appBar: AppBar(title: Text(title), actions: actions),
        floatingActionButton: floatingActionButton,
        body: body,
      );
    }
    final compact = chrome.screen.isCompact;
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: chrome.openMenu == null
            ? null
            : IconButton(
                key: const Key('admin-menu-button'),
                tooltip: 'Menüyü aç',
                icon: Badge(
                  key: const Key('menu-badge'),
                  isLabelVisible: chrome.menuBadge > 0,
                  label: Text('${chrome.menuBadge}'),
                  backgroundColor: C.danger,
                  child: const Icon(Icons.menu_rounded),
                ),
                onPressed: chrome.openMenu,
              ),
        titleSpacing: compact ? 4 : null,
        title: Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: compact
              ? const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: C.text, letterSpacing: -0.3)
              : null,
        ),
        actions: [...?actions, if (chrome.bell != null) chrome.bell!, const SizedBox(width: 4)],
      ),
      floatingActionButton: floatingActionButton,
      body: body,
    );
  }
}

/// Seçenek çubuğu (durum/kategori filtresi). Geniş alanda önceki `SegmentedButton` aynen; dar alanda (telefon)
/// yatay taşma/kaydırma yerine alt satıra geçen seçim çipleri.
class AdaptiveChoiceBar<T> extends StatelessWidget {
  final List<(T, String)> options;
  final T selected;
  final ValueChanged<T> onSelected;

  /// Bu genişliğin altında çiplere geçilir (SegmentedButton'ın sığmadığı yaklaşık genişlik).
  final double segmentedMinWidth;
  final String keyPrefix;
  const AdaptiveChoiceBar({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
    required this.segmentedMinWidth,
    this.keyPrefix = 'choice',
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      if (c.maxWidth >= segmentedMinWidth) {
        return SegmentedButton<T>(
          segments: [for (final (v, l) in options) ButtonSegment(value: v, label: Text(l))],
          selected: {selected},
          onSelectionChanged: (v) => onSelected(v.first),
        );
      }
      return Wrap(spacing: 8, runSpacing: 4, children: [
        for (final (v, l) in options)
          ChoiceChip(
            key: Key('$keyPrefix-$v'),
            label: Text(l),
            selected: v == selected,
            onSelected: (_) => onSelected(v),
          ),
      ]);
    });
  }
}

/// Etiket–değer satırı: genişte yan yana (sabit etiket genişliği), dar alanda alt alta.
class InfoRow extends StatelessWidget {
  final String label;
  final Widget value;
  final double labelWidth;

  /// Bu kullanılabilir genişliğin altında etiket üstte, değer altta gösterilir.
  final double stackBelow;
  final EdgeInsets padding;
  const InfoRow({
    super.key,
    required this.label,
    required this.value,
    required this.labelWidth,
    this.stackBelow = 480,
    this.padding = const EdgeInsets.symmetric(vertical: 3),
  });

  @override
  Widget build(BuildContext context) {
    final l = Text(label, style: const TextStyle(color: C.text2));
    return Padding(
      padding: padding,
      child: LayoutBuilder(builder: (context, c) {
        if (c.maxWidth < stackBelow) {
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [l, const SizedBox(height: 2), value]);
        }
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: labelWidth, child: l),
          Expanded(child: value),
        ]);
      }),
    );
  }
}

/// Kart içi işlem düğmeleri: genişte önceki gibi yan yana (`Wrap`), dar alanda (telefon) tam genişlikte, alt alta
/// ve en az 48 px yüksekliğinde. Düğmelerin kendisi (anahtar, onay mekanizması) değişmez.
class ActionGroup extends StatelessWidget {
  final List<Widget> children;

  /// Bu kullanılabilir genişliğin altında düğmeler tam genişliğe yayılır.
  final double stackBelow;
  final WrapAlignment alignment;
  final double spacing;
  const ActionGroup({
    super.key,
    required this.children,
    this.stackBelow = 420,
    this.alignment = WrapAlignment.start,
    this.spacing = 8,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      if (c.maxWidth < stackBelow) {
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            ConstrainedBox(constraints: const BoxConstraints(minHeight: minTouchTarget), child: children[i]),
          ],
        ]);
      }
      return Wrap(spacing: spacing, runSpacing: spacing, alignment: alignment, children: children);
    });
  }
}

/// Mobil kayıt kartındaki küçük "etiket: değer" kutucuğu (tablo sütunlarının karşılığı).
class StatPill extends StatelessWidget {
  final String label;
  final String value;
  const StatPill({super.key, required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(color: C.surfaceAlt, borderRadius: BorderRadius.circular(10)),
        child: Text.rich(
          TextSpan(children: [
            TextSpan(text: '$label: ', style: const TextStyle(color: C.text2)),
            TextSpan(text: value, style: const TextStyle(fontWeight: FontWeight.w700, color: C.text)),
          ]),
          style: const TextStyle(fontSize: 13.5),
        ),
      );
}
