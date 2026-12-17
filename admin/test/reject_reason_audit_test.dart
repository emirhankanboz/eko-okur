// 2026-12-03: kitap reddinde yapılandırılmış kategori + isteğe bağlı açıklama; denetim günlüğünde redakte kayıtlar.
import 'package:eko_okur_admin/access_reason.dart';
import 'package:eko_okur_admin/audit_format.dart';
import 'package:eko_okur_admin/pages/book_reviews_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _item() => {
      'bookId': 'b1', 'uid': 'u1', 'username': 'okur', 'title': 'Kitap', 'author': 'Yazar', 'pages': 120,
      'status': 'pending', 'submittedAt': null, 'review': '',
    };

void main() {
  group('açıklama kuralı (sunucuyla aynı)', () {
    test('kategori yok / Diğer → açıklama zorunlu; kategori yeterli → isteğe bağlı', () {
      expect(reasonWithCodeError('', null), isNotNull);
      expect(reasonWithCodeError('', 'other'), isNotNull);
      expect(reasonWithCodeError('', 'fakeRecord'), isNull);
      expect(reasonWithCodeError('ab', 'fakeRecord'), isNotNull, reason: 'yazılırsa yine en az 3 karakter');
      expect(reasonWithCodeError('Geçerli açıklama', null), isNull);
      expect(adminReasonCodes['reject_book']!.map((e) => e.$1), contains('fakeRecord'));
    });
  });

  group('kitap reddi penceresi', () {
    Future<List<List<Object?>>> pumpAndReject(WidgetTester t, {String? code, String text = ''}) async {
      final reviews = <List<Object?>>[];
      await t.binding.setSurfaceSize(const Size(1100, 1000));
      addTearDown(() => t.binding.setSurfaceSize(null));
      await t.pumpWidget(MaterialApp(
        home: BookReviewsPage(
          list: (s) async => s == 'pending' ? [_item()] : [],
          review: (item, decision, reason, reasonCode) async {
            reviews.add([decision, reason, reasonCode]);
            return {};
          },
        ),
      ));
      await t.pumpAndSettle();
      await t.tap(find.text('Reddet').first);
      await t.pumpAndSettle();
      if (code != null) {
        await t.tap(find.byKey(const Key('reason-code-reject_book')));
        await t.pumpAndSettle();
        await t.tap(find.text(reasonCodeLabel('reject_book', code)!).last);
        await t.pumpAndSettle();
      }
      if (text.isNotEmpty) await t.enterText(find.byKey(const Key('reject-reason')), text);
      await t.tap(find.byKey(const Key('reject-confirm')));
      await t.pumpAndSettle();
      return reviews;
    }

    testWidgets('kategori seçilip açıklama boş bırakılabilir', (t) async {
      final r = await pumpAndReject(t, code: 'duplicateRecord');
      expect(r, [
        ['reject', null, 'duplicateRecord']
      ]);
    });

    testWidgets('kategori yoksa açıklamasız ret gönderilmez', (t) async {
      final r = await pumpAndReject(t);
      expect(r, isEmpty);
      expect(find.byKey(const Key('reject-reason')), findsOneWidget, reason: 'pencere açık kalır, hata gösterilir');
    });

    testWidgets('"Diğer" seçilirse açıklama zorunlu; yazılınca gönderilir', (t) async {
      final r = await pumpAndReject(t, code: 'other');
      expect(r, isEmpty);
      await t.enterText(find.byKey(const Key('reject-reason')), 'Kitap bilgileri eksik');
      await t.tap(find.byKey(const Key('reject-confirm')));
      await t.pumpAndSettle();
      expect(r, [
        ['reject', 'Kitap bilgileri eksik', 'other']
      ]);
    });
  });

  group('denetim günlüğü biçimi', () {
    String ts(dynamic _) => 'TARİH';
    test('redakte kayıt: takma kimlik anlaşılır, kategori görünür, kaldırma notu var', () {
      final v = formatAuditEntry({
        'action': 'delete_user', 'target': 'deleted_abc', 'adminUid': 'A1', 'at': 1, 'redacted': true, 'reasonCode': 'harassment',
      }, ts);
      expect(v.redacted, isTrue);
      expect(v.title, 'Hesap silme → silinmiş kullanıcı (takma kimlik)');
      expect(v.subtitle, contains('kategori: Taciz / rahatsız etme'));
      expect(v.subtitle, contains('kişisel bilgiler ve serbest açıklama kaldırıldı'));
      expect(v.subtitle, contains('yönetici: A1'));
    });
    test('redakte kayıtta kategori yoksa "kaydedilmemiş" (uydurulmaz); normal kayıt gerekçeyi gösterir', () {
      final r = formatAuditEntry({'action': 'view_email', 'target': 'deleted_x', 'adminUid': 'A', 'redacted': true}, ts);
      expect(r.subtitle, contains('kategori: kaydedilmemiş'));
      final n = formatAuditEntry({'action': 'view_email', 'target': 'U1', 'adminUid': 'A', 'reason': 'Ödül teslimatı', 'reasonCode': 'rewardDelivery'}, ts);
      expect(n.redacted, isFalse);
      expect(n.title, 'E-posta görüntüleme → U1');
      expect(n.subtitle, contains('kategori: Ödül teslimatı'));
      expect(n.subtitle, contains('gerekçe: Ödül teslimatı'));
      expect(n.subtitle, isNot(contains('kaldırıldı')));
    });
  });
}
