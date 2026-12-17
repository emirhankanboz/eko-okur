// KAPALI TEST (Aşama 3, 2026-12-04): kayıt kapalıyken ve tester yetkisi olmayan hesapta TR/EN anlaşılır mesaj.
import 'package:eko_okur/core/api.dart';
import 'package:eko_okur/core/l10n.dart';
import 'package:eko_okur/core/server_errors.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

final tr = lookupAppLocalizations(const Locale('tr'));
final en = lookupAppLocalizations(const Locale('en'));

void main() {
  test('Auth kayıt kapalı kodları → "kayıt kapalı" mesajı (TR/EN)', () {
    for (final code in ['admin-restricted-operation', 'operation-not-allowed']) {
      final e = FirebaseAuthException(code: code);
      expect(safeErrorMessage(e, tr), 'Yeni hesap kaydı şu anda kapalı. Eko Okur kapalı testte.');
      expect(safeErrorMessage(e, en), 'New sign-ups are currently closed. Eko Okur is in a closed test.');
    }
    // diğer kodlar değişmedi
    expect(safeErrorMessage(FirebaseAuthException(code: 'email-already-in-use'), tr), tr.authErrorEmailInUse);
    expect(safeErrorMessage(FirebaseAuthException(code: 'bilinmeyen'), tr), tr.authErrorGeneric);
  });

  test('sunucu sebebi closedTestOnly → TR (sunucu metniyle birebir) / EN', () {
    expect(serverReasonMessage(tr, 'closedTestOnly', null),
        'Eko Okur şu anda kapalı testte. Bu hesap test katılımcısı olarak tanımlanmamış.');
    expect(serverReasonMessage(en, 'closedTestOnly', null),
        'Eko Okur is currently in a closed test. This account is not registered as a test participant.');
    expect(serverReasonIds, contains('closedTestOnly'));
  });
}
