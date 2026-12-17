import 'package:flutter_test/flutter_test.dart';
import 'package:eko_okur_admin/firebase_target.dart';

void main() {
  group('Firebase ortam seçimi (fail-closed)', () {
    test('emulator bayrağı + debug → emulator (mevcut geliştirme akışı)', () {
      expect(resolveFirebaseTarget(useEmulator: true, allowLive: false, isRelease: false), FirebaseTarget.emulator);
    });

    test('release + bayraksız → canlı', () {
      expect(resolveFirebaseTarget(useEmulator: false, allowLive: false, isRelease: true), FirebaseTarget.live);
    });

    test('debug + açık canlı izni → canlı', () {
      expect(resolveFirebaseTarget(useEmulator: false, allowLive: true, isRelease: false), FirebaseTarget.live);
    });

    test('release + emulator bayrağı → reddedilir', () {
      expect(() => resolveFirebaseTarget(useEmulator: true, allowLive: false, isRelease: true), throwsStateError);
    });

    test('debug + bayrak unutulmuş → canlıya bağlanma reddedilir', () {
      expect(() => resolveFirebaseTarget(useEmulator: false, allowLive: false, isRelease: false), throwsStateError);
    });

    test('N-1: yerel emulator release derlemesi yalnızca açık bayrak + geri döngü adresiyle çalışır', () {
      for (final host in ['127.0.0.1', 'localhost', 'LOCALHOST', '::1']) {
        expect(
          resolveFirebaseTarget(useEmulator: true, allowLive: false, isRelease: true, localEmulatorRelease: true, pageHost: host),
          FirebaseTarget.emulator,
          reason: host,
        );
      }
      // Bayrak yoksa eski kural aynen geçerli (yukarıdaki test) — burada adres ne olursa olsun reddedilir.
      expect(() => resolveFirebaseTarget(useEmulator: true, allowLive: false, isRelease: true, pageHost: '127.0.0.1'),
          throwsStateError);
      // Canlı alan adlarında / LAN adresinde / bilinmeyen adreste açılmaz.
      for (final host in ['your-firebase-project-id.web.app', 'your-firebase-project-id.firebaseapp.com', '192.168.1.20', '127.0.0.1.nip.io', '']) {
        expect(
          () => resolveFirebaseTarget(useEmulator: true, allowLive: false, isRelease: true, localEmulatorRelease: true, pageHost: host),
          throwsStateError,
          reason: host,
        );
      }
      expect(() => resolveFirebaseTarget(useEmulator: true, allowLive: false, isRelease: true, localEmulatorRelease: true),
          throwsStateError);
    });

    test('N-1: yerel bayrak emulator olmadan veya canlı izniyle kullanılamaz', () {
      expect(() => resolveFirebaseTarget(useEmulator: false, allowLive: false, isRelease: true, localEmulatorRelease: true, pageHost: '127.0.0.1'),
          throwsStateError);
      expect(() => resolveFirebaseTarget(useEmulator: true, allowLive: true, isRelease: true, localEmulatorRelease: true, pageHost: '127.0.0.1'),
          throwsStateError);
      // Canlı release derlemesi bayraktan ve adresten etkilenmez.
      expect(resolveFirebaseTarget(useEmulator: false, allowLive: false, isRelease: true, pageHost: 'your-firebase-project-id.web.app'),
          FirebaseTarget.live);
    });

    test('emulator ve canlı izni birlikte → reddedilir', () {
      expect(() => resolveFirebaseTarget(useEmulator: true, allowLive: true, isRelease: false), throwsStateError);
      expect(() => resolveFirebaseTarget(useEmulator: true, allowLive: true, isRelease: true), throwsStateError);
    });

    test('canlı yapılandırma yalnızca gerçek proje kimliğini kabul eder', () {
      expect(() => checkLiveProjectId('your-firebase-project-id'), returnsNormally);
      expect(() => checkLiveProjectId('demo-eko-okur'), throwsStateError);
      expect(() => checkLiveProjectId('baska-proje'), throwsStateError);
    });

    test('emulator yalnızca demo- önekli projeyle çalışır', () {
      expect(() => checkEmulatorProjectId('demo-eko-okur'), returnsNormally);
      expect(() => checkEmulatorProjectId('your-firebase-project-id'), throwsStateError);
    });
  });
}
