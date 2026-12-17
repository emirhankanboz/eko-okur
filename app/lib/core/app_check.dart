import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter/foundation.dart';

import 'env.dart';

/// Firebase App Check (2026-12-05) — YALNIZCA ALTYAPI, VARSAYILAN KAPALI.
///
/// - İstemci App Check'i YALNIZCA `--dart-define=APP_CHECK=true` ile derlenen sürümlerde etkinleşir. Bayraksız derlemeler
///   (mevcut kapalı test APK'sı dahil) hiçbir App Check isteği yapmaz → davranış aynen sürer.
/// - Emulator modunda (USE_EMULATOR) ASLA etkinleşmez (emulator App Check doğrulamaz).
/// - Sağlayıcılar: release → Android Play Integrity / iOS App Attest (+DeviceCheck yedeği); debug/profile → debug sağlayıcı.
///   Release derlemesinde debug sağlayıcı ve debug token KULLANILAMAZ (fail-closed).
/// - Debug token yalnızca debug/profile için `--dart-define=APP_CHECK_DEBUG_TOKEN=...` ile verilebilir; Git'e, loglara ve
///   release derlemesine GİRMEZ. Verilmezse SDK cihaza özgü token üretip logcat'e yazar (Console > App Check > debug token).
/// - ZORUNLULUK burada DEĞİL: Console (Firestore/Storage) ve Functions `APP_CHECK_ENFORCE` ile ayrıca açılır (şu an kapalı).
enum AppCheckMode { off, debug, platformAttestation }

class AppCheckConfig {
  static const bool enabled = bool.fromEnvironment('APP_CHECK', defaultValue: false);
  static const String debugToken = String.fromEnvironment('APP_CHECK_DEBUG_TOKEN', defaultValue: '');
}

/// Saf karar fonksiyonu (birim testleri doğrudan çağırır).
AppCheckMode resolveAppCheckMode({
  required FirebaseTarget target,
  required bool enabled,
  required bool isRelease,
  required bool isWeb,
  required String debugToken,
}) {
  if (isRelease && debugToken.isNotEmpty) {
    // Geliştiriciye yönelik yapılandırma hatası (arayüz metni değil).
    throw StateError('App Check debug token (APP_CHECK_DEBUG_TOKEN) cannot be used in a release build.');
  }
  if (target == FirebaseTarget.emulator || !enabled || isWeb) return AppCheckMode.off;
  return isRelease ? AppCheckMode.platformAttestation : AppCheckMode.debug;
}

/// `Firebase.initializeApp`'ten HEMEN sonra çağrılır.
Future<void> activateAppCheck(FirebaseTarget target) async {
  final mode = resolveAppCheckMode(
    target: target,
    enabled: AppCheckConfig.enabled,
    isRelease: kReleaseMode,
    isWeb: kIsWeb,
    debugToken: AppCheckConfig.debugToken,
  );
  switch (mode) {
    case AppCheckMode.off:
      return;
    case AppCheckMode.debug:
      final token = AppCheckConfig.debugToken.isEmpty ? null : AppCheckConfig.debugToken;
      await FirebaseAppCheck.instance.activate(
        providerAndroid: AndroidDebugProvider(debugToken: token),
        providerApple: AppleDebugProvider(debugToken: token),
      );
    case AppCheckMode.platformAttestation:
      await FirebaseAppCheck.instance.activate(
        providerAndroid: const AndroidPlayIntegrityProvider(),
        providerApple: const AppleAppAttestWithDeviceCheckFallbackProvider(),
      );
  }
}
