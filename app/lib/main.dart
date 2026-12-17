import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

import 'core/account_cleanup.dart';
import 'core/env.dart';
import 'core/firebase_init.dart';
import 'core/l10n.dart';
import 'core/locale_controller.dart';
import 'core/remember_me.dart';
import 'core/theme.dart';
import 'features/splash/splash_screen.dart';
import 'services/session.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Gömülü yazı tipleri: Google'dan çalışma anında indirme kapalı + OFL lisansları lisans sayfasına.
  AppTheme.lockBundledFonts();
  AppTheme.registerFontLicenses();
  await initializeDateFormatting('tr_TR');
  await initializeDateFormatting('en_GB');
  await initFirebase();
  // "Beni Hatırla" kapalıysa önceki oturumdan kalan kullanıcıyı hiçbir ekran çizilmeden
  // sessizce çıkış yaptırır (bkz. core/remember_me.dart).
  // Hesap silme sonrası cihaz önbelleği temizliğinin ikinci katmanı: Firestore HİÇ kullanılmadan önce
  // (bekleyen işaret yoksa hiçbir şey yapmaz; bkz. account_cleanup.dart).
  await AccountDataCleanup.runPendingAtColdStart();
  await RememberMe.enforceAtColdStart();
  final themeController = await ThemeController.load();
  // Dil tercihi de runApp öncesinde yüklenir: açılışta yanlış dil bir an bile görünmez.
  final localeController = await LocaleController.load();
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AppSession()),
        ChangeNotifierProvider.value(value: themeController),
        ChangeNotifierProvider.value(value: localeController),
      ],
      child: const EkoOkurApp(),
    ),
  );
}

class EkoOkurApp extends StatelessWidget {
  const EkoOkurApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Eko Okur',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: context.watch<ThemeController>().mode,
      builder: (context, child) {
        final scoped = EkoThemeScope(child: child ?? const SizedBox());
        // Debug/profile derlemesi CANLI Firebase'e bağlıysa her ekranda görünür uyarı şeridi.
        if (!Env.showLiveBanner) return scoped;
        return Banner(
          message: 'CANLI',
          location: BannerLocation.topEnd,
          color: const Color(0xFFC62828),
          textDirection: TextDirection.ltr,
          layoutDirection: TextDirection.ltr,
          child: scoped,
        );
      },
      // Dil yalnızca LocaleController'dan okunur (varsayılan Türkçe). MaterialApp yeniden
      // oluşturulmaz (anahtar yok) → dil değişiminde Navigator/oturum/form durumu korunur.
      locale: context.watch<LocaleController>().locale,
      supportedLocales: LocaleController.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const SplashScreen(),
    );
  }
}
