import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter/foundation.dart';

import 'firebase_target.dart';

/// Yönetici paneli Firebase App Check (2026-12-05) — YALNIZCA ALTYAPI, VARSAYILAN KAPALI.
///
/// - Yalnızca `--dart-define=APP_CHECK=true` ile derlenen CANLI release panelde etkinleşir; bayraksız derlemeler (bugünkü
///   canlı panel ve yerel emulator paneli) hiçbir App Check isteği yapmaz.
/// - Sağlayıcı: reCAPTCHA Enterprise (Firebase'in yeni entegrasyonlar için önerdiği web sağlayıcısı). Site anahtarı herkese
///   açıktır ve `--dart-define=APP_CHECK_RECAPTCHA_SITE_KEY=...` ile verilir; anahtar yokken APP_CHECK=true derlemesi
///   açılışta açık hatayla durur (sessizce korumasız çalışmaz).
/// - Emulator (yerel release dahil) ve debug/profile oturumlarında ASLA etkinleşmez.
/// - ZORUNLULUK burada DEĞİL: Console ve Functions `APP_CHECK_ENFORCE` ile ayrıca açılır (şu an kapalı).
enum AdminAppCheckMode { off, recaptchaEnterprise }

const bool kAppCheckEnabled = bool.fromEnvironment('APP_CHECK', defaultValue: false);
const String kAppCheckRecaptchaSiteKey = String.fromEnvironment('APP_CHECK_RECAPTCHA_SITE_KEY', defaultValue: '');

/// Saf karar fonksiyonu (birim testleri doğrudan çağırır).
AdminAppCheckMode resolveAdminAppCheckMode({
  required FirebaseTarget target,
  required bool enabled,
  required bool isRelease,
  required String siteKey,
}) {
  if (target == FirebaseTarget.emulator || !enabled || !isRelease) return AdminAppCheckMode.off;
  if (siteKey.trim().isEmpty) {
    throw StateError('APP_CHECK=true ama reCAPTCHA Enterprise site anahtarı (APP_CHECK_RECAPTCHA_SITE_KEY) verilmedi.');
  }
  return AdminAppCheckMode.recaptchaEnterprise;
}

/// `Firebase.initializeApp`'ten HEMEN sonra çağrılır.
Future<void> activateAdminAppCheck(FirebaseTarget target) async {
  final mode = resolveAdminAppCheckMode(
    target: target,
    enabled: kAppCheckEnabled,
    isRelease: kReleaseMode,
    siteKey: kAppCheckRecaptchaSiteKey,
  );
  if (mode == AdminAppCheckMode.off) return;
  await FirebaseAppCheck.instance.activate(providerWeb: ReCaptchaEnterpriseProvider(kAppCheckRecaptchaSiteKey));
}
