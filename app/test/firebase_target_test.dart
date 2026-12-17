import 'package:flutter_test/flutter_test.dart';
import 'package:eko_okur/core/env.dart';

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
