import 'package:eko_okur_admin/pages/notifications.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() async => initializeDateFormatting('tr_TR'));

  test('okunmadı bilgisi yönetici bazında', () {
    final n = {
      'readBy': {'admin1': 1}
    };
    expect(AdminNotifications.isUnread(n, 'admin1'), isFalse);
    expect(AdminNotifications.isUnread(n, 'admin2'), isTrue);
    expect(AdminNotifications.isUnread({'readBy': {}}, 'admin1'), isTrue);
    expect(AdminNotifications.isUnread({}, 'admin1'), isTrue);
    expect(AdminNotifications.isUnread({}, null), isFalse);
  });

  testWidgets('bildirim satırı sipariş bilgisini gösterir, tıklanınca açar ve okundu işaretlenebilir', (tester) async {
    var opened = 0;
    var toggled = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: NotificationTile(
          data: const {
            'title': 'Yeni ödül talebi',
            'username': 'eko_okur',
            'rewardName': 'Fidan Dikme',
            'priceXp': 10000,
            'claimStatus': 'pending',
          },
          unread: true,
          onOpen: () => opened++,
          onToggleRead: () => toggled++,
        ),
      ),
    ));
    expect(find.text('Yeni ödül talebi'), findsOneWidget);
    expect(find.textContaining('Fidan Dikme'), findsOneWidget);
    expect(find.textContaining('10.000 XP'), findsOneWidget);
    expect(find.text('Beklemede'), findsOneWidget);
    await tester.tap(find.text('Yeni ödül talebi'));
    expect(opened, 1);
    await tester.tap(find.byTooltip('İşlemler'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Okundu işaretle'));
    await tester.pumpAndSettle();
    expect(toggled, 1);
  });
}
