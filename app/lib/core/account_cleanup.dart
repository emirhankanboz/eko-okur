import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Hesap silindikten sonra cihazdaki Firestore önbelleğinin temizlenmesi (2026-11-27, iki katmanlı).
///
/// Neden: Android/iOS'ta Firestore SDK'sı verileri varsayılan olarak cihazda kalıcı önbellekte tutar; silinen
/// hesabın profil, kitap, düello kartı vb. kopyaları çıkıştan sonra cihazda kalabiliyordu. Web'de önbellek
/// bellektedir (uygulama Settings.persistenceEnabled açmaz) ve sayfa yenilenince zaten kaybolur.
///
/// Akış (profile_screen.dart → silme):
///  1. [markDeleting] — sunucu çağrısından ÖNCE cihaza "silme sürüyor" işareti (uid ile) yazılır.
///  2. Sunucu başarılı → [markDeleted] → çıkış → [clearNow] (terminate + clearPersistence). Temizleme
///     başarılı olmadan işaret KALDIRILMAZ.
///  3. Sunucu kesin olarak reddetti (ör. yeniden kimlik doğrulama gerekli) → [clearMarker]: önbellek TEMİZLENMEZ.
///  4. Sonuç belirsiz (ağ koptu / zaman aşımı; sunucu silmiş olabilir) → işaret "silme sürüyor" olarak KALIR;
///     [resolveUncertain] hesabın gerçekten silinip silinmediğini Firebase Auth ile denetler.
///  5. Uygulama bir sonraki açılışta, Firestore HİÇ kullanılmadan önce ([runPendingAtColdStart], `main()`'de
///     `initFirebase` sonrası) işareti görürse temizlemeyi yeniden dener veya belirsiz durumu çözer.
///
/// Uygulama Firestore'a istemciden hiç YAZMAZ (tüm yazmalar Cloud Functions ile; kurallar `write: false`) →
/// önbellekte gönderilmemiş yazma bulunmaz; temizleme yalnızca yerel kopyaları siler, sunucu verisine dokunmaz.
/// Tema, dil ve "Beni Hatırla" tercihleri (SharedPreferences) korunur; normal çıkış davranışı DEĞİŞMEDİ.
class AccountDataCleanup {
  AccountDataCleanup._();

  static const prefsKey = 'eko_pending_cache_clear';

  // ---- Yalnızca testler: SDK çağrılarının yerine geçer (uygulamada atanmaz). ----
  @visibleForTesting
  static Future<void> Function()? debugTerminate;
  @visibleForTesting
  static Future<void> Function()? debugClearPersistence;
  @visibleForTesting
  static bool? debugIsWeb;
  /// Belirsiz durumda hesabın varlığını denetler: true = hesap var, false = silinmiş, null = denetlenemedi.
  @visibleForTesting
  static Future<bool?> Function(String uid)? debugAccountExists;
  @visibleForTesting
  static Future<void> Function()? debugSignOut;
  @visibleForTesting
  static String? Function()? debugCurrentUid;

  static String? _currentUid() =>
      debugCurrentUid != null ? debugCurrentUid!() : FirebaseAuth.instance.currentUser?.uid;

  static bool get _isWeb => debugIsWeb ?? kIsWeb;

  static Future<Map<String, dynamic>?> pending() async {
    try {
      final raw = (await SharedPreferences.getInstance()).getString(prefsKey);
      if (raw == null) return null;
      final m = jsonDecode(raw);
      return m is Map<String, dynamic> ? m : null;
    } catch (_) {
      return null;
    }
  }

  static Future<void> _write(String state, String uid) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(prefsKey, jsonEncode({'state': state, 'uid': uid}));
  }

  /// Sunucu çağrısından ÖNCE. Yazılamazsa (ör. depolama hatası) silme yine de sürer; yalnızca ikinci katman eksik kalır.
  static Future<void> markDeleting(String uid) async {
    try {
      await _write('deleting', uid);
    } catch (_) {}
  }

  static Future<void> markDeleted(String uid) async {
    try {
      await _write('deleted', uid);
    } catch (_) {}
  }

  /// Silme KESİN olarak başarısız: işaret kaldırılır, önbellek temizlenmez.
  static Future<void> clearMarker() async {
    try {
      await (await SharedPreferences.getInstance()).remove(prefsKey);
    } catch (_) {}
  }

  /// Sunucunun kesin bir hata döndürdüğü kodlar (istek işlenip reddedildi). Diğerleri (ağ, zaman aşımı,
  /// `unavailable`, `internal`, `unknown`) belirsizdir: sunucu silmeyi tamamlamış olabilir.
  static const definiteFailureCodes = {
    'failed-precondition',
    'permission-denied',
    'unauthenticated',
    'invalid-argument',
    'not-found',
    'already-exists',
    'resource-exhausted',
    'out-of-range',
    'aborted',
    'cancelled',
  };

  static bool isDefiniteFailure(String? code) => code != null && definiteFailureCodes.contains(code);

  /// Önbelleği temizler. Mobil: terminate (dinleyiciler ve bağlantılar kapanır) + clearPersistence.
  /// Web: kalıcı önbellek yok → yalnızca terminate. Başarılıysa işaret kaldırılır ve true döner; aksi hâlde
  /// işaret KALIR (bir sonraki açılışta yeniden denenir) ve false döner. Başarı garanti EDİLMEZ.
  static Future<bool> clearNow() async {
    try {
      await (debugTerminate ?? () => FirebaseFirestore.instance.terminate())();
      if (!_isWeb) await (debugClearPersistence ?? () => FirebaseFirestore.instance.clearPersistence())();
    } catch (e) {
      debugPrint('Eko Okur: önbellek temizlenemedi, sonraki açılışta yeniden denenecek (${e.runtimeType})');
      return false;
    }
    await clearMarker();
    return true;
  }

  static Future<bool?> _accountExists(String uid) async {
    final o = debugAccountExists;
    if (o != null) return o(uid);
    final u = FirebaseAuth.instance.currentUser;
    if (u == null || u.uid != uid) return null;
    try {
      await u.reload();
      return true;
    } on FirebaseAuthException catch (e) {
      if (e.code == 'user-not-found' || e.code == 'user-disabled' || e.code == 'user-token-expired') return false;
      return null; // ağ hatası vb. → denetlenemedi
    } catch (_) {
      return null;
    }
  }

  /// Belirsiz sonuç (silme çağrısı ağ/zaman aşımı ile bitti): hesap gerçekten silinmişse true döner (çağıran
  /// silme başarılıymış gibi devam eder); hesap duruyorsa işaret kaldırılır ve false döner; denetlenemezse işaret
  /// "silme sürüyor" olarak kalır ve false döner (bir sonraki açılışta yeniden denetlenir).
  static Future<bool> resolveUncertain(String uid) async {
    final exists = await _accountExists(uid);
    if (exists == false) {
      await markDeleted(uid);
      return true;
    }
    if (exists == true) await clearMarker();
    return false;
  }

  /// `main()` içinde, `initFirebase()` sonrası ve Firestore'un HERHANGİ bir kullanımından önce çağrılır.
  static Future<void> runPendingAtColdStart() async {
    final p = await pending();
    if (p == null) return;
    final uid = p['uid'] as String? ?? '';
    if (p['state'] == 'deleted') {
      await clearNow();
      return;
    }
    // 'deleting': önceki çalıştırma silme sonucunu öğrenemeden kapandı.
    final exists = await _accountExists(uid);
    if (exists == true) {
      await clearMarker(); // silme gerçekleşmedi → önbellek korunur
      return;
    }
    if (exists == false) {
      try {
        await (debugSignOut ?? () => FirebaseAuth.instance.signOut())();
      } catch (_) {}
      await markDeleted(uid);
      await clearNow();
      return;
    }
    // Denetlenemedi: oturum açık ve aynı kullanıcıysa (ör. çevrimdışı) bekle; oturum yoksa/başka kullanıcıysa
    // temizle — istemci Firestore'a hiç yazmadığı için temizlemenin veri kaybı riski yoktur.
    if (_currentUid() == uid) return;
    await clearNow();
  }
}
