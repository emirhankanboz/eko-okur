import 'package:flutter/foundation.dart';

/// Derleme zamanı ortam ayarları.
///
/// Yerel emulator (günlük geliştirme — scripts\run-app-emulator.ps1 bunu otomatik verir):
///   flutter run --dart-define=USE_EMULATOR=true
///   (Fiziksel Android cihaz için ayrıca: --dart-define=EMULATOR_HOST=192.168.1.20)
/// Canlı Firebase:
///   - Release derleme (flutter build ...): bayraksız → canlı. USE_EMULATOR=true YASAKTIR.
///   - Debug/profile ile BİLEREK canlıya bağlanmak (duman testi):
///       flutter run --dart-define=ALLOW_LIVE_FIREBASE=true
///     Bu bayrak olmadan debug/profile derlemesi canlıya bağlanmayı REDDEDER (fail-closed),
///     böylece emulator bayrağı unutulunca gerçek veriye yanlışlıkla yazılmaz.
class Env {
  static const bool useEmulator = bool.fromEnvironment('USE_EMULATOR', defaultValue: false);
  static const bool allowLiveFirebase = bool.fromEnvironment('ALLOW_LIVE_FIREBASE', defaultValue: false);

  static const String _hostOverride = String.fromEnvironment('EMULATOR_HOST', defaultValue: '');

  /// EMULATOR_HOST açıkça verildi mi? (2026-12-03) Verildiyse adres OLDUĞU GİBİ kullanılır: FlutterFire'ın Android'de
  /// `127.0.0.1`/`localhost` → `10.0.2.2` otomatik çevirisi KAPATILIR. Gerçek telefon USB + `adb reverse` ile bilgisayardaki
  /// emulator'e `127.0.0.1` üzerinden ulaşır; çeviri açık kalsaydı istekler AVD'ye özgü 10.0.2.2'ye giderdi. Verilmediyse
  /// (AVD, Chrome, Brave) önceki davranış AYNEN sürer.
  static bool get emulatorHostExplicit => _hostOverride.isNotEmpty;

  /// Emulator modunun SAHTE API anahtarı (2026-12-03). Emulator anahtarı doğrulamaz; ancak Android'de Cloud Functions SDK'sı
  /// (firebase-functions → firebase-iid → Firebase Installations) her callable çağrısında anahtarın BİÇİMİNİ denetler
  /// (`A` + 38 karakter, `AIza…`). Eski değer `demo-api-key` bu denetimi geçemediği için Android'de TÜM callable'lar
  /// (kayıt, günlük giriş, oyun …) sunucuya ulaşmadan `IllegalArgumentException` ile düşüyordu. Bu değer yalnızca biçimi
  /// sağlar; gerçek bir anahtar DEĞİLDİR, hiçbir projeye ait değildir ve yalnızca `demo-eko-okur` emulator modunda kullanılır
  /// (release derlemesi emulator moduna giremez — `resolveFirebaseTarget`).
  static const String emulatorDemoApiKey = 'AIza' 'Demo-EkoOkur-Emulator-NotARealKey-0';

  /// FlutterFire `automaticHostMapping` değeri (saf; test edilebilir).
  static bool automaticHostMappingFor(String hostOverride) => hostOverride.isEmpty;

  /// Android emulator'ü bilgisayarı 10.0.2.2 adresinden görür.
  static String get emulatorHost {
    if (_hostOverride.isNotEmpty) return _hostOverride;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) return '10.0.2.2';
    return '127.0.0.1';
  }

  /// Firestore ile aynı bölge (gerçek proje veritabanı europe-west3 / Frankfurt'ta).
  /// functions/src/config.ts `REGION` ve admin/lib/core.dart `region` ile AYNI olmalı.
  static const String functionsRegion = 'europe-west3';
  static const String appUserAgent = 'com.ekookur.eko_okur';

  /// Debug/profile modunda canlı Firebase'e bağlıyken ekranda "CANLI" şeridi gösterilir.
  static bool get showLiveBanner => !kReleaseMode && !useEmulator;
}

/// Uygulamanın bağlanacağı Firebase ortamı.
enum FirebaseTarget { emulator, live }

/// Gerçek Firebase proje kimliği. Canlı yapılandırma bundan farklıysa uygulama açılmaz.
const String kLiveFirebaseProjectId = 'your-firebase-project-id';

/// Derleme bayraklarından hedef ortamı belirler; karışık/riskli kombinasyonları REDDEDER.
/// Saf fonksiyon — birim testleri doğrudan çağırır.
FirebaseTarget resolveFirebaseTarget({
  required bool useEmulator,
  required bool allowLive,
  required bool isRelease,
}) {
  if (useEmulator && allowLive) {
    throw StateError('USE_EMULATOR ve ALLOW_LIVE_FIREBASE birlikte kullanılamaz.');
  }
  if (useEmulator) {
    if (isRelease) {
      throw StateError('Release derlemesi emulator modunda (USE_EMULATOR=true) oluşturulamaz.');
    }
    return FirebaseTarget.emulator;
  }
  if (!isRelease && !allowLive) {
    throw StateError(
      'Geliştirme derlemesi gerçek Firebase\'e bağlanmayı reddetti. Emulator için '
      'scripts\\run-app-emulator.ps1 (USE_EMULATOR=true) kullanın; bilerek canlıya bağlanmak '
      'için --dart-define=ALLOW_LIVE_FIREBASE=true ekleyin.',
    );
  }
  return FirebaseTarget.live;
}

/// Canlı modda kullanılacak yapılandırmanın gerçek projeye ait olduğunu doğrular.
void checkLiveProjectId(String projectId) {
  if (projectId.startsWith('demo-') || projectId != kLiveFirebaseProjectId) {
    throw StateError(
      'Canlı Firebase yapılandırması beklenen projeye ait değil: "$projectId" '
      '(beklenen: "$kLiveFirebaseProjectId").',
    );
  }
}

/// Emulator modunda yalnızca "demo-" önekli (gerçek kaynağa hiç ulaşamayan) proje kullanılabilir.
void checkEmulatorProjectId(String projectId) {
  if (!projectId.startsWith('demo-')) {
    throw StateError('Emulator modu yalnızca "demo-" önekli proje kimliğiyle çalışır: "$projectId".');
  }
}
