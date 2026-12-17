// Yönetici paneli App Check altyapısı (2026-12-05): varsayılan KAPALI; yalnızca APP_CHECK=true canlı release + site anahtarı.
import 'dart:io';

import 'package:eko_okur_admin/app_check.dart';
import 'package:eko_okur_admin/firebase_target.dart';
import 'package:flutter_test/flutter_test.dart';

AdminAppCheckMode _mode({
  FirebaseTarget target = FirebaseTarget.live,
  bool enabled = true,
  bool isRelease = true,
  String key = 'site-key',
}) =>
    resolveAdminAppCheckMode(target: target, enabled: enabled, isRelease: isRelease, siteKey: key);

void main() {
  test('bayraksız derleme (bugünkü canlı panel): kapalı', () {
    expect(kAppCheckEnabled, isFalse);
    expect(_mode(enabled: false), AdminAppCheckMode.off);
    expect(_mode(enabled: false, key: ''), AdminAppCheckMode.off, reason: 'bayrak yokken anahtar gerekmez');
  });

  test('emulator (yerel release dahil) ve debug/profile oturumlarında kapalı', () {
    expect(_mode(target: FirebaseTarget.emulator), AdminAppCheckMode.off);
    expect(_mode(isRelease: false), AdminAppCheckMode.off);
  });

  test('canlı release + bayrak + site anahtarı → reCAPTCHA Enterprise; anahtar yoksa açık hata', () {
    expect(_mode(), AdminAppCheckMode.recaptchaEnterprise);
    expect(() => _mode(key: ''), throwsStateError);
    expect(() => _mode(key: '   '), throwsStateError);
  });

  test('kaynak denetimi: canlı dalda initializeApp sonrasında; emulator dalında yok', () {
    final core = File('lib/core.dart').readAsStringSync().replaceAll('\r\n', '\n');
    final emu = core.substring(core.indexOf('if (target == FirebaseTarget.emulator)'), core.indexOf('} else {'));
    final live = core.substring(core.indexOf('} else {'), core.indexOf('class AdminApi'));
    expect(emu.contains('activateAdminAppCheck'), isFalse);
    expect(live.indexOf('await activateAdminAppCheck(target);'), greaterThan(live.indexOf('await Firebase.initializeApp')));
    final src = File('lib/app_check.dart').readAsStringSync();
    expect(src.contains('ReCaptchaEnterpriseProvider(kAppCheckRecaptchaSiteKey)'), isTrue);
    expect(src.contains('WebDebugProvider'), isFalse, reason: 'canlı panelde debug sağlayıcı yok');
  });
}
