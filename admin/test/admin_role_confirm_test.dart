// Yönetici yetkisi verme/kaldırma onayı (2026-12-05): adminSetRole yalnızca açık onaydan sonra, tek kez çağrılır.
import 'dart:async';
import 'dart:io';

import 'package:eko_okur_admin/pages/admin_role_dialog.dart';
import 'package:eko_okur_admin/pages/users_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/responsive_harness.dart';

final _user = <String, dynamic>{
  'uid': 'uid-ayse',
  'displayName': 'Ayşe Okur',
  'username': 'ayse',
  'totalXp': 1200,
  'spendableXp': 300,
  'counters': {'books': 4, 'ecoActivities': 2, 'correctAnswers': 9},
  'badges': ['a'],
};

Future<Map<String, dynamic>> _list(String? cursor) async => {
      'users': [_user],
      'nextCursor': null,
    };

/// UsersPage'i verilen pencerede açar; yetki çağrıları [calls] listesine yazılır.
Future<void> _openUsers(WidgetTester t, Size size, List<(String, bool)> calls, {Future<void> Function()? gate}) async {
  setViewport(t, size);
  addTearDown(() => resetViewport(t));
  await t.pumpWidget(adminTestApp(UsersPage(
    list: _list,
    setRole: (uid, admin) async {
      calls.add((uid, admin));
      if (gate != null) await gate();
    },
  )));
  await t.pumpAndSettle();
}

Future<void> _openDialog(WidgetTester t, {required bool grant, required Future<void> Function() onConfirm}) async {
  await t.pumpWidget(adminTestApp(dialogOpener(
      (c) => showAdminRoleConfirm(c, user: _user, grant: grant, onConfirm: onConfirm).then((_) {}))));
  await t.tap(find.text('aç'));
  await t.pumpAndSettle();
}

void main() {
  setUpAll(loadAdminFonts);

  group('onay penceresi', () {
    testWidgets('verme: kullanıcı (ad, @kullanıcı adı, kimlik) ve işlem açıkça yazılı; İptal ve Onay düğmeleri var',
        (t) async {
      await _openDialog(t, grant: true, onConfirm: () async {});
      expect(find.text('Yönetici yetkisi ver'), findsOneWidget);
      expect(find.text('Kullanıcı: Ayşe Okur (@ayse)\nKimlik: uid-ayse'), findsOneWidget);
      expect(find.textContaining('@ayse kullanıcısına YÖNETİCİ YETKİSİ VERİLECEK'), findsOneWidget);
      expect(find.widgetWithText(TextButton, 'Vazgeç'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Yönetici yap'), findsOneWidget);
    });

    testWidgets('kaldırma: işlem metni ve kırmızı onay düğmesi', (t) async {
      await _openDialog(t, grant: false, onConfirm: () async {});
      expect(find.text('Yönetici yetkisini kaldır'), findsOneWidget);
      expect(find.textContaining('@ayse kullanıcısının YÖNETİCİ YETKİSİ KALDIRILACAK'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Yetkiyi kaldır'), findsOneWidget);
    });

    testWidgets('Vazgeç: hiçbir çağrı yapılmaz; dışarı dokunmak pencereyi kapatmaz', (t) async {
      var calls = 0;
      await _openDialog(t, grant: true, onConfirm: () async => calls++);
      await t.tapAt(const Offset(5, 5)); // engel alanı
      await t.pumpAndSettle();
      expect(find.byKey(const Key('admin-role-dialog')), findsOneWidget);
      await t.tap(find.byKey(const Key('admin-role-cancel')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('admin-role-dialog')), findsNothing);
      expect(calls, 0);
    });

    testWidgets('işlem sürerken: tek çağrı; düğmeler kilitli; geri/çık ile kapanmaz; bitince kapanır', (t) async {
      var calls = 0;
      final done = Completer<void>();
      await _openDialog(t, grant: true, onConfirm: () {
        calls++;
        return done.future;
      });
      await t.tap(find.byKey(const Key('admin-role-confirm')));
      await t.pump();
      await t.tap(find.byKey(const Key('admin-role-confirm')), warnIfMissed: false);
      await t.pump();
      expect(calls, 1, reason: 'çift dokunma ikinci çağrı yapmaz');
      expect(t.widget<FilledButton>(find.byKey(const Key('admin-role-confirm'))).onPressed, isNull);
      expect(t.widget<TextButton>(find.byKey(const Key('admin-role-cancel'))).onPressed, isNull);
      await t.binding.handlePopRoute(); // tarayıcı/Android geri
      await t.pump();
      expect(find.byKey(const Key('admin-role-dialog')), findsOneWidget, reason: 'işlem sürerken kapanmaz');
      done.complete();
      await t.pumpAndSettle();
      expect(find.byKey(const Key('admin-role-dialog')), findsNothing);
      expect(calls, 1);
    });

    testWidgets('sunucu hatası: pencere açık kalır, hata gösterilir, yeniden denenebilir', (t) async {
      var calls = 0;
      await _openDialog(t, grant: false, onConfirm: () async {
        calls++;
        if (calls == 1) throw Exception('Kendi yönetici yetkinizi kaldıramazsınız.');
      });
      await t.tap(find.byKey(const Key('admin-role-confirm')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('admin-role-dialog')), findsOneWidget);
      expect(find.text('Kendi yönetici yetkinizi kaldıramazsınız.'), findsOneWidget);
      await t.tap(find.byKey(const Key('admin-role-confirm')));
      await t.pumpAndSettle();
      expect(calls, 2);
      expect(find.byKey(const Key('admin-role-dialog')), findsNothing);
    });

    for (final vp in kViewports) {
      testWidgets('taşma yok ${vpName(vp)}', (t) async {
        setViewport(t, vp);
        addTearDown(() => resetViewport(t));
        for (final grant in [true, false]) {
          await _openDialog(t, grant: grant, onConfirm: () async => throw Exception('x' * 120));
          await t.tap(find.byKey(const Key('admin-role-confirm')));
          await t.pumpAndSettle();
          expectNoLayoutErrors(t, '${vpName(vp)} grant=$grant');
          final r = t.getRect(find.byKey(const Key('admin-role-dialog')));
          expect(r.left >= 0 && r.right <= vp.width, isTrue, reason: '$r');
        }
      });
    }
  });

  group('Kullanıcılar sayfası', () {
    testWidgets('bilgisayar (tablo): menüden "Yönetici yap" → onay penceresi; onaysız çağrı YOK, onayla tek çağrı',
        (t) async {
      final calls = <(String, bool)>[];
      await _openUsers(t, const Size(1440, 900), calls);
      expect(find.byType(DataTable), findsOneWidget);
      await t.tap(find.byKey(const Key('user-role-uid-ayse')));
      await t.pumpAndSettle();
      await t.tap(find.text('Yönetici yap'));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('admin-role-dialog')), findsOneWidget);
      expect(calls, isEmpty, reason: 'menü seçimi tek başına çağrı yapmaz');
      await t.tap(find.byKey(const Key('admin-role-confirm')));
      await t.pumpAndSettle();
      expect(calls, [('uid-ayse', true)]);
      expect(find.text('Yönetici yetkisi verildi'), findsOneWidget);
    });

    testWidgets('bilgisayar: Vazgeç → çağrı yok, bildirim yok', (t) async {
      final calls = <(String, bool)>[];
      await _openUsers(t, const Size(1440, 900), calls);
      await t.tap(find.byKey(const Key('user-role-uid-ayse')));
      await t.pumpAndSettle();
      await t.tap(find.text('Yöneticiliği kaldır'));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('admin-role-cancel')));
      await t.pumpAndSettle();
      expect(calls, isEmpty);
      expect(find.text('Yönetici yetkisi kaldırıldı'), findsNothing);
    });

    for (final vp in [const Size(320, 640), const Size(390, 844), const Size(768, 1024)]) {
      testWidgets('telefon/tablet (kart) ${vpName(vp)}: Yetki → seçenek listesi → onay → tek çağrı', (t) async {
        final calls = <(String, bool)>[];
        final gate = Completer<void>();
        await _openUsers(t, vp, calls, gate: () => gate.future);
        expect(find.byType(DataTable), findsNothing);
        expect(find.byKey(const Key('user-card-uid-ayse')), findsOneWidget);
        await t.ensureVisible(find.byKey(const Key('user-role-uid-ayse')));
        await t.tap(find.byKey(const Key('user-role-uid-ayse')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('role-sheet-revoke')));
        await t.pumpAndSettle();
        expect(calls, isEmpty);
        expect(find.textContaining('KALDIRILACAK'), findsOneWidget);
        await t.tap(find.byKey(const Key('admin-role-confirm')));
        await t.pump();
        // Sürerken: kart düğmesi de kilitli (aynı kullanıcı için ikinci işlem başlatılamaz).
        expect(t.widget<OutlinedButton>(find.byKey(const Key('user-role-uid-ayse'))).onPressed, isNull);
        gate.complete();
        await t.pumpAndSettle();
        expect(calls, [('uid-ayse', false)]);
        expect(t.widget<OutlinedButton>(find.byKey(const Key('user-role-uid-ayse'))).onPressed, isNotNull);
        expectNoLayoutErrors(t, vpName(vp));
      });
    }

    test('kaynak denetimi: adminSetRole yalnızca varsayılan çağrıda; sayfa yalnızca onay penceresi üzerinden çağırır', () {
      final src = File('lib/pages/users_page.dart').readAsStringSync();
      expect(RegExp("'adminSetRole'").allMatches(src).length, 1);
      expect(src.contains("Future<void> _defaultSetRole(String uid, bool admin) => AdminApi.call('adminSetRole'"), isTrue);
      expect(RegExp(r'widget\.setRole\(').allMatches(src).length, 1);
      expect(src.contains('showAdminRoleConfirm(context, user: u, grant: admin, onConfirm: () => widget.setRole(uid, admin))'),
          isTrue);
      expect(src.contains('onSelected: (v) => _setAdmin(u, v)'), isTrue, reason: 'menü → onay akışı');
      final dlg = File('lib/pages/admin_role_dialog.dart').readAsStringSync();
      expect(dlg.contains('barrierDismissible: false'), isTrue);
      expect(dlg.contains('if (_busy) return;'), isTrue);
      expect(dlg.contains('canPop: !_busy'), isTrue);
    });
  });
}
