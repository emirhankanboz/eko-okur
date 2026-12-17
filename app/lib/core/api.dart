import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:uuid/uuid.dart';

import 'env.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/widgets.dart' show Locale;
import 'l10n.dart';
import 'name_filter.dart';
import 'server_errors.dart';

/// Uygulamada gösterilecek hata. [message] Türkçedir (sunucu mesajı veya geriye uyumlu varsayılan);
/// [localKey] doluysa mesaj uygulamanın kendi ürettiği bir mesajdır ve [authErrorMessage] onu
/// seçili dile çevirir (`network`, `serverUnreachable`, `sessionExpired`, `unexpected`).
/// Sunucu hatalarında [reason]/[params] (`details.reason`/`details.params`, L-Aşama 4) seçili dildeki
/// metni belirler; mesaj metninin kendisi hiçbir zaman ayrıştırılmaz.
class AppException implements Exception {
  final String message;
  final String code;
  final Map<String, dynamic>? details;
  final String? localKey;
  AppException(this.message, {this.code = 'unknown', this.details, this.localKey});

  /// Sunucunun kararlı hata sebebi (yoksa null — eski sunucu veya uygulama içi hata).
  String? get reason => details?['reason'] is String ? details!['reason'] as String : null;

  /// Sebebin tipli parametreleri (ör. `field`, `min`, `max`, `limit`, `days`).
  Map<String, dynamic>? get params =>
      details?['params'] is Map ? Map<String, dynamic>.from(details!['params'] as Map) : null;
  @override
  String toString() => message;
}

/// Cloud Functions çağrıları için tek giriş noktası.
class Api {
  Api._();
  static final _uuid = Uuid();
  static FirebaseFunctions get _fns => FirebaseFunctions.instanceFor(region: Env.functionsRegion);

  /// Tekrar gönderimde çift XP'yi önleyen istek kimliği.
  static String newRequestId() => _uuid.v4().replaceAll('-', '');

  /// YALNIZCA TESTLER: doluysa çağrılar Cloud Functions'a gitmez, bu işleve yönlendirilir (gönderilen
  /// veriyi doğrulamak için). Uygulama kodunda hiçbir yerde atanmaz; varsayılan null.
  @visibleForTesting
  static Future<Map<String, dynamic>> Function(String name, Map<String, dynamic> data)? debugCallOverride;

  static Future<Map<String, dynamic>> call(String name, [Map<String, dynamic>? data]) async {
    final override = debugCallOverride;
    if (override != null) return override(name, data ?? <String, dynamic>{});
    try {
      final res = await _fns
          .httpsCallable(name, options: HttpsCallableOptions(timeout: const Duration(seconds: 30)))
          .call<dynamic>(data ?? <String, dynamic>{});
      final out = deepCast(res.data);
      return out is Map<String, dynamic> ? out : <String, dynamic>{'value': out};
    } on FirebaseFunctionsException catch (e) {
      throw AppException(
        _functionsMessage(e),
        code: e.code,
        details: e.details is Map ? Map<String, dynamic>.from(deepCast(e.details) as Map) : null,
        localKey: _localKey(e),
      );
    } catch (e) {
      if (e is AppException) rethrow;
      throw AppException(_tr.errorNetwork, code: 'network', localKey: 'network');
    }
  }

  /// [_functionsMessage] ile AYNI karar: mesaj uygulamanın kendisinden geliyorsa anahtarı döner;
  /// sunucunun gönderdiği (henüz Türkçe olan) mesaj kullanılıyorsa null döner (L-Aşama 4).
  /// `internal` kodu her zaman sunucunun genel "beklenmeyen hata" maskesidir → yerelleştirilir.
  static String? _localKey(FirebaseFunctionsException e) {
    if (e.code == 'internal') return 'unexpected';
    final msg = e.message;
    if (msg != null && msg.isNotEmpty && e.code != 'unavailable') return null;
    switch (e.code) {
      case 'unavailable':
      case 'deadline-exceeded':
        return 'serverUnreachable';
      case 'unauthenticated':
        return 'sessionExpired';
      default:
        return msg == null ? 'unexpected' : null;
    }
  }

  static String _functionsMessage(FirebaseFunctionsException e) {
    final msg = e.message;
    if (msg != null && msg.isNotEmpty && e.code != 'internal' && e.code != 'unavailable') return msg;
    switch (e.code) {
      case 'unavailable':
      case 'deadline-exceeded':
        return _tr.errorServerUnreachable;
      case 'unauthenticated':
        return _tr.errorSessionExpired;
      default:
        return msg ?? _tr.errorUnexpected;
    }
  }

  /// Platform kanallarından gelen Map<Object?, Object?> yapılarını Map<String, dynamic>'e çevirir.
  static dynamic deepCast(dynamic v) {
    if (v is Map) return v.map((k, val) => MapEntry(k.toString(), deepCast(val)));
    if (v is List) return v.map(deepCast).toList();
    return v;
  }
}

/// Şablon dil (Türkçe) metinleri: context olmayan yerlerde geriye uyumlu varsayılan mesajlar için.
final AppLocalizations _tr = lookupAppLocalizations(const Locale('tr'));

/// Hata → kullanıcıya gösterilecek GÜVENLİ mesaj (seçili dilde; [l10n] verilmezse Türkçe).
///
/// Çevrilenler: Firebase Auth kodları, uygulamanın kendi ürettiği hatalar, sebep kodlu sunucu hataları
/// (L-Aşama 4, 61 sebep) ve Firebase hata KODLARI (yetki, oturum, bağlantı, kota). Ham SDK/sunucu metni
/// (`e.message`, `toString()`) HİÇBİR dilde kullanıcıya gösterilmez — Console bağlantısı, proje kimliği,
/// yığın izi veya teknik ayrıntı arayüze sızmaz. Bilinmeyen durumda [fallback] (verilmezse genel
/// "beklenmeyen hata") döner.
String authErrorMessage(Object e, [AppLocalizations? l10n]) => safeErrorMessage(e, l10n ?? _tr);

/// [authErrorMessage] ile aynı karar; [fallback] ile bağlama uygun genel mesaj verilebilir
/// (ör. liste yüklenemediğinde [AppLocalizations.errorLoadFailed]).
String safeErrorMessage(Object e, AppLocalizations l, {String? fallback}) {
  final generic = fallback ?? l.errorUnexpected;
  if (e is FirebaseAuthException) {
    switch (e.code) {
      case 'invalid-email':
        return l.authErrorInvalidEmail;
      case 'user-disabled':
        return l.authErrorUserDisabled;
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return l.authErrorWrongCredentials;
      case 'email-already-in-use':
        return l.authErrorEmailInUse;
      case 'weak-password':
      // Auth parola politikası açıldığında (Identity Toolkit passwordPolicyConfig) sunucunun döndürdüğü kod.
      case 'password-does-not-meet-requirements':
        return l.authErrorWeakPassword;
      case 'too-many-requests':
        return l.authErrorTooManyRequests;
      case 'network-request-failed':
        return l.authErrorNoInternet;
      case 'requires-recent-login':
        return l.authErrorRecentLogin;
      // KAPALI TEST (2026-12-04): Firebase Auth'ta herkese açık kayıt kapalı ("Enable create (sign-up)" kapalı).
      case 'admin-restricted-operation':
      case 'operation-not-allowed':
        return l.authErrorSignupClosed;
      default:
        // Bilinmeyen Auth kodu: SDK'nın ham (İngilizce, teknik) mesajı yerine seçili dilde genel metin.
        return l.authErrorGeneric;
    }
  }
  if (e is AppException) {
    final local = switch (e.localKey) {
      'network' => l.errorNetwork,
      'serverUnreachable' => l.errorServerUnreachable,
      'sessionExpired' => l.errorSessionExpired,
      'unexpected' => l.errorUnexpected,
      _ => null,
    };
    if (local != null) return local;
    final reason = e.reason;
    final byReason = reason == null ? null : serverReasonMessage(l, reason, e.params);
    if (byReason != null) return byReason;
    // Bilinmeyen/olmayan sebep: her iki dilde de ham mesaj yerine koda göre güvenli metin.
    return firebaseCodeMessage(e.code, l) ?? generic;
  }
  if (e is FirebaseException) return firebaseCodeMessage(e.code, l) ?? generic; // Firestore, Storage …
  return generic;
}

/// Firebase/gRPC durum kodu → seçili dilde açıklayıcı metin; özel metni olmayan kodlarda null.
String? firebaseCodeMessage(String code, AppLocalizations l) => switch (code) {
      'permission-denied' => l.errorPermissionDenied,
      'unauthenticated' => l.errorSessionExpired,
      'unavailable' || 'deadline-exceeded' => l.errorServerUnreachable,
      'resource-exhausted' => l.errorTooManyRequests,
      'network' || 'network-request-failed' => l.errorNetwork,
      _ => null,
    };

/// Geliştirici logu için hata özeti (yalnızca debug derlemesinde kullanılır): tür + kod + mesaj;
/// e-posta adresleri ve uzun belirteç/anahtar benzeri diziler maskelenir. Console bağlantısı (ör. eksik
/// indeks) teşhis için korunur — bu metin ASLA kullanıcı arayüzünde gösterilmez.
String redactedErrorForLog(Object e) {
  final code = e is FirebaseException ? '${e.plugin}/${e.code}' : (e is AppException ? e.code : '');
  final msg = e is FirebaseException ? (e.message ?? '') : '$e';
  final safe = msg
      .replaceAll(RegExp(r'[\w.+-]+@[\w-]+(\.[\w-]+)+'), '<e-posta>')
      .replaceAll(RegExp(r'(?<![\w/])[A-Za-z0-9_\-]{32,}(?![\w/])'), '<gizli>');
  return '${e.runtimeType}${code.isEmpty ? '' : '($code)'}: $safe';
}

/// Form doğrulayıcıları (widget testleriyle test edilir).
class Validators {
  static final _email = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  static final _username = RegExp(r'^[a-z0-9_]{3,20}$');

  // Kurallar DEĞİŞMEDİ; yalnızca mesajlar [l10n] ile seçili dilde döner (verilmezse Türkçe).
  static String? email(String? v, {AppLocalizations? l10n}) {
    final l = l10n ?? _tr;
    if (v == null || v.trim().isEmpty) return l.validationEmailRequired;
    if (!_email.hasMatch(v.trim())) return l.validationEmailInvalid;
    return null;
  }

  static String? password(String? v, {AppLocalizations? l10n}) {
    final l = l10n ?? _tr;
    if (v == null || v.length < 8) return l.validationPasswordTooShort;
    if (!RegExp(r'[A-Za-z]').hasMatch(v) || !RegExp(r'\d').hasMatch(v)) return l.validationPasswordLettersDigits;
    return null;
  }

  /// [current]: profil düzenlemede mevcut kullanıcı adı — DEĞİŞMEYEN ad uygunsuz ad filtresine takılmaz
  /// (mevcut hesaplara otomatik işlem yapılmaz; sunucu da yalnızca değişen adı denetler).
  static String? username(String? v, {AppLocalizations? l10n, String? current}) {
    final s = (v ?? '').trim().toLowerCase();
    if (!_username.hasMatch(s)) return (l10n ?? _tr).validationUsernameFormat;
    if (s != current?.toLowerCase() && isInappropriateName(s)) return (l10n ?? _tr).srvErrUsernameInappropriate;
    return null;
  }

  /// Görünen ad: zorunlu, 2–40 karakter (önceki kural aynen) + uygunsuz ad filtresi (yalnızca değişen ad).
  static String? displayName(String? v, String label, {AppLocalizations? l10n, String? current}) {
    final base = required(v, label, min: 2, max: 40, l10n: l10n);
    if (base != null) return base;
    final s = (v ?? '').trim();
    if (s != current && isInappropriateName(s)) return (l10n ?? _tr).srvErrDisplayNameInappropriate;
    return null;
  }

  static String? required(String? v, String label, {int min = 1, int max = 1000, AppLocalizations? l10n}) {
    final l = l10n ?? _tr;
    final s = (v ?? '').trim();
    if (s.length < min) return min <= 1 ? l.validationRequired(label) : l.validationMinLength(label, min);
    if (s.length > max) return l.validationMaxLength(label, max);
    return null;
  }

  static String? intRange(String? v, String label, int min, int max, {AppLocalizations? l10n}) {
    final l = l10n ?? _tr;
    final n = int.tryParse((v ?? '').trim());
    if (n == null) return l.validationNotNumber(label);
    if (n < min || n > max) return l.validationRange(label, min, max);
    return null;
  }
}
