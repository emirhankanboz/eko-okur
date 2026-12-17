// Firebase App Check altyapısı (2026-12-05): varsayılan KAPALI, emulator'da asla, release'te debug sağlayıcı/token yok.
import 'dart:io';

import 'package:eko_okur/core/app_check.dart';
import 'package:eko_okur/core/env.dart';
import 'package:flutter_test/flutter_test.dart';

AppCheckMode _mode({
  FirebaseTarget target = FirebaseTarget.live,
  bool enabled = true,
  bool isRelease = true,
  bool isWeb = false,
  String token = '',
}) =>
    resolveAppCheckMode(target: target, enabled: enabled, isRelease: isRelease, isWeb: isWeb, debugToken: token);

void main() {
  test('bayraksız derleme (bugünkü APK): App Check hiç etkinleşmez', () {
    expect(AppCheckConfig.enabled, isFalse, reason: 'test derlemesi APP_CHECK bayrağı olmadan çalışır');
    expect(_mode(enabled: false), AppCheckMode.off);
    expect(_mode(enabled: false, isRelease: false), AppCheckMode.off);
  });

  test('emulator modunda asla etkinleşmez', () {
    expect(_mode(target: FirebaseTarget.emulator, isRelease: false), AppCheckMode.off);
    expect(_mode(target: FirebaseTarget.emulator, isRelease: false, token: 'x'), AppCheckMode.off);
  });

  test('release → Play Integrity / App Attest; debug/profile → debug sağlayıcı', () {
    expect(_mode(), AppCheckMode.platformAttestation);
    expect(_mode(isRelease: false), AppCheckMode.debug);
    expect(_mode(isRelease: false, token: 'kayitli-debug-token'), AppCheckMode.debug);
  });

  test('release derlemesinde debug token reddedilir (bayrak kapalı olsa bile)', () {
    expect(() => _mode(token: 't'), throwsStateError);
    expect(() => _mode(enabled: false, token: 't'), throwsStateError);
  });

  test('web derlemesinde uygulama App Check etkinleştirmez (web sağlayıcısı yalnızca yönetici panelinde)', () {
    expect(_mode(isWeb: true), AppCheckMode.off);
  });

  test('kaynak denetimi: yalnızca canlı dalda, initializeApp sonrasında; release yolunda debug sağlayıcı yok', () {
    final init = File('lib/core/firebase_init.dart').readAsStringSync().replaceAll('\r\n', '\n');
    final emu = init.substring(init.indexOf('if (target == FirebaseTarget.emulator)'), init.indexOf('} else {'));
    final live = init.substring(init.indexOf('} else {'));
    expect(emu.contains('activateAppCheck'), isFalse, reason: 'emulator dalında App Check yok');
    expect(live.indexOf('await activateAppCheck(target);'), greaterThan(live.indexOf('await Firebase.initializeApp')));
    final src = File('lib/core/app_check.dart').readAsStringSync().replaceAll('\r\n', '\n');
    final release = src.substring(src.indexOf('case AppCheckMode.platformAttestation:'));
    expect(release.contains('Debug'), isFalse);
    expect(release.contains('const AndroidPlayIntegrityProvider()'), isTrue);
    expect(release.contains('const AppleAppAttestWithDeviceCheckFallbackProvider()'), isTrue);
    expect(src.contains("bool.fromEnvironment('APP_CHECK', defaultValue: false)"), isTrue);
    // Debug token koda gömülmez; yalnızca derleme bayrağından gelir.
    expect(RegExp(r"debugToken:\s*'").hasMatch(src), isFalse);
  });
}
