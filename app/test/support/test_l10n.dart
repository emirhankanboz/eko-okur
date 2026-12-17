import 'package:eko_okur/core/l10n.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

/// Testlerdeki MaterialApp'lerin gerçek uygulamayla (main.dart) AYNI yerelleştirme
/// delegelerini kullanması için ortak liste.
const ekoTestLocalizationsDelegates = <LocalizationsDelegate<dynamic>>[
  AppLocalizations.delegate,
  GlobalMaterialLocalizations.delegate,
  GlobalWidgetsLocalizations.delegate,
  GlobalCupertinoLocalizations.delegate,
];
