import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/foundation.dart' show LicenseEntryWithLineBreaks, LicenseRegistry;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Eko Okur tasarım sistemi (DECISIONS.md D-24).
///
/// Renkler ANLAMSAL görevlere göre tanımlanır; yeşil marka rengidir ama tek renk değildir:
/// - brand (zümrüt)   → ana eylemler, seçili durumlar, başarı
/// - gold (amber)     → XP, ödül, rozet
/// - coral (mercan)   → seri / motivasyon vurgusu
/// - info (mavi)      → bilgi, harita, çevre etkisi verileri
/// - danger / warning → hata / uyarı
/// Yüzeyler nötr (sıcak beyaz / antrasit) tutulur; her kart farklı renk değildir.
@immutable
class EkoPalette {
  final Brightness brightness;
  final Color background;
  final Color surface;
  final Color surfaceAlt;
  final Color border;
  final Color text;
  final Color textSecondary;
  final Color textMuted;
  final Color brand;
  final Color brandStrong;
  final Color brandSoft;
  final Color onBrand;
  final Color gold;
  final Color goldSoft;
  final Color coral;
  final Color coralSoft;
  final Color info;
  final Color infoSoft;
  final Color danger;
  final Color dangerSoft;
  final Color warning;
  final Color warningSoft;
  final Color shadow;

  const EkoPalette({
    required this.brightness,
    required this.background,
    required this.surface,
    required this.surfaceAlt,
    required this.border,
    required this.text,
    required this.textSecondary,
    required this.textMuted,
    required this.brand,
    required this.brandStrong,
    required this.brandSoft,
    required this.onBrand,
    required this.gold,
    required this.goldSoft,
    required this.coral,
    required this.coralSoft,
    required this.info,
    required this.infoSoft,
    required this.danger,
    required this.dangerSoft,
    required this.warning,
    required this.warningSoft,
    required this.shadow,
  });

  bool get isDark => brightness == Brightness.dark;

  /// Açık tema: sıcak beyaz zemin, yumuşak gri yüzeyler, antrasit metin, ölçülü zümrüt.
  static const light = EkoPalette(
    brightness: Brightness.light,
    background: Color(0xFFF7F5F0),
    surface: Color(0xFFFFFFFF),
    surfaceAlt: Color(0xFFF0EDE6),
    border: Color(0xFFE7E2D8),
    text: Color(0xFF1D2321),
    textSecondary: Color(0xFF5E6864),
    textMuted: Color(0xFF8A928E),
    brand: Color(0xFF1E7A57),
    brandStrong: Color(0xFF155F43),
    brandSoft: Color(0xFFE1F0E8),
    onBrand: Color(0xFFFFFFFF),
    gold: Color(0xFFB7791F),
    goldSoft: Color(0xFFFBF0DA),
    coral: Color(0xFFD9573F),
    coralSoft: Color(0xFFFBE6E0),
    info: Color(0xFF2F6CB3),
    infoSoft: Color(0xFFE3EDF8),
    danger: Color(0xFFC4392F),
    dangerSoft: Color(0xFFF9E1DE),
    warning: Color(0xFFB86E0B),
    warningSoft: Color(0xFFFCEBD3),
    shadow: Color(0x1A1D2321),
  );

  /// Koyu tema: yumuşak kömür zemin, katmanlı koyu yüzeyler, okunaklı açık metin.
  static const dark = EkoPalette(
    brightness: Brightness.dark,
    background: Color(0xFF111413),
    surface: Color(0xFF1A1E1C),
    surfaceAlt: Color(0xFF232826),
    border: Color(0xFF2D3330),
    text: Color(0xFFECEFED),
    textSecondary: Color(0xFFA3ACA8),
    textMuted: Color(0xFF7A8380),
    brand: Color(0xFF4DBB8A),
    brandStrong: Color(0xFF7ED6AE),
    brandSoft: Color(0xFF1C3328),
    onBrand: Color(0xFF07130D),
    gold: Color(0xFFE8B550),
    goldSoft: Color(0xFF3A2F18),
    coral: Color(0xFFF08B70),
    coralSoft: Color(0xFF3B231D),
    info: Color(0xFF7CA9E3),
    infoSoft: Color(0xFF1C2A3B),
    danger: Color(0xFFEF7D72),
    dangerSoft: Color(0xFF3A1F1C),
    warning: Color(0xFFF0A955),
    warningSoft: Color(0xFF3A2A16),
    shadow: Color(0x66000000),
  );

  static EkoPalette of(Brightness b) => b == Brightness.dark ? dark : light;
}

/// Uygulamanın her yerinde kullanılan anlamsal renkler. Değerler o an etkin olan temanın
/// paletinden okunur; tema değişince [EkoThemeScope] tüm ağacı yeniden çizer.
/// (Eski adlar geriye dönük uyumluluk için korunmuştur.)
class AppColors {
  AppColors._();
  static EkoPalette _p = EkoPalette.dark;
  static EkoPalette get palette => _p;

  /// Yalnızca [EkoThemeScope] ve testler tarafından çağrılır.
  static void use(EkoPalette p) => _p = p;

  /// Renklerini bu sınıftan okuyan bir widget'ı tema (açık/koyu) değişimine bağlar (2026-11-28).
  ///
  /// Gerekli olduğu yerler: (1) `const` oluşturulan widget'lar (ör. [NotificationDot], dil seçici) — üst widget
  /// yeniden derlense de aynı sabit örnek ATLANIR; (2) `Navigator` ile açılan sayfaların kökü — sayfa içeriği
  /// rota tarafından önbelleğe alınır ve "Sistem" modunda cihaz teması değişince yeniden derlenmez. Bu çağrı
  /// [EkoThemeScope]'un palet bildirimine bağımlılık kaydeder: bağımlı widget YALNIZCA açık/koyu gerçekten
  /// değiştiğinde (geçiş animasyonunun her karesinde değil) bir kez yeniden derlenir. `Theme.of(context)`'ten
  /// farkı budur (o, geçişin her karesinde yeniden derletir; canlı veri akışlarını gereksiz yere yeniden bağlar).
  /// Kapsam: `test/theme_switch_audit_test.dart`.
  static void watch(BuildContext context) => context.dependOnInheritedWidgetOfExactType<_EkoPaletteScope>();

  static Color get background => _p.background;
  static Color get card => _p.surface;
  static Color get surfaceAlt => _p.surfaceAlt;
  static Color get cardBorder => _p.border;
  static Color get primary => _p.brand;
  static Color get primarySoft => _p.brandSoft;
  static Color get onPrimary => _p.onBrand;

  /// Marka rengindeki metin/ikonlar (eski "accent").
  static Color get accent => _p.brandStrong;
  static Color get text => _p.text;
  static Color get textSecondary => _p.textSecondary;
  static Color get textMuted => _p.textMuted;
  static Color get danger => _p.danger;
  static Color get dangerSoft => _p.dangerSoft;
  static Color get warning => _p.warning;
  static Color get warningSoft => _p.warningSoft;
  static Color get gold => _p.gold;
  static Color get goldSoft => _p.goldSoft;
  static Color get coral => _p.coral;
  static Color get coralSoft => _p.coralSoft;
  static Color get info => _p.info;
  static Color get infoSoft => _p.infoSoft;
  static Color get streakStart => _p.coral;
  static Color get streakEnd => _p.gold;
}

/// Ölçü sistemi: köşe yarıçapları, boşluklar, gölgeler.
class EkoRadius {
  static const sm = 10.0;
  static const md = 16.0;
  static const lg = 22.0;
  static const xl = 28.0;
}

class EkoSpace {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 20.0;
  static const xxl = 28.0;
}

List<BoxShadow> ekoShadow([double strength = 1]) => [
      BoxShadow(
        color: AppColors.palette.shadow.withValues(alpha: AppColors.palette.shadow.a * strength),
        blurRadius: 24,
        offset: const Offset(0, 8),
        spreadRadius: -8,
      ),
    ];

class AppTheme {
  AppTheme._();

  /// Testlerde Inter/Manrope yüklemesini kapatmak için (varsayılan yazı tipi kullanılır).
  static bool useGoogleFonts = true;

  /// Inter ve Manrope uygulamaya GÖMÜLÜDÜR (`assets/google_fonts/`, SIL OFL 1.1; 2026-11-28). Çalışma anında
  /// Google sunucularından indirme KAPALI: dosya bulunamazsa paket ağa çıkmaz, hata verir (testle denetlenir).
  /// Dosyalar paketin daha önce indirdiği dosyalarla birebir aynıdır (SHA-256) → görünüm değişmez.
  static void lockBundledFonts() => GoogleFonts.config.allowRuntimeFetching = false;

  /// Yazı tipi lisanslarını Flutter lisans sayfasına (showLicensePage) ekler. Uygulama açılışında bir kez çağrılır.
  static void registerFontLicenses() {
    LicenseRegistry.addLicense(() async* {
      for (final f in const ['Inter', 'Manrope']) {
        final text = await rootBundle.loadString('assets/google_fonts/OFL-$f.txt');
        yield LicenseEntryWithLineBreaks([f], text);
      }
    });
  }

  static ThemeData light() => build(EkoPalette.light);
  static ThemeData dark() => build(EkoPalette.dark);

  static ThemeData build(EkoPalette p) {
    final scheme = ColorScheme(
      brightness: p.brightness,
      primary: p.brand,
      onPrimary: p.onBrand,
      primaryContainer: p.brandSoft,
      onPrimaryContainer: p.brandStrong,
      secondary: p.gold,
      onSecondary: p.isDark ? const Color(0xFF1A1407) : Colors.white,
      secondaryContainer: p.goldSoft,
      onSecondaryContainer: p.gold,
      tertiary: p.info,
      onTertiary: Colors.white,
      tertiaryContainer: p.infoSoft,
      onTertiaryContainer: p.info,
      error: p.danger,
      onError: Colors.white,
      errorContainer: p.dangerSoft,
      onErrorContainer: p.danger,
      surface: p.surface,
      onSurface: p.text,
      onSurfaceVariant: p.textSecondary,
      surfaceContainerLowest: p.background,
      surfaceContainerLow: p.surface,
      surfaceContainer: p.surface,
      surfaceContainerHigh: p.surfaceAlt,
      surfaceContainerHighest: p.surfaceAlt,
      outline: p.border,
      outlineVariant: p.border,
      shadow: p.shadow,
      scrim: Colors.black54,
      inverseSurface: p.text,
      onInverseSurface: p.background,
      inversePrimary: p.brandSoft,
    );
    final base = ThemeData(useMaterial3: true, colorScheme: scheme, brightness: p.brightness);
    final baseText = base.textTheme.apply(bodyColor: p.text, displayColor: p.text);
    lockBundledFonts(); // GoogleFonts çağrılarından ÖNCE: ağdan indirme asla denenmez.
    final body = useGoogleFonts ? GoogleFonts.interTextTheme(baseText) : baseText;
    final heading = useGoogleFonts ? GoogleFonts.manropeTextTheme(baseText) : baseText;
    TextStyle? h(TextStyle? s, FontWeight w, [double spacing = -0.2]) =>
        s?.copyWith(fontWeight: w, letterSpacing: spacing, color: p.text);
    final textTheme = body.copyWith(
      displayLarge: h(heading.displayLarge, FontWeight.w800, -1),
      displayMedium: h(heading.displayMedium, FontWeight.w800, -0.8),
      displaySmall: h(heading.displaySmall, FontWeight.w800, -0.6),
      headlineLarge: h(heading.headlineLarge, FontWeight.w800, -0.6),
      headlineMedium: h(heading.headlineMedium, FontWeight.w800, -0.4),
      headlineSmall: h(heading.headlineSmall, FontWeight.w700, -0.3),
      titleLarge: h(heading.titleLarge, FontWeight.w700),
      titleMedium: h(heading.titleMedium, FontWeight.w700, -0.1),
      titleSmall: h(heading.titleSmall, FontWeight.w700, 0),
      bodyMedium: body.bodyMedium?.copyWith(height: 1.45),
      bodySmall: body.bodySmall?.copyWith(color: p.textSecondary, height: 1.4),
      labelLarge: body.labelLarge?.copyWith(fontWeight: FontWeight.w700),
    );
    final headingFont = useGoogleFonts ? GoogleFonts.manrope().fontFamily : null;
    final radius = BorderRadius.circular(EkoRadius.md);
    OutlineInputBorder border(Color c, [double w = 1]) =>
        OutlineInputBorder(borderRadius: radius, borderSide: BorderSide(color: c, width: w));

    return base.copyWith(
      scaffoldBackgroundColor: p.background,
      canvasColor: p.background,
      textTheme: textTheme,
      dividerColor: p.border,
      appBarTheme: AppBarTheme(
        backgroundColor: p.background,
        surfaceTintColor: Colors.transparent,
        foregroundColor: p.text,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
            fontFamily: headingFont, fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.4, color: p.text),
      ),
      cardTheme: CardThemeData(
        color: p.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(EkoRadius.lg),
          side: BorderSide(color: p.border),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.isDark ? p.surface : p.surface,
        labelStyle: TextStyle(color: p.textSecondary),
        floatingLabelStyle: TextStyle(color: p.brandStrong, fontWeight: FontWeight.w600),
        hintStyle: TextStyle(color: p.textMuted),
        helperStyle: TextStyle(color: p.textSecondary),
        prefixIconColor: p.textSecondary,
        border: border(p.border),
        enabledBorder: border(p.border),
        focusedBorder: border(p.brand, 1.6),
        errorBorder: border(p.danger),
        focusedErrorBorder: border(p.danger, 1.6),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: p.brand,
          foregroundColor: p.onBrand,
          disabledBackgroundColor: p.surfaceAlt,
          disabledForegroundColor: p.textMuted,
          minimumSize: const Size.fromHeight(52),
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(EkoRadius.md)),
          textStyle: TextStyle(fontFamily: headingFont, fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: p.text,
          side: BorderSide(color: p.border),
          minimumSize: const Size.fromHeight(48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(EkoRadius.md)),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: p.brandStrong,
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
          minimumSize: const Size(48, 44),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(foregroundColor: p.text, minimumSize: const Size(44, 44)),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: p.brand,
        foregroundColor: p.onBrand,
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(EkoRadius.lg)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 68,
        indicatorColor: p.brandSoft,
        indicatorShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => TextStyle(
            fontSize: 12,
            fontWeight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w600,
            color: s.contains(WidgetState.selected) ? p.text : p.textSecondary,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(color: s.contains(WidgetState.selected) ? p.brandStrong : p.textSecondary),
        ),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: p.text,
        unselectedLabelColor: p.textSecondary,
        indicatorColor: p.brand,
        dividerColor: p.border,
        indicatorSize: TabBarIndicatorSize.label,
        labelStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: p.isDark ? p.surfaceAlt : p.text,
        contentTextStyle: TextStyle(color: p.isDark ? p.text : p.background, fontWeight: FontWeight.w500),
        actionTextColor: p.isDark ? p.brandStrong : p.brandSoft,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(EkoRadius.md)),
        elevation: 0,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(EkoRadius.xl)),
        titleTextStyle: TextStyle(fontFamily: headingFont, fontSize: 20, fontWeight: FontWeight.w800, color: p.text),
        contentTextStyle: TextStyle(color: p.textSecondary, fontSize: 15, height: 1.45),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: p.border,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(EkoRadius.xl))),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: p.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(EkoRadius.md), side: BorderSide(color: p.border)),
      ),
      listTileTheme: ListTileThemeData(iconColor: p.textSecondary, textColor: p.text),
      dividerTheme: DividerThemeData(color: p.border, thickness: 1, space: 1),
      chipTheme: ChipThemeData(
        backgroundColor: p.surface,
        selectedColor: p.brandSoft,
        side: BorderSide(color: p.border),
        labelStyle: TextStyle(color: p.text, fontWeight: FontWeight.w600),
        secondaryLabelStyle: TextStyle(color: p.brandStrong, fontWeight: FontWeight.w700),
        checkmarkColor: p.brandStrong,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(EkoRadius.sm)),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          selectedBackgroundColor: p.brandSoft,
          selectedForegroundColor: p.brandStrong,
          foregroundColor: p.textSecondary,
          side: BorderSide(color: p.border),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? p.onBrand : p.textMuted),
        trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? p.brand : p.surfaceAlt),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
      sliderTheme: SliderThemeData(activeTrackColor: p.brand, thumbColor: p.brand, inactiveTrackColor: p.surfaceAlt),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: p.brand, linearTrackColor: p.surfaceAlt),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? p.brand : null),
        checkColor: WidgetStateProperty.all(p.onBrand),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(color: p.text, borderRadius: BorderRadius.circular(8)),
        textStyle: TextStyle(color: p.background, fontSize: 12),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      }),
    );
  }
}

/// Kullanıcının tema tercihi. İlk açılışta sistem teması; elle seçim kalıcıdır ve önceliklidir.
class ThemeController extends ChangeNotifier {
  static const prefsKey = 'eko_theme_mode';
  ThemeMode _mode;
  ThemeController([this._mode = ThemeMode.system]);

  ThemeMode get mode => _mode;

  /// Kayıtlı tercihi yükler (yoksa sistem teması).
  static Future<ThemeController> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return ThemeController(_parse(prefs.getString(prefsKey)));
    } catch (_) {
      return ThemeController();
    }
  }

  static ThemeMode _parse(String? v) => switch (v) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };

  /// Etkin parlaklık (sistem modunda cihazın temasına göre).
  Brightness effectiveBrightness(Brightness platform) => switch (_mode) {
        ThemeMode.light => Brightness.light,
        ThemeMode.dark => Brightness.dark,
        ThemeMode.system => platform,
      };

  Future<void> setMode(ThemeMode m) async {
    if (m == _mode) return;
    _mode = m;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(prefsKey, m.name);
    } catch (_) {
      // Tercih kaydedilemese de tema bu oturumda uygulanır.
    }
  }

  /// Güneş/ay butonu: şu an görünen temanın tersine geçer ve bunu elle seçim olarak kaydeder.
  Future<void> toggle(Brightness current) =>
      setMode(current == Brightness.dark ? ThemeMode.light : ThemeMode.dark);
}

/// MaterialApp.builder içinde kullanılır: etkin temanın paletini [AppColors]'a uygular.
///
/// Önceki sürüm, tema değiştiğinde tüm widget ağacını (`Element.visitChildren` ile) elle
/// `markNeedsBuild()` yaparak zorluyordu. Bu, özellikle Chrome'da hissedilen "kasma"nın asıl
/// sebebiydi: hem tüm uygulamayı (görünmeyen sekmeler dahil) tek seferde yeniden derliyor hem de
/// bunu ayrı bir `postFrameCallback` ile BİR FRAME SONRA tetikleyerek art arda iki tam yeniden
/// çizim geçişine yol açıyordu. Gerçek sebep debug modu değildi; her tema değişiminde gerçekten
/// gereksiz, büyük ve geç tetiklenen bir çalışmaydı.
///
/// Flutter, bir üst widget zaten `Theme.of(context)`'e bağımlıysa (ör. `Scaffold`, `AppBar`) alt
/// ağacı normal şekilde AYNI frame'de yeniden derler; bu yüzden ek zorlamaya gerek yoktur.
/// Tek istisna: `const` olarak önbelleğe alınıp `IndexedStack`/`TabBarView` gibi kalıcı
/// kapsayıcılarda tutulan widget'lar (ör. ana sekmeler) — bunlar üst widget'ın derlenmesi
/// sırasında Dart'ın sabit değer eşitliği nedeniyle atlanır. Çözüm, bu widget'ları `const`
/// yapmamaktır (bkz. `HomeShellState._defaultPages`, `MarketScreen` ve `FriendsScreen`
/// sekmeleri); böylece tema değişimi tek bir frame'de, yalnızca gerçekten gereken yerlerde,
/// Flutter'ın kendi (ucuz) mekanizmasıyla yayılır.
class EkoThemeScope extends StatelessWidget {
  final Widget child;
  const EkoThemeScope({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final palette = EkoPalette.of(Theme.of(context).brightness);
    AppColors.use(palette);
    // [AppColors.watch] kullanan widget'lara yalnızca palet (açık/koyu) değişince bildirilir.
    return _EkoPaletteScope(palette: palette, child: child);
  }
}

/// Etkin paleti taşıyan bildirim katmanı; yalnızca açık↔koyu değişiminde bağımlılarını yeniden derletir.
class _EkoPaletteScope extends InheritedWidget {
  final EkoPalette palette;
  const _EkoPaletteScope({required this.palette, required super.child});

  @override
  bool updateShouldNotify(_EkoPaletteScope oldWidget) => !identical(oldWidget.palette, palette);
}
