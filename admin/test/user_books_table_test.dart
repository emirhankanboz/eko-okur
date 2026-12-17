// Kullanıcı ayrıntısı kitap tablosu (2026-11-28 düzeltme): silme düğmesi pencerenin görünür alanında olmalı.
import 'package:eko_okur_admin/pages/user_details.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() => initializeDateFormatting('tr_TR'));

  final books = [
    MapEntry('b1', <String, dynamic>{
      'title': 'Çok Uzun Bir Kitap Adı Olan Deneme Kitabı Örneği',
      'author': 'Uzun Adlı Bir Yazar',
      'pages': 320,
      'xpAwarded': 0,
      'duplicate': true,
      'deleted': false,
      'review': 'yorum',
    }),
    MapEntry('b2', <String, dynamic>{'title': 'Silinmiş', 'author': 'Y', 'pages': 50, 'deleted': true, 'deletedBy': 'admin'}),
  ];

  testWidgets('silme düğmesi 960 px pencerede kaydırma gerekmeden görünür ve çalışır; silinmiş kitapta düğme yok', (tester) async {
    tester.view.physicalSize = const Size(1000, 700);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final deleted = <String>[];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960, maxHeight: 600),
            child: UserBooksTable(books: books, busy: const {}, onDelete: (id, _) => deleted.add(id)),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    final btn = find.byKey(const Key('delete-book-b1'));
    expect(btn, findsOneWidget);
    expect(find.byKey(const Key('delete-book-b2')), findsNothing);
    final r = tester.getRect(btn);
    expect(r.right <= 980 && r.left >= 20, isTrue, reason: 'düğme pencere içinde: $r');
    await tester.tap(btn);
    expect(deleted, ['b1']);
  });

  testWidgets('işlem sürerken düğme kilitli (çift silme yok)', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: UserBooksTable(books: books, busy: const {'b1'}, onDelete: (_, __) {})),
    ));
    final b = tester.widget<IconButton>(find.byKey(const Key('delete-book-b1')));
    expect(b.onPressed, isNull);
  });
}
