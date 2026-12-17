import 'package:flutter/widgets.dart';

import '../l10n/app_localizations.dart';

export '../l10n/app_localizations.dart';

/// Şablon dil (Türkçe) metinleri. `context` olmayan yardımcılarda (ör. paylaşım kartı içeriği,
/// form doğrulayıcıları) dil verilmezse geriye uyumlu varsayılan olarak kullanılır.
final AppLocalizations templateL10n = lookupAppLocalizations(const Locale('tr'));

extension EkoL10n on BuildContext {
  /// Seçili dildeki metinler: `context.l10n.homeGreeting(name)`.
  ///
  /// Uygulamanın `MaterialApp`'i her zaman yerelleştirme delegelerini içerir. Delegesi olmayan bir
  /// ağaçta (ör. eski bir widget testi) çökmek yerine şablon dil olan Türkçeye döner.
  AppLocalizations get l10n => AppLocalizations.of(this) ?? lookupAppLocalizations(const Locale('tr'));
}

/// Firebase Auth e-postalarının (doğrulama, şifre sıfırlama) dili — seçili uygulama diline göre.
/// Yalnızca `setLanguageCode` değerini belirler; oturum/güvenlik davranışı değişmez.
/// Desteklenmeyen bir dil eklenirse şablon dil olan Türkçe kullanılır.
String authEmailLanguageCode(AppLocalizations l) => l.localeName.startsWith('en') ? 'en' : 'tr';
