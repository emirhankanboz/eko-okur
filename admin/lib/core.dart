import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'app_check.dart';
import 'firebase_options.dart';
import 'firebase_target.dart';
import 'platform/auth_session.dart';

const useEmulator = bool.fromEnvironment('USE_EMULATOR', defaultValue: false);
const allowLiveFirebase = bool.fromEnvironment('ALLOW_LIVE_FIREBASE', defaultValue: false);
const emulatorHost = String.fromEnvironment('EMULATOR_HOST', defaultValue: '127.0.0.1');
/// Yalnızca scripts\build-admin-web.ps1 -Mode emulator verir (bkz. firebase_target.dart kLocalEmulatorReleaseFlag).
const localEmulatorRelease = bool.fromEnvironment(kLocalEmulatorReleaseFlag, defaultValue: false);
/// Firestore ile aynı bölge (gerçek proje veritabanı europe-west3 / Frankfurt'ta).
/// functions/src/config.ts `REGION` ve app/lib/core/env.dart `functionsRegion` ile AYNI olmalı.
const region = 'europe-west3';

/// Debug/profile modunda canlı Firebase'e bağlıyken ekranda "CANLI" şeridi gösterilir.
bool get showLiveBanner => !kReleaseMode && !useEmulator;

Future<void> initFirebase() async {
  // Emulator / canlı ortam karışmasına karşı fail-closed kontrol (bkz. firebase_target.dart).
  final target = resolveFirebaseTarget(
    useEmulator: useEmulator,
    allowLive: allowLiveFirebase,
    isRelease: kReleaseMode,
    localEmulatorRelease: localEmulatorRelease,
    pageHost: Uri.base.host,
  );
  if (target == FirebaseTarget.emulator) {
    const options = FirebaseOptions(
      apiKey: 'demo-api-key',
      appId: '1:1234567890:web:0000000000000000',
      messagingSenderId: '1234567890',
      projectId: 'demo-eko-okur',
      storageBucket: 'demo-eko-okur.appspot.com',
    );
    checkEmulatorProjectId(options.projectId);
    final localRelease = kReleaseMode && localEmulatorRelease;
    if (localRelease) await clearPersistedAuthSession();
    await Firebase.initializeApp(options: options);
    await FirebaseAuth.instance.useAuthEmulator(emulatorHost, 9099);
    // Yerel emulator release derlemesi oturumu tarayıcıda SAKLAMAZ (bkz. platform/auth_session.dart): sayfa
    // yenilenince giriş ekranı açılır; kimlik bilgisi/token hiçbir koşulda gerçek Google uç noktasına gitmez.
    if (localRelease) await FirebaseAuth.instance.setPersistence(Persistence.NONE);
    FirebaseFirestore.instance.useFirestoreEmulator(emulatorHost, 8080);
    FirebaseFunctions.instanceFor(region: region).useFunctionsEmulator(emulatorHost, 5001);
    await FirebaseStorage.instance.useStorageEmulator(emulatorHost, 9199);
  } else {
    final options = DefaultFirebaseOptions.currentPlatform;
    checkLiveProjectId(options.projectId);
    await Firebase.initializeApp(options: options);
    // App Check: varsayılan KAPALI; yalnızca APP_CHECK=true canlı release derlemesinde (bkz. app_check.dart).
    await activateAdminAppCheck(target);
  }
}

class AdminApi {
  static Future<Map<String, dynamic>> call(String name, [Map<String, dynamic>? data]) async {
    try {
      final r = await FirebaseFunctions.instanceFor(region: region).httpsCallable(name).call<dynamic>(data ?? {});
      final v = _cast(r.data);
      return v is Map<String, dynamic> ? v : {'value': v};
    } on FirebaseFunctionsException catch (e) {
      throw Exception(e.message ?? e.code);
    }
  }

  static dynamic _cast(dynamic v) {
    if (v is Map) return v.map((k, val) => MapEntry(k.toString(), _cast(val)));
    if (v is List) return v.map(_cast).toList();
    return v;
  }
}

/// Eko Okur marka paleti (mobil uygulamanın açık temasıyla aynı anlamsal renkler).
class C {
  static const bg = Color(0xFFF7F5F0);
  static const card = Color(0xFFFFFFFF);
  static const surfaceAlt = Color(0xFFF0EDE6);
  static const border = Color(0xFFE7E2D8);
  static const sidebar = Color(0xFF13201A);
  static const primary = Color(0xFF1E7A57);
  static const primarySoft = Color(0xFFE1F0E8);
  static const accent = Color(0xFF155F43);
  static const text = Color(0xFF1D2321);
  static const text2 = Color(0xFF5E6864);
  static const muted = Color(0xFF8A928E);
  static const gold = Color(0xFFB7791F);
  static const goldSoft = Color(0xFFFBF0DA);
  static const info = Color(0xFF2F6CB3);
  static const infoSoft = Color(0xFFE3EDF8);
  static const danger = Color(0xFFC4392F);
  static const dangerSoft = Color(0xFFF9E1DE);
  static const warning = Color(0xFFB86E0B);
  static const warningSoft = Color(0xFFFCEBD3);
}

ThemeData adminTheme() {
  const scheme = ColorScheme(
    brightness: Brightness.light,
    primary: C.primary,
    onPrimary: Colors.white,
    primaryContainer: C.primarySoft,
    onPrimaryContainer: C.accent,
    secondary: C.gold,
    onSecondary: Colors.white,
    tertiary: C.info,
    onTertiary: Colors.white,
    error: C.danger,
    onError: Colors.white,
    surface: C.card,
    onSurface: C.text,
    onSurfaceVariant: C.text2,
    surfaceContainerLowest: C.bg,
    surfaceContainerLow: C.card,
    surfaceContainer: C.card,
    surfaceContainerHigh: C.surfaceAlt,
    surfaceContainerHighest: C.surfaceAlt,
    outline: C.border,
    outlineVariant: C.border,
  );
  final radius = BorderRadius.circular(14);
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: C.bg,
    appBarTheme: const AppBarTheme(
      backgroundColor: C.bg,
      surfaceTintColor: Colors.transparent,
      foregroundColor: C.text,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: C.text, letterSpacing: -0.4),
    ),
    cardTheme: CardThemeData(
      color: C.card,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: C.border)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: C.card,
      border: OutlineInputBorder(borderRadius: radius, borderSide: const BorderSide(color: C.border)),
      enabledBorder: OutlineInputBorder(borderRadius: radius, borderSide: const BorderSide(color: C.border)),
      focusedBorder: OutlineInputBorder(borderRadius: radius, borderSide: const BorderSide(color: C.primary, width: 1.6)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: C.primary,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: radius),
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: C.text,
        side: const BorderSide(color: C.border),
        shape: RoundedRectangleBorder(borderRadius: radius),
      ),
    ),
    navigationRailTheme: const NavigationRailThemeData(
      backgroundColor: C.sidebar,
      indicatorColor: Color(0xFF24382D),
      selectedIconTheme: IconThemeData(color: Color(0xFF7ED6AE)),
      unselectedIconTheme: IconThemeData(color: Color(0xFFA3ACA8)),
      selectedLabelTextStyle: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
      unselectedLabelTextStyle: TextStyle(color: Color(0xFFA3ACA8)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: C.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
    ),
    drawerTheme: const DrawerThemeData(backgroundColor: C.card, surfaceTintColor: Colors.transparent),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: C.text,
      shape: RoundedRectangleBorder(borderRadius: radius),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        selectedBackgroundColor: C.primarySoft,
        selectedForegroundColor: C.accent,
        side: const BorderSide(color: C.border),
      ),
    ),
    dividerTheme: const DividerThemeData(color: C.border),
  );
}

void snack(BuildContext context, String msg, {bool error = false}) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(msg.replaceFirst('Exception: ', '')),
    backgroundColor: error ? C.danger : C.text,
  ));
}

String fmtTs(dynamic v) {
  DateTime? d;
  if (v is Timestamp) d = v.toDate();
  if (v is int) d = DateTime.fromMillisecondsSinceEpoch(v);
  return d == null ? '-' : DateFormat('d MMM y HH:mm', 'tr_TR').format(d);
}

final numFmt = NumberFormat.decimalPattern('tr_TR');
