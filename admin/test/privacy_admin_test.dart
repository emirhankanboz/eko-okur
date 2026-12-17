// 2026-11-27: Teslim kanıtını paylaşılabilir bağlantı olmadan açma, sahipsiz kanıt kaydı ve erişim gerekçesi.
import 'dart:io';

import 'package:eko_okur_admin/access_reason.dart';
import 'package:eko_okur_admin/pages/claims_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Erişim gerekçesi', () {
    test('sınırlar 3–200 (kırpılmış), sunucu doğrulamasıyla aynı', () {
      expect(accessReasonError('ab'), isNotNull);
      expect(accessReasonError('   ab   '), isNotNull);
      expect(accessReasonError('abc'), isNull);
      expect(accessReasonError('x' * 200), isNull);
      expect(accessReasonError('x' * 201), isNotNull);
      final server = File('../functions/src/callable/admin.ts').readAsStringSync();
      expect(server, contains("str(d.reason, 'Erişim gerekçesi', $accessReasonMin, $accessReasonMax)"));
    });

    test('Türkçe kişisel/hassas veri uyarısı diyalogda gösterilir; gerekçe kırpılarak gönderilir', () {
      expect(accessReasonWarning, contains('kişisel veya hassas bilgi'));
      final page = File('lib/pages/users_page.dart').readAsStringSync();
      expect(page, contains('helperText: accessReasonWarning'));
      expect(page, contains('maxLength: accessReasonMax'));
      expect(page, contains('accessReasonError(reason.text)'));
      expect(page, contains("'reason': reason.text.trim()"));
    });

    test('T-4: kitap silme gerekçesinin kullanıcıya gösterildiği diyalogda açıkça belirtilir', () {
      expect(bookDeleteReasonWarning, contains('kullanıcıya'));
      expect(bookDeleteReasonWarning, contains('Kişisel veya hassas bilgi yazmayın'));
      final dialog = File('lib/pages/book_delete_dialog.dart').readAsStringSync();
      expect(dialog, contains('helperText: bookDeleteReasonWarning'));
    });

    testWidgets('uyarı metni dar diyalogda taşmadan görünür', (t) async {
      await t.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 320,
            child: TextField(
              maxLength: accessReasonMax,
              decoration: const InputDecoration(labelText: 'Gerekçe', helperText: accessReasonWarning, helperMaxLines: 3),
            ),
          ),
        ),
      ));
      expect(find.textContaining('kişisel veya hassas'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  });

  group('Teslim kanıtı', () {
    test('paylaşılabilir indirme bağlantısı üretilmez; Storage kurallarına tabi bayt indirme kullanılır', () {
      final s = File('lib/pages/claims_page.dart').readAsStringSync();
      expect(s.contains('.getDownloadURL('), isFalse, reason: 'paylaşılabilir bağlantı çağrısı olmamalı');
      // Storage istemci SDK'sı hiç kullanılmaz (Firebase API okuması erişim anahtarı ekleyebiliyor): sunucu fonksiyonu
      expect(s.contains('FirebaseStorage.'), isFalse);
      expect(s, contains("AdminApi.call('adminGetClaimProof', {'claimId': claimId})"));
      expect(s, contains('openBytesInNewTab(bytes,'));
      expect(s, contains("openClaimProof(context, d.id)"));
      // Hata mesajında yol/bağlantı yok
      expect(s, contains("'Kanıt dosyası açılamadı (\${e.runtimeType}).'"));
      final web = File('lib/platform/bytes_viewer_web.dart').readAsStringSync();
      expect(web, contains('URL.createObjectURL'));
      expect(web, contains('revokeObjectURL'));
    });

    test('içerik türü yüklemedeki eşlemeyle aynı', () {
      expect(proofContentType('claimProofs/a/1.pdf'), 'application/pdf');
      expect(proofContentType('claimProofs/a/1.PNG'), 'image/png');
      expect(proofContentType('claimProofs/a/1.jpg'), 'image/jpeg');
      expect(proofMaxBytes, 5 * 1024 * 1024);
    });

    test('talep güncellenemezse yüklenen dosya sahipsiz olarak bildirilir (silinmez)', () {
      final s = File('lib/pages/claims_page.dart').readAsStringSync();
      final i = s.indexOf("AdminApi.call('adminUpdateClaim'");
      final j = s.indexOf("AdminApi.call('adminRecordOrphanProof'");
      expect(i, greaterThan(0));
      expect(j, greaterThan(i));
      expect(s.contains('.delete()'), isFalse);
    });
  });
}
