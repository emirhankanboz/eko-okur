import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Uygulamanın desteklediği bir dil. [code] kalıcı tercih anahtarıdır ve DEĞİŞMEMELİDİR;
/// [nativeName] dilin kendi adıdır (dil seçicide her dilde aynı gösterilir, çevrilmez).
@immutable
class AppLanguage {
  final String code;
  final Locale locale;
  final String nativeName;
  final String shortLabel;
  final String flagAsset;
  const AppLanguage({
    required this.code,
    required this.locale,
    required this.nativeName,
    required this.shortLabel,
    required this.flagAsset,
  });

  @override
  bool operator ==(Object other) => other is AppLanguage && other.code == code;
  @override
  int get hashCode => code.hashCode;
}

/// Seçili arayüz dilini tutar ve cihazda kalıcı olarak saklar. [ThemeController] ile aynı
/// desen (Provider + ChangeNotifier + SharedPreferences); iki tercih birbirinden bağımsızdır.
///
/// - Varsayılan dil her zaman Türkçedir (cihaz dili dikkate alınmaz).
/// - Tercih `runApp` öncesinde [load] ile okunur → açılışta yanlış dil bir an bile görünmez.
/// - Dil değişimi yalnızca `notifyListeners` ile `MaterialApp.locale`'i değiştirir; Navigator,
///   oturum, form ve zamanlayıcı durumları yeniden oluşturulmaz, Firebase sorgusu tetiklenmez.
/// - Yeni dil eklemek: `lib/l10n/app_<kod>.arb` + [supported] listesine bir satır + bayrak görseli.
class LocaleController extends ChangeNotifier {
  static const prefsKey = 'eko_locale';

  static const turkish = AppLanguage(
    code: 'tr',
    locale: Locale('tr', 'TR'),
    nativeName: 'Türkçe',
    shortLabel: 'TR',
    flagAsset: 'assets/flags/flag_tr.png',
  );
  static const english = AppLanguage(
    code: 'en',
    locale: Locale('en', 'GB'),
    nativeName: 'English',
    shortLabel: 'EN',
    flagAsset: 'assets/flags/flag_gb.png',
  );

  /// Menüde gösterilme sırası. İlk eleman varsayılan dildir.
  static const List<AppLanguage> supported = [turkish, english];
  static List<Locale> get supportedLocales => [for (final l in supported) l.locale];

  AppLanguage _language;
  LocaleController([this._language = turkish]);

  AppLanguage get language => _language;
  Locale get locale => _language.locale;

  /// Kayıtlı kodu dile çevirir; bilinmeyen/boş/bozuk değer → Türkçe.
  static AppLanguage byCode(String? code) =>
      supported.firstWhere((l) => l.code == code, orElse: () => turkish);

  /// Kayıtlı tercihi yükler (yoksa veya okunamazsa Türkçe).
  static Future<LocaleController> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return LocaleController(byCode(prefs.getString(prefsKey)));
    } catch (_) {
      return LocaleController();
    }
  }

  Future<void> setLanguage(AppLanguage language) async {
    if (language == _language) return;
    _language = language;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(prefsKey, language.code);
    } catch (_) {
      // Tercih kaydedilemese de dil bu oturumda uygulanır.
    }
  }
}
