// D4 (2026-11-28): yetkisi kaldırılan yöneticinin panel oturumu kapanır; D8: yasal sayfalar derleme sürecinde.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('panel oturumu dakikada bir token zorla yenilenerek denetlenir; admin talebi yoksa veya token iptalse çıkış', () {
    final main = File('lib/main.dart').readAsStringSync();
    final fn = main.substring(main.indexOf('Future<void> _checkAdminSession()'), main.indexOf('Future<void> _refreshPendingBooks()'));
    expect(fn, contains('getIdTokenResult(true)'));
    expect(fn, contains("claims?['admin'] != true"));
    expect(fn, contains('user-token-expired'));
    expect(RegExp(r'signOut\(\)').allMatches(fn).length, 2);
    expect(main, contains('_checkAdminSession();'));
  });

  test('yasal sayfalar admin/web içinde (Flutter web derlemesi kopyalar) ve derleme betiği çıktıyı doğrular', () {
    for (final f in ['web/gizlilik/index.html', 'web/hesap-silme/index.html', 'web/legal-assets/eko-okur-logo.png']) {
      expect(File(f).existsSync(), isTrue, reason: f);
    }
    final script = File('../scripts/build-admin-web.ps1').readAsStringSync();
    expect(script, contains('python -I scripts/build_legal_pages.py'));
    // N-1 (2026-11-28, bilinçli güncelleme): --profile derlemesi FlutterFire hatası yüzünden oturum olayı üretmiyordu;
    // iki mod da --release. Güvenlik beklentisi korunur/güçlenir: canlı modda emulator bayrağı YOK; emulator bayrağı
    // YALNIZCA yerel bayrakla birlikte (panel o zaman yalnızca 127.0.0.1/localhost'ta açılır) ve deploy predeploy
    // denetimiyle (scripts/check-admin-web-build.js) emulator derlemesi canlıya yüklenemez.
    expect(script, contains("\$common = @('build', 'web', '--release', '--no-web-resources-cdn')"));
    expect(script, isNot(contains('--profile')));
    final emulatorLines = script.split('\n').where((l) => l.contains('USE_EMULATOR=true') && l.contains('flutter @common'));
    expect(emulatorLines, hasLength(1));
    expect(emulatorLines.single, contains('--dart-define=LOCAL_EMULATOR_RELEASE=true'));
    expect(RegExp(r"else \{\s*flutter @common\s*\}").hasMatch(script), isTrue, reason: 'canlı mod bayraksız');
    expect(script, contains('check-admin-web-build.js --expect \$Mode'));
    expect(script, contains('Get-FileHash'));
    expect(script, isNot(contains('firebase deploy')));
  });

  test('hesap silme sayfası: şifre istenmez, elle tamamlanma bildirimi, bekleyen kitap talepleri, takma kimlik, eksikler işaretli', () {
    final tr = File('web/hesap-silme/index.html').readAsStringSync();
    expect(tr, contains('Şifrenizi asla paylaşmayın'));
    expect(tr, contains('otomatik e-posta sistemi kullanılmaz'));
    expect(tr, contains('onay bekleyen, reddedilen ve iptal edilen kitap talepleriniz dahil'));
    expect(tr, contains('takma kimlik'));
    expect(tr, contains('Never share your password'));
    expect(tr, contains('no automated email system is used'));
    // 2026-12-03: destek adresi merkezi yapılandırmadan (app/lib/core/legal_config.dart kSupportEmail); eski yer tutucu kalmadı.
    final central = RegExp(r"const kSupportEmail = '([^']+)';").firstMatch(File('../app/lib/core/legal_config.dart').readAsStringSync())!.group(1)!;
    expect(tr, contains('$central adresine "Hesap silme talebi" konulu'));
    expect(tr, contains('"Account deletion request" to $central'));
    expect(tr.contains('[destek e-posta adresi') || tr.contains('[support email address'), isFalse);
    expect(RegExp(r'<script[^>]+src=').hasMatch(tr), isFalse, reason: 'harici betik yok');
  });
}
