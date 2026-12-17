// K10 (2026-12-03): yapılandırılmış gerekçe kategorileri — panel ile sunucu (ADMIN_REASON_CODES) AYNI kodları kullanır.
import 'dart:io';

import 'package:eko_okur_admin/access_reason.dart';
import 'package:eko_okur_admin/pages/book_delete_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, List<String>> _serverCodes() {
  final src = File('../functions/src/lib/auditRedaction.ts').readAsStringSync();
  final block = RegExp(r'export const ADMIN_REASON_CODES = \{([\s\S]*?)\} as const;').firstMatch(src)!.group(1)!;
  final out = <String, List<String>>{};
  for (final m in RegExp(r"(\w+): \[([^\]]*)\]").allMatches(block)) {
    out[m.group(1)!] = RegExp(r"'(\w+)'").allMatches(m.group(2)!).map((x) => x.group(1)!).toList();
  }
  return out;
}

void main() {
  test('panel kategorileri sunucudakilerle aynı (kategori yoksa uydurulmaz)', () {
    final server = _serverCodes();
    for (final e in adminReasonCodes.entries) {
      expect(e.value.map((x) => x.$1).toList(), server[e.key], reason: e.key);
    }
    expect(adminReasonCodes.keys.toSet(), containsAll(['delete_user', 'delete_book', 'view_email']));
  });

  test('uyarı: açıklama hesap silinince kaldırılır, kategori korunur; kişisel veri yazılmaz', () {
    expect(accessReasonWarning, contains('kişisel veya hassas bilgi'));
    expect(accessReasonWarning, contains('kategori korunur'));
  });

  test('kitap silme seçimi kategoriyi taşır (isteğe bağlı)', () {
    expect(const BookDeleteChoice('Gerekçe', false).reasonCode, isNull);
    expect(const BookDeleteChoice('Gerekçe', true, 'fakeRecord').reasonCode, 'fakeRecord');
  });

  testWidgets('kategori alanı: varsayılan "Seçilmedi", seçim bildirilir', (t) async {
    String? picked = 'x';
    await t.pumpWidget(MaterialApp(
      home: Scaffold(body: ReasonCodeField(action: 'delete_user', value: null, onChanged: (v) => picked = v)),
    ));
    expect(find.text('Seçilmedi'), findsOneWidget);
    await t.tap(find.byKey(const Key('reason-code-delete_user')));
    await t.pumpAndSettle();
    await t.tap(find.text('Taciz / rahatsız etme').last);
    await t.pumpAndSettle();
    expect(picked, 'harassment');
  });

  test('panel çağrıları kategoriyi gönderir', () {
    expect(File('lib/pages/user_details.dart').readAsStringSync(), contains("'reasonCode': reasonCode"));
    expect(File('lib/pages/users_page.dart').readAsStringSync(), contains("'reasonCode': reasonCode"));
    expect(File('lib/pages/claims_page.dart').readAsStringSync(), contains("'reasonCode': 'rewardDelivery'"));
  });
}
