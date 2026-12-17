// Yönetici paneli moderasyon (2026-11-28): saf kurallar + kaynak denetimleri + onay penceresi davranışı.
import 'dart:io';

import 'package:eko_okur_admin/moderation_rules.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Kitap etiketleri', () {
    test('durum: okundu / kullanıcı sildi / yönetici sildi', () {
      expect(bookStatusLabel({'deleted': false}), 'Okundu');
      expect(bookStatusLabel({'deleted': true}), 'Silindi (kullanıcı)');
      expect(bookStatusLabel({'deleted': true, 'deletedBy': 'admin'}), 'Silindi (yönetici)');
      expect(bookXpLabel({'xpAwarded': 40}), '40 XP');
      expect(bookXpLabel({'xpAwarded': 0, 'duplicate': true}), '0 XP (yinelenen kitap)');
    });
  });

  group('Hesap silme onayı (güçlü onay)', () {
    String? err({String typed = 'ayse_k', String name = 'ayse_k', String reason = 'Uygunsuz ad', bool ack = true}) =>
        deleteUserConfirmError(typedUsername: typed, username: name, reason: reason, acknowledged: ack);

    test('kullanıcı adı birebir (büyük/küçük harf duyarsız), gerekçe 3–200, geri alınamaz onayı zorunlu', () {
      expect(err(), isNull);
      expect(err(typed: ' AYSE_K '), isNull);
      expect(err(typed: 'ayse'), isNotNull);
      expect(err(typed: ''), isNotNull);
      expect(err(name: '', typed: ''), isNotNull, reason: 'kullanıcı adı bilinmiyorsa onay verilemez');
      expect(err(reason: 'ab'), isNotNull);
      expect(err(reason: 'x' * 201), isNotNull);
      expect(err(ack: false), isNotNull);
    });
  });

  test('şikâyet etiketleri Türkçe ve sunucu nedenleriyle aynı küme', () {
    final ts = File('../functions/src/callable/social.ts').readAsStringSync();
    final m = RegExp(r"REPORT_REASONS = \[([^\]]+)\]").firstMatch(ts)!;
    final server = RegExp(r"'(\w+)'").allMatches(m[1]!).map((x) => x[1]!).toSet();
    expect(reportReasonLabels.keys.toSet(), server);
    expect(reportResolutionLabel('accountDeleted'), 'Hesap silindi');
  });

  test('kaynak denetimi: panel işlemleri sunucu fonksiyonlarıyla; gerekçe ve onay adı gönderilir; Şikâyetler menüsü', () {
    final details = File('lib/pages/user_details.dart').readAsStringSync();
    // K10 (2026-12-03): isteğe bağlı yapılandırılmış kategori eklendi; gerekçe ve XP geri alma aynen gönderilir.
    expect(details.contains("{'uid': widget.uid, 'bookId': bookId, 'reason': choice.reason, if (choice.reasonCode != null) 'reasonCode': choice.reasonCode, if (choice.revokeXp) 'revokeXp': true}"),
        isTrue, reason: 'XP geri alma yalnızca seçilirse gönderilir (varsayılan kapalı)');
    expect(details.contains("AdminApi.call('adminBookXpPreview'"), isTrue, reason: 'miktar sunucudan');
    expect(details.contains("'confirmUsername': typed.text.trim()"), isTrue);
    expect(details.contains('deleteUserConfirmError('), isTrue);
    expect(details.contains('barrierDismissible: false'), isTrue, reason: 'hesap silme penceresi dışarı tıklayınca kapanmaz');
    expect(RegExp(r'\.delete\(\)|\.update\(|\.set\(').hasMatch(details), isFalse, reason: 'istemciden doğrudan yazma yok');
    final reports = File('lib/pages/reports_page.dart').readAsStringSync();
    expect(reports.contains("AdminApi.call('adminListReports'"), isTrue);
    expect(reports.contains("AdminApi.call('adminResolveReport'"), isTrue);
    final main = File('lib/main.dart').readAsStringSync();
    expect(main.contains("AdminNavItem(Icons.flag_outlined, 'Şikâyetler')"), isTrue);
    expect(main.contains('ReportsPage()'), isTrue);
    expect(File('lib/pages/users_page.dart').readAsStringSync().contains('showUserDetails(context'), isTrue);
  });
}
