// Yönetici kitap silmesinde XP geri alma (2026-11-28): saf metinler + onay penceresi davranışı.
import 'dart:async';

import 'package:eko_okur_admin/moderation_rules.dart';
import 'package:eko_okur_admin/pages/book_delete_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _preview = <String, dynamic>{
  'earned': 60, 'recoverable': 15, 'unrecoverable': 45, 'pendingClaims': 1, 'deleted': false, 'xpRevoked': false,
};

Future<BookDeleteChoice?> _open(WidgetTester tester, Future<Map<String, dynamic>> Function() load) async {
  final result = Completer<BookDeleteChoice?>();
  await tester.binding.setSurfaceSize(const Size(1000, 900));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(MaterialApp(
    home: Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: FilledButton(
            onPressed: () async => result.complete(await showBookDeleteDialog(context, title: 'Sahte Kitap', loadPreview: load)),
            child: const Text('aç'),
          ),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('aç'));
  await tester.pumpAndSettle();
  return null;
}

void main() {
  group('metinler', () {
    test('önizleme: kazanılan, geri alınacak ve geri alınamayacak miktarlar', () {
      final t = xpRevokePreviewText(_preview);
      expect(t, contains('kazanılan XP: 60'));
      expect(t, contains('geri alınacak: 15 XP'));
      expect(t, contains('geri alınamayacak: 45 XP'));
      expect(xpRevokePreviewText({..._preview, 'unrecoverable': 0, 'recoverable': 60}), isNot(contains('geri alınamayacak')));
      expect(xpRevokePreviewText({'earned': 0}), contains('XP kazandırmamış'));
    });

    test('bekleyen talep uyarısı: talep varsa; iptal/iade edilmediği söylenir', () {
      expect(pendingClaimsWarning(_preview), allOf(contains('1 bekleyen ödül talebi'), contains('iptal veya iade EDİLMEZ')));
      expect(pendingClaimsWarning({'pendingClaims': 0}), isNull);
      expect(pendingClaimsWarning({}), isNull);
    });

    test('sonuç mesajı: geri alınamayan miktar gösterilir', () {
      expect(bookDeleteResultMessage(null), 'Kitap silindi');
      expect(bookDeleteResultMessage(null, alreadyDeleted: true), contains('zaten silinmişti'));
      final m = bookDeleteResultMessage({'revokedTotal': 60, 'recovered': 15, 'unrecovered': 45});
      expect(m, allOf(contains('60 XP düşüldü'), contains('15 XP geri alındı'), contains('45 XP harcandığı için geri alınamadı')));
      expect(bookDeleteResultMessage({'revokedTotal': 40, 'recovered': 40, 'unrecovered': 0}), isNot(contains('alınamadı')));
      expect(bookDeleteResultMessage({'revokedTotal': 0, 'recovered': 0, 'unrecovered': 0}), contains('XP kazandırmamıştı'));
    });

    test('durum etiketi: yönetici + XP geri alındı', () {
      expect(bookStatusLabel({'deleted': true, 'deletedBy': 'admin', 'xpRevoked': true}), 'Silindi (yönetici, XP geri alındı)');
      expect(bookStatusLabel({'deleted': true, 'deletedBy': 'admin'}), 'Silindi (yönetici)');
      expect(bookStatusLabel({'deleted': true}), 'Silindi (kullanıcı)');
    });
  });

  group('onay penceresi', () {
    testWidgets('varsayılan KAPALI; miktar sunucu önizlemesinden gösterilir; işaretlenince uyarı + düğme metni değişir', (tester) async {
      BookDeleteChoice? choice;
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: FilledButton(
              onPressed: () async =>
                  choice = await showBookDeleteDialog(context, title: 'Sahte Kitap', loadPreview: () async => _preview),
              child: const Text('aç'),
            ),
          ),
        ),
      ));
      await tester.binding.setSurfaceSize(const Size(1000, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.tap(find.text('aç'));
      await tester.pumpAndSettle();

      final box = tester.widget<CheckboxListTile>(find.byKey(const Key('revoke-xp')));
      expect(box.value, isFalse, reason: 'varsayılan kapalı');
      expect(find.textContaining('kazanılan XP: 60'), findsOneWidget);
      expect(find.textContaining('geri alınamayacak: 45 XP'), findsOneWidget);
      expect(find.byKey(const Key('pending-claims-warning')), findsNothing);
      expect(find.text('Kitabı sil'), findsWidgets);

      // Gerekçesiz onay reddedilir
      await tester.tap(find.byKey(const Key('book-delete-confirm')));
      await tester.pump();
      expect(find.byType(BookDeleteDialog), findsOneWidget);

      await tester.tap(find.byKey(const Key('revoke-xp')));
      await tester.pump();
      expect(find.byKey(const Key('pending-claims-warning')), findsOneWidget);
      expect(find.text("Kitabı sil ve XP'yi geri al"), findsOneWidget);

      await tester.enterText(find.byKey(const Key('book-delete-reason')), 'Sahte kitap kaydı');
      await tester.tap(find.byKey(const Key('book-delete-confirm')));
      await tester.pumpAndSettle();
      expect(choice!.revokeXp, isTrue);
      expect(choice!.reason, 'Sahte kitap kaydı');
    });

    testWidgets('seçenek işaretlenmezse revokeXp=false döner', (tester) async {
      BookDeleteChoice? choice;
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: FilledButton(
              onPressed: () async =>
                  choice = await showBookDeleteDialog(context, title: 'K', loadPreview: () async => _preview),
              child: const Text('aç'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('aç'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('book-delete-reason')), 'Sahte kitap');
      await tester.tap(find.byKey(const Key('book-delete-confirm')));
      await tester.pumpAndSettle();
      expect(choice!.revokeXp, isFalse);
    });

    testWidgets('XP kazandırmamış kitapta seçenek kapalı; önizleme hatasında seçenek yok ama silme yapılabilir', (tester) async {
      await _open(tester, () async => {'earned': 0, 'recoverable': 0, 'unrecoverable': 0, 'pendingClaims': 0});
      expect(tester.widget<CheckboxListTile>(find.byKey(const Key('revoke-xp'))).onChanged, isNull);
      expect(find.textContaining('XP kazandırmamış'), findsOneWidget);
      await tester.tap(find.text('Vazgeç'));
      await tester.pumpAndSettle();

      await _open(tester, () async => throw Exception('Bağlantı hatası'));
      expect(find.byKey(const Key('revoke-xp')), findsNothing);
      expect(find.byKey(const Key('xp-preview-error')), findsOneWidget);
      expect(find.byKey(const Key('book-delete-confirm')), findsOneWidget);
    });
  });
}
