/// Emulator / canlı Firebase ortamı karışmasına karşı fail-closed kontroller.
/// (Mobil uygulamadaki app/lib/core/env.dart ile aynı kurallar; iki paket ayrı olduğu için kopyadır.)
///
/// - Günlük geliştirme: scripts\run-admin-emulator.ps1 (USE_EMULATOR=true) — değişmedi.
/// - Release (flutter build web): bayraksız → canlı; USE_EMULATOR=true YASAK.
/// - Debug/profile ile BİLEREK canlıya bağlanmak: --dart-define=ALLOW_LIVE_FIREBASE=true
library;

enum FirebaseTarget { emulator, live }

/// Gerçek Firebase proje kimliği. Canlı yapılandırma bundan farklıysa panel açılmaz.
const String kLiveFirebaseProjectId = 'your-firebase-project-id';

/// N-1 (2026-11-28): yerel Hosting emulator testi için derlenen panel (`scripts\build-admin-web.ps1 -Mode emulator`).
/// `--profile` derlemesi kullanılamaz: firebase_core_web 3.12.0 profile modunu "debug" sayar, firebase_auth_web
/// ise saymaz → tüm JS dinleyicileri aynı 'no-op' anahtarını paylaşır ve birbirini iptal eder (oturum olayı hiç
/// gelmez, panel yükleme ekranında kalır; FlutterFire #18729, core_web 4.0.0'da düzeltildi). Bu yüzden yerel test
/// derlemesi de üretimle aynı `--release` modunda yapılır; emulator'a bağlanmasına YALNIZCA bu ayrı, açık bayrakla
/// ve sayfa yerel geri döngü adresinden (127.0.0.1 / localhost / ::1) açıldığında izin verilir.
const String kLocalEmulatorReleaseFlag = 'LOCAL_EMULATOR_RELEASE';

/// Sayfanın açıldığı ana makine yerel geri döngü adresi mi? (Canlı Hosting alan adında asla doğru değildir.)
bool isLoopbackHost(String host) {
  final h = host.toLowerCase();
  return h == '127.0.0.1' || h == 'localhost' || h == '::1' || h == '[::1]';
}

FirebaseTarget resolveFirebaseTarget({
  required bool useEmulator,
  required bool allowLive,
  required bool isRelease,
  bool localEmulatorRelease = false,
  String? pageHost,
}) {
  if (useEmulator && allowLive) {
    throw StateError('USE_EMULATOR ve ALLOW_LIVE_FIREBASE birlikte kullanılamaz.');
  }
  if (localEmulatorRelease && !useEmulator) {
    throw StateError('$kLocalEmulatorReleaseFlag yalnızca USE_EMULATOR=true ile kullanılabilir.');
  }
  if (useEmulator) {
    if (isRelease) {
      if (!localEmulatorRelease) {
        throw StateError('Release derlemesi emulator modunda (USE_EMULATOR=true) oluşturulamaz.');
      }
      if (pageHost == null || !isLoopbackHost(pageHost)) {
        throw StateError(
          'Yerel emulator test derlemesi yalnızca 127.0.0.1/localhost üzerinden açılabilir (şu an: "${pageHost ?? '?'}"). '
          'Canlı yayın için scripts\\build-admin-web.ps1 -Mode release kullanın.',
        );
      }
    }
    return FirebaseTarget.emulator;
  }
  if (!isRelease && !allowLive) {
    throw StateError(
      'Geliştirme derlemesi gerçek Firebase\'e bağlanmayı reddetti. Emulator için '
      'scripts\\run-admin-emulator.ps1 (USE_EMULATOR=true) kullanın; bilerek canlıya bağlanmak '
      'için --dart-define=ALLOW_LIVE_FIREBASE=true ekleyin.',
    );
  }
  return FirebaseTarget.live;
}

void checkLiveProjectId(String projectId) {
  if (projectId.startsWith('demo-') || projectId != kLiveFirebaseProjectId) {
    throw StateError(
      'Canlı Firebase yapılandırması beklenen projeye ait değil: "$projectId" '
      '(beklenen: "$kLiveFirebaseProjectId").',
    );
  }
}

void checkEmulatorProjectId(String projectId) {
  if (!projectId.startsWith('demo-')) {
    throw StateError('Emulator modu yalnızca "demo-" önekli proje kimliğiyle çalışır: "$projectId".');
  }
}
