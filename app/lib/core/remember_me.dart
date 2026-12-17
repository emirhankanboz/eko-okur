import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// "Beni Hatırla" tercihi (DECISIONS.md D-32).
///
/// Firebase Authentication oturumu Android/iOS'ta zaten kalıcıdır (SDK bunu kendi güvenli
/// deposunda tutar) — bu yüzden yalnızca bir onay kutusu eklemek yeterli değildir. Gerçek
/// kontrol noktası, uygulamanın SOĞUK başlangıcıdır ([enforceAtColdStart], `main()`'de
/// `runApp` çağrılmadan ÖNCE çalıştırılır): tercih kapalıysa önceki oturumdan kalan
/// Firebase kullanıcısı burada sessizce sonlandırılır — hiçbir özel veri ekrana hiç gelmez.
/// Kısa süreli arka plana alma/öne getirme bu akışı HİÇ tetiklemez (yalnızca `main()`
/// yeniden çalıştığında, yani uygulama gerçekten kapatılıp açıldığında devreye girer).
///
/// Tercihin kendisi yalnızca bir `bool`tur; şifre veya token asla burada saklanmaz —
/// Firebase'in kendi oturum/:belirteç yenileme mekanizmasına dokunulmaz.
class RememberMe {
  RememberMe._();
  static const _key = 'eko_remember_me';

  static Future<bool> isEnabled() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_key) ?? false; // varsayılan: kapalı
    } catch (_) {
      return false;
    }
  }

  static Future<void> set(bool value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_key, value);
    } catch (_) {
      // Tercih kaydedilemese de oturum bu çalıştırmada normal akar; bir sonraki soğuk
      // başlangıçta güvenli taraf olan "kapalı" varsayımıyla davranılır.
    }
  }

  /// `main()` içinde, `runApp`'tan ÖNCE çağrılır. Tercih kapalıyken önceki oturumdan kalan
  /// bir kullanıcı varsa onu sessizce çıkış yaptırır.
  static Future<void> enforceAtColdStart() async {
    try {
      final remember = await isEnabled();
      if (!remember && FirebaseAuth.instance.currentUser != null) {
        await FirebaseAuth.instance.signOut();
      }
    } catch (e) {
      debugPrint('RememberMe.enforceAtColdStart hatası (${e.runtimeType})'); // D4: ham hata (kullanıcı verisi içerebilir) loglanmaz
    }
  }
}
