// Parola politikası uyumu (2026-12-05): istemci kuralı (≥8, harf + rakam) ile Auth sunucu politikası
// (passwordPolicyConfig; açıldığında `password-does-not-meet-requirements`) aynı mesaja bağlanır.
import 'package:eko_okur/core/api.dart';
import 'package:eko_okur/l10n/app_localizations_en.dart';
import 'package:eko_okur/l10n/app_localizations_tr.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final tr = AppLocalizationsTr();
  final en = AppLocalizationsEn();

  test('sunucu parola politikası hatası "zayıf şifre" mesajını gösterir (genel hata değil)', () {
    for (final code in ['weak-password', 'password-does-not-meet-requirements']) {
      final e = FirebaseAuthException(code: code);
      expect(authErrorMessage(e, tr), tr.authErrorWeakPassword, reason: code);
      expect(authErrorMessage(e, en), en.authErrorWeakPassword, reason: code);
    }
    expect(tr.authErrorWeakPassword, contains('8'));
    expect(tr.authErrorWeakPassword, contains('harf'));
    expect(en.authErrorWeakPassword, contains('letters and digits'));
  });

  test('istemci kuralı: en az 8 karakter, harf ve rakam', () {
    expect(Validators.password('kisa1', l10n: tr), isNotNull);
    expect(Validators.password('sadeceharf', l10n: tr), isNotNull);
    expect(Validators.password('12345678', l10n: tr), isNotNull);
    expect(Validators.password('kitap123', l10n: tr), isNull);
    expect(Validators.password('KITAP123', l10n: tr), isNull);
  });
}
