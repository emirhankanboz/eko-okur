// 2026-12-03: U1–U7 etkin olmayan metin taslakları + açıklamasız kitap reddinde kategori adının gösterilmesi.
import 'dart:convert';
import 'dart:io';

import 'package:eko_okur/features/auth/app_texts_next_draft.dart';
import 'package:eko_okur/features/books/books_screen.dart';
import 'package:eko_okur/l10n/app_localizations_en.dart';
import 'package:eko_okur/l10n/app_localizations_tr.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _arb(String lang) => jsonDecode(File('lib/l10n/app_$lang.arb').readAsStringSync()) as Map<String, dynamic>;

void main() {
  group('U1–U7 taslakları ETKİN DEĞİL', () {
    test('TR/EN aynı anahtarlar; her anahtar ARB\'de var; yer tutucular korunur', () {
      expect(appTextsNextDraftTr.keys.toSet(), appTextsNextDraftEn.keys.toSet());
      final tr = _arb('tr');
      for (final k in appTextsNextDraftTr.keys) {
        expect(tr.containsKey(k), isTrue, reason: k);
        for (final ph in RegExp(r'\{\w+\}').allMatches('${tr[k]}').map((m) => m.group(0)!)) {
          expect(appTextsNextDraftTr[k], contains(ph), reason: '$k $ph');
          expect(appTextsNextDraftEn[k], contains(ph), reason: '$k $ph');
        }
      }
      expect(appTextsNextDraftLabel, contains('etkin değil'));
    });

    test('ARB\'deki mevcut değerler DEĞİŞMEDİ (taslaklar farklı); hiçbir ekran taslağı içe aktarmaz', () {
      final tr = _arb('tr');
      for (final k in ['legalInfoAppealBody', 'booksAdminDeletedAppeal', 'legalInfoDeletionBody', 'privacyFooter', 'deleteAccountBody', 'consentKvkkCheckbox']) {
        expect(tr[k], isNot(appTextsNextDraftTr[k]), reason: k);
      }
      expect('${tr['legalInfoAppealBody']}', contains('işlemden itibaren'), reason: 'aktif metin aynen');
      expect(appTextsNextDraftTr['legalInfoAppealBody'], contains('kararı öğrendiğin tarihten'));
      expect(appTextsNextDraftTr['legalInfoDeletionBody'], contains('Profil > Gizlilik ve Güvenlik > Hesabımı sil'));
      expect(appTextsNextDraftTr['consentKvkkCheckbox'], startsWith('[hukukçu kararı'), reason: 'karar uydurulmaz');
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
        if (f.path.endsWith('app_texts_next_draft.dart')) continue;
        expect(f.readAsStringSync().contains('app_texts_next_draft'), isFalse, reason: f.path);
      }
    });
  });

  group('açıklamasız kitap reddi', () {
    test('açıklama varsa o; yoksa kategorinin bu dildeki adı; ikisi de yoksa boş', () {
      final tr = AppLocalizationsTr();
      final en = AppLocalizationsEn();
      expect(bookRejectReasonText(tr, {'rejectReason': 'Sayfa sayısı hatalı', 'rejectReasonCode': 'invalidInfo'}), 'Sayfa sayısı hatalı');
      expect(bookRejectReasonText(tr, {'rejectReason': null, 'rejectReasonCode': 'duplicateRecord'}), 'Yinelenen kayıt');
      expect(bookRejectReasonText(en, {'rejectReasonCode': 'duplicateRecord'}), 'Duplicate record');
      expect(bookRejectReasonText(tr, {}), '');
      expect(bookRejectReasonText(tr, {'rejectReasonCode': 'bilinmeyen'}), '');
    });
  });
}
