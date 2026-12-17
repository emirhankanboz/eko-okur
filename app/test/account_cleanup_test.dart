// 2026-11-27: Hesap silindikten sonra cihaz önbelleğinin iki katmanlı temizlenmesi (account_cleanup.dart).
import 'dart:convert';
import 'dart:io';

import 'package:eko_okur/core/account_cleanup.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Sdk {
  final calls = <String>[];
  bool failTerminate = false;
  bool failClear = false;
  bool? exists;
  String? currentUid;

  void install({bool web = false}) {
    AccountDataCleanup.debugTerminate = () async {
      calls.add('terminate');
      if (failTerminate) throw StateError('terminate');
    };
    AccountDataCleanup.debugClearPersistence = () async {
      calls.add('clearPersistence');
      if (failClear) throw StateError('clear');
    };
    AccountDataCleanup.debugIsWeb = web;
    AccountDataCleanup.debugAccountExists = (uid) async {
      calls.add('check');
      return exists;
    };
    AccountDataCleanup.debugSignOut = () async => calls.add('signOut');
    AccountDataCleanup.debugCurrentUid = () => currentUid;
    addTearDown(() {
      AccountDataCleanup.debugTerminate = null;
      AccountDataCleanup.debugClearPersistence = null;
      AccountDataCleanup.debugIsWeb = null;
      AccountDataCleanup.debugAccountExists = null;
      AccountDataCleanup.debugSignOut = null;
      AccountDataCleanup.debugCurrentUid = null;
    });
  }
}

Future<String?> _marker() async => (await SharedPreferences.getInstance()).getString(AccountDataCleanup.prefsKey);

void main() {
  const prefsKeep = {'eko_theme_mode': 'dark', 'eko_locale': 'en', 'eko_remember_me': true};
  setUp(() => SharedPreferences.setMockInitialValues(Map<String, Object>.from(prefsKeep)));

  group('Birinci katman: silme anında', () {
    test('işaret: silme öncesi "deleting", başarıda "deleted"; temizleme terminate → clearPersistence sırasıyla', () async {
      final sdk = _Sdk()..install();
      await AccountDataCleanup.markDeleting('u1');
      expect(jsonDecode((await _marker())!), {'state': 'deleting', 'uid': 'u1'});
      await AccountDataCleanup.markDeleted('u1');
      expect(jsonDecode((await _marker())!), {'state': 'deleted', 'uid': 'u1'});
      expect(await AccountDataCleanup.clearNow(), isTrue);
      expect(sdk.calls, ['terminate', 'clearPersistence']);
      expect(await _marker(), isNull, reason: 'yalnızca başarılı temizlemeden sonra kaldırılır');
    });

    for (final failing in ['terminate', 'clearPersistence']) {
      test('$failing başarısız → false; işaret KORUNUR (sonraki açılışta yeniden denenir)', () async {
        final sdk = _Sdk()
          ..failTerminate = failing == 'terminate'
          ..failClear = failing == 'clearPersistence'
          ..install();
        await AccountDataCleanup.markDeleted('u1');
        expect(await AccountDataCleanup.clearNow(), isFalse);
        expect(jsonDecode((await _marker())!)['state'], 'deleted');
        expect(sdk.calls.first, 'terminate');
      });
    }

    test('web: kalıcı önbellek yok → yalnızca terminate; işaret kaldırılır', () async {
      final sdk = _Sdk()..install(web: true);
      await AccountDataCleanup.markDeleted('u1');
      expect(await AccountDataCleanup.clearNow(), isTrue);
      expect(sdk.calls, ['terminate']);
      expect(await _marker(), isNull);
    });

    test('kesin sunucu hataları ile belirsiz hatalar ayrılır', () {
      for (final c in ['failed-precondition', 'permission-denied', 'unauthenticated', 'invalid-argument']) {
        expect(AccountDataCleanup.isDefiniteFailure(c), isTrue, reason: c);
      }
      for (final c in ['network', 'deadline-exceeded', 'unavailable', 'internal', 'unknown', null]) {
        expect(AccountDataCleanup.isDefiniteFailure(c), isFalse, reason: '$c');
      }
    });

    test('kesin başarısızlık: işaret kaldırılır, önbellek TEMİZLENMEZ', () async {
      final sdk = _Sdk()..install();
      await AccountDataCleanup.markDeleting('u1');
      await AccountDataCleanup.clearMarker();
      expect(await _marker(), isNull);
      expect(sdk.calls, isEmpty);
    });

    test('belirsiz sonuç: hesap silinmişse devam edilir, duruyorsa işaret kaldırılır, denetlenemezse işaret kalır', () async {
      final sdk = _Sdk()..install();
      await AccountDataCleanup.markDeleting('u1');
      sdk.exists = false;
      expect(await AccountDataCleanup.resolveUncertain('u1'), isTrue);
      expect(jsonDecode((await _marker())!)['state'], 'deleted');

      await AccountDataCleanup.markDeleting('u1');
      sdk.exists = true;
      expect(await AccountDataCleanup.resolveUncertain('u1'), isFalse);
      expect(await _marker(), isNull);

      await AccountDataCleanup.markDeleting('u1');
      sdk.exists = null;
      expect(await AccountDataCleanup.resolveUncertain('u1'), isFalse);
      expect(jsonDecode((await _marker())!)['state'], 'deleting');
      expect(sdk.calls.where((c) => c != 'check'), isEmpty, reason: 'hiçbir durumda temizleme yapılmadı');
    });
  });

  group('İkinci katman: sonraki açılış (Firestore kullanılmadan önce)', () {
    test('işaret yoksa hiçbir şey yapılmaz', () async {
      final sdk = _Sdk()..install();
      await AccountDataCleanup.runPendingAtColdStart();
      expect(sdk.calls, isEmpty);
    });

    test('"deleted" → temizleme yeniden denenir; başarısızsa işaret kalır, sonra başarılı olunca kalkar', () async {
      final sdk = _Sdk()
        ..failClear = true
        ..install();
      await AccountDataCleanup.markDeleted('u1');
      await AccountDataCleanup.runPendingAtColdStart();
      expect(await _marker(), isNotNull);
      sdk.failClear = false;
      await AccountDataCleanup.runPendingAtColdStart();
      expect(await _marker(), isNull);
      expect(sdk.calls, ['terminate', 'clearPersistence', 'terminate', 'clearPersistence']);
    });

    test('"deleting" + hesap duruyor (silme gerçekleşmemiş) → önbellek korunur, işaret kalkar', () async {
      final sdk = _Sdk()
        ..exists = true
        ..install();
      await AccountDataCleanup.markDeleting('u1');
      await AccountDataCleanup.runPendingAtColdStart();
      expect(sdk.calls, ['check']);
      expect(await _marker(), isNull);
    });

    test('"deleting" + hesap silinmiş (uygulama sunucu yanıtından önce kapanmış) → çıkış + temizleme', () async {
      final sdk = _Sdk()
        ..exists = false
        ..install();
      await AccountDataCleanup.markDeleting('u1');
      await AccountDataCleanup.runPendingAtColdStart();
      expect(sdk.calls, ['check', 'signOut', 'terminate', 'clearPersistence']);
      expect(await _marker(), isNull);
    });

    test('"deleting" + denetlenemiyor: aynı kullanıcı oturumdaysa beklenir; oturum yoksa temizlenir', () async {
      final sdk = _Sdk()
        ..exists = null
        ..currentUid = 'u1'
        ..install();
      await AccountDataCleanup.markDeleting('u1');
      await AccountDataCleanup.runPendingAtColdStart();
      expect(sdk.calls, ['check']);
      expect(await _marker(), isNotNull);
      sdk.currentUid = null;
      await AccountDataCleanup.runPendingAtColdStart();
      expect(sdk.calls, ['check', 'check', 'terminate', 'clearPersistence']);
      expect(await _marker(), isNull);
    });

    test('tema, dil ve Beni Hatırla tercihleri korunur', () async {
      _Sdk().install();
      await AccountDataCleanup.markDeleted('u1');
      await AccountDataCleanup.runPendingAtColdStart();
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('eko_theme_mode'), 'dark');
      expect(prefs.getString('eko_locale'), 'en');
      expect(prefs.getBool('eko_remember_me'), isTrue);
    });
  });

  group('Kaynak düzeyi: akış sırası', () {
    test('silme akışı: işaret → sunucu → (kesin hata: işaret kalkar) → deleted → çıkış → temizleme', () {
      final s = File('lib/features/profile/profile_screen.dart').readAsStringSync();
      final order = [
        'AccountDataCleanup.markDeleting(uid)',
        "Api.call('deleteAccount')",
        'AccountDataCleanup.isDefiniteFailure(code)',
        'AccountDataCleanup.markDeleted(uid)',
        'FirebaseAuth.instance.signOut()',
        'nav.popUntil',
        'AccountDataCleanup.clearNow()',
      ].map(s.indexOf).toList();
      expect(order.every((i) => i >= 0), isTrue, reason: '$order');
      expect([...order]..sort(), order);
      // yeniden kimlik doğrulama işaretten ÖNCE: yanlış şifrede hiçbir işaret yazılmaz
      expect(s.indexOf('reauthenticateWithCredential'), lessThan(s.indexOf('AccountDataCleanup.markDeleting(uid)')));
    });

    test('açılış: initFirebase → bekleyen temizlik → Beni Hatırla → runApp (Firestore öncesi)', () {
      final m = File('lib/main.dart').readAsStringSync();
      final i = [
        'await initFirebase()',
        'AccountDataCleanup.runPendingAtColdStart()',
        'RememberMe.enforceAtColdStart()',
        'runApp(',
      ].map(m.indexOf).toList();
      expect(i.every((x) => x >= 0), isTrue);
      expect([...i]..sort(), i);
      expect(File('lib/core/firebase_init.dart').readAsStringSync().contains('.collection('), isFalse);
    });

    test('normal çıkış ve Beni Hatırla değişmedi (temizleme yalnızca silme akışında)', () {
      expect(File('lib/services/session.dart').readAsStringSync().contains('AccountDataCleanup'), isFalse);
      expect(File('lib/core/remember_me.dart').readAsStringSync().contains('AccountDataCleanup'), isFalse);
    });
  });
}
