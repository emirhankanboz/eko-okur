// Kitap Onayları (2026-11-28): saf metinler, sayfa davranışı (sahte sunucu fonksiyonlarıyla), menü rozeti kaynak denetimi.
import 'dart:io';

import 'package:eko_okur_admin/moderation_rules.dart';
import 'package:eko_okur_admin/pages/book_reviews_page.dart';
import 'package:eko_okur_admin/pages/user_details.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

Map<String, dynamic> _item(String id, {String status = 'pending', bool dup = false, bool maybe = false}) => {
      'uid': 'u1',
      'bookId': id,
      'username': 'ayse_k',
      'title': 'Kitap $id',
      'author': id == 'b2' ? '' : 'Yazar',
      'pages': 250,
      'review': 'Değerlendirme metni',
      'status': status,
      'submittedAt': DateTime(2026, 11, 28, 10).millisecondsSinceEpoch,
      'reviewedAt': null,
      'baseXp': dup ? 0 : 60,
      'duplicate': dup,
      'possibleDuplicate': maybe,
      'xpAwarded': 0,
      'rejectReason': status == 'rejected' ? 'Yanlış yazar' : null,
    };

void main() {
  setUpAll(() => initializeDateFormatting('tr_TR'));

  group('metinler', () {
    test('durum ve yazar etiketleri; eski kayıtta yazar uydurulmaz', () {
      expect(bookReviewStatusLabel('pending'), 'Onay bekliyor');
      expect(bookReviewStatusLabel('approved'), 'Onaylandı');
      expect(bookReviewStatusLabel('rejected'), 'Reddedildi');
      expect(authorLabel(null), '— (belirtilmemiş)');
      expect(authorLabel('  '), '— (belirtilmemiş)');
      expect(authorLabel('Oğuz Atay'), 'Oğuz Atay');
      expect(bookStatusLabel({'status': 'pending'}), 'Onay bekliyor');
      expect(bookStatusLabel({'status': 'rejected', 'deleted': true}), 'Reddedildi (listeden kaldırıldı)');
      expect(bookStatusLabel({'deleted': false}), 'Okundu', reason: 'eski kitap onaylı');
    });

    test('uyarılar ve sonuç mesajları', () {
      expect(bookReviewWarnings(_item('x', dup: true)).single, contains('XP verilmez'));
      expect(bookReviewWarnings(_item('x', maybe: true)).single, contains('Otomatik birleştirilmedi'));
      expect(bookReviewWarnings(_item('x')), isEmpty);
      expect(bookApproveConfirmText(_item('x')), contains('tahmini taban XP 60'));
      expect(bookApproveConfirmText(_item('x')), contains('GÖNDERİM gününe'));
      expect(bookReviewResultMessage('approve', {'xpAwarded': 40}), 'Kitap onaylandı: 40 XP verildi.');
      expect(bookReviewResultMessage('reject', {}), 'Kitap reddedildi.');
      expect(bookReviewResultMessage('approve', {'alreadyDecided': true}), contains('zaten sonuçlanmış'));
    });
  });

  group('Kitap Onayları sayfası', () {
    Future<(List<String>, List<List<Object?>>)> pump(WidgetTester tester, {List<Map<String, dynamic>>? items}) async {
      final listCalls = <String>[];
      final reviews = <List<Object?>>[];
      await tester.binding.setSurfaceSize(const Size(1100, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(MaterialApp(
        home: BookReviewsPage(
          list: (s) async {
            listCalls.add(s);
            return s == 'pending' ? (items ?? [_item('b1', maybe: true), _item('b2', dup: true)]) : [_item('b9', status: s)];
          },
          review: (item, decision, reason, reasonCode) async {
            reviews.add([item['bookId'], decision, reason]);
            return decision == 'approve' ? {'xpAwarded': 60} : {};
          },
        ),
      ));
      await tester.pumpAndSettle();
      return (listCalls, reviews);
    }

    testWidgets('gerekli bilgiler görünür: kullanıcı, kitap, yazar, sayfa, gönderim tarihi, durum, uyarılar', (tester) async {
      await pump(tester);
      expect(find.text('Kitap b1'), findsOneWidget);
      expect(find.textContaining('Yazar: Yazar · 250 sayfa · Tahmini taban XP: 60'), findsOneWidget);
      expect(find.textContaining('Yazar: — (belirtilmemiş)'), findsOneWidget);
      expect(find.textContaining('Kullanıcı: @ayse_k · Gönderim: 28 Kas 2026 10:00'), findsNWidgets(2));
      expect(find.text('Onay bekliyor'), findsNWidgets(2));
      expect(find.textContaining('Olası tekrar'), findsOneWidget);
      expect(find.textContaining('onaylanırsa XP verilmez'), findsOneWidget);
    });

    testWidgets('onay: onay penceresi → sunucu; ret: gerekçe zorunlu', (tester) async {
      final (_, reviews) = await pump(tester);
      await tester.tap(find.byKey(const Key('approve-b1')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('approve-text')), findsOneWidget);
      await tester.tap(find.byKey(const Key('approve-confirm')));
      await tester.pumpAndSettle();
      expect(reviews.last, ['b1', 'approve', null]);
      expect(find.text('Kitap onaylandı: 60 XP verildi.'), findsOneWidget);

      await tester.tap(find.byKey(const Key('reject-b2')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('reject-confirm')));
      await tester.pump();
      expect(reviews.length, 1, reason: 'gerekçesiz ret gönderilmez');
      await tester.enterText(find.byKey(const Key('reject-reason')), 'Kitap bilgileri hatalı');
      await tester.tap(find.byKey(const Key('reject-confirm')));
      await tester.pumpAndSettle();
      expect(reviews.last, ['b2', 'reject', 'Kitap bilgileri hatalı']);
    });

    testWidgets('filtreler: bekleyen / onaylanan / reddedilen; sonuçlanmışta işlem düğmesi yok', (tester) async {
      final (calls, _) = await pump(tester);
      await tester.tap(find.byKey(const Key('filter-rejected')));
      await tester.pumpAndSettle();
      expect(calls.last, 'rejected');
      expect(find.textContaining('Gerekçe: Yanlış yazar'), findsOneWidget);
      expect(find.byKey(const Key('approve-b9')), findsNothing);
      await tester.tap(find.byKey(const Key('filter-approved')));
      await tester.pumpAndSettle();
      expect(calls.last, 'approved');
    });
  });

  testWidgets('kullanıcı ayrıntısı: bekleyen kitapta silme düğmesi yok; yazarsız eski kayıtta yazar uydurulmaz', (tester) async {
    await initializeDateFormatting('tr_TR');
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: UserBooksTable(
          books: [
            MapEntry('p1', {'title': 'Bekleyen', 'author': 'Y', 'pages': 100, 'status': 'pending', 'deleted': false}),
            MapEntry('a1', {'title': 'Eski', 'pages': 100, 'deleted': false}),
          ],
          busy: const {},
          onDelete: (_, __) {},
        ),
      ),
    ));
    expect(find.byKey(const Key('delete-book-p1')), findsNothing);
    expect(find.byKey(const Key('delete-book-a1')), findsOneWidget);
    expect(find.text('— (belirtilmemiş)'), findsOneWidget);
    expect(find.text('Onay bekliyor'), findsOneWidget);
  });

  test('kaynak denetimi: menüde Kitap Onayları + kırmızı rozet; sayaç seyrek yoklanır (gerçek zamanlı dinleyici yok)', () {
    final main = File('lib/main.dart').readAsStringSync();
    // 2026-12-05: menü öğeleri tek listeden (AdminNavItem) yan menüye ve telefon menüsüne üretilir (shell.dart).
    expect(main.contains("AdminNavItem(Icons.fact_check_outlined, 'Kitap Onayları',"), isTrue);
    expect(main.contains("AdminApi.call('adminBookSubmissionCount')"), isTrue);
    expect(main.contains('Timer.periodic(const Duration(minutes: 1)'), isTrue);
    expect(main.contains("badge: _pendingBooks, badgeKey: const Key('pending-books-badge')"), isTrue);
    final shell = File('lib/shell.dart').readAsStringSync();
    expect(shell.contains('backgroundColor: C.danger'), isTrue, reason: 'rozet kırmızı');
    expect(shell.contains('isLabelVisible: it.badge > 0'), isTrue, reason: 'rozet yalnızca bekleyen varken');
    final page = File('lib/pages/book_reviews_page.dart').readAsStringSync();
    expect(page.contains("AdminApi.call('adminListBookSubmissions'"), isTrue);
    expect(page.contains("AdminApi.call('adminReviewBook'"), isTrue);
    expect(RegExp(r'\.update\(|\.set\(|\.delete\(\)|snapshots\(\)').hasMatch(page), isFalse, reason: 'doğrudan yazma/dinleme yok');
  });
}
