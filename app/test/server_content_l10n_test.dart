// L-Aşama 4: sunucu hata sebepleri, iki dilli soru/ödül gösterimi ve Auth e-posta dili.
import 'dart:io';

import 'package:eko_okur/core/api.dart';
import 'package:eko_okur/core/content_l10n.dart';
import 'package:eko_okur/core/l10n.dart';
import 'package:eko_okur/core/server_errors.dart';
import 'package:eko_okur/features/market/market_screen.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

final tr = lookupAppLocalizations(const Locale('tr'));
final en = lookupAppLocalizations(const Locale('en'));

/// Sunucunun TEK KAYNAĞI (functions/src/lib/errors.ts) — test çalışma dizini app/.
final _errorsTs = File('../functions/src/lib/errors.ts').readAsStringSync();

Map<String, String> _serverTemplates() => {
      for (final m in RegExp(r"^  ([a-zA-Z]+): \(p?\) => [`']([^`']*)[`'],$", multiLine: true).allMatches(_errorsTs))
        m[1]!: m[2]!,
    };
Map<String, String> _serverFields() => {
      for (final m in RegExp(r"^  '([^']+)': '([a-zA-Z]+)',$", multiLine: true).allMatches(_errorsTs)) m[2]!: m[1]!,
    };

AppException _err(String reason, [Map<String, dynamic>? params, String msg = 'Sunucu mesajı']) =>
    AppException(msg, code: 'failed-precondition', details: {'reason': reason, if (params != null) 'params': params});

void main() {
  group('Sunucu hata sebepleri', () {
    test('sunucudaki her istemci sebebinin TR + EN metni var (yönetici paneli sebepleri hariç)', () {
      final server = _serverTemplates().keys.where((r) => !r.startsWith('admin') && r != 'adminRequired').toSet();
      expect(server.length, greaterThanOrEqualTo(50));
      expect(server.difference({...serverReasonIds, 'internal'}), isEmpty);
      final params = {'field': 'bookTitle', 'min': 2, 'max': 9, 'limit': 10, 'days': 3};
      for (final r in server) {
        expect(serverReasonMessage(tr, r, params), isNotNull, reason: r);
        expect(serverReasonMessage(en, r, params), isNotNull, reason: r);
      }
    });

    test('Türkçe ARB metinleri sunucu şablonlarıyla BİREBİR aynı (tek kaynak)', () {
      final fields = _serverFields();
      expect(fields.length, 31); // 2026-11-27: + 'Metin dili' (textLanguage, onay dili doğrulaması)
      for (final e in fields.entries) {
        expect(serverFieldLabel(tr, e.key), e.value, reason: e.key);
        expect(serverFieldLabel(en, e.key), isNotNull, reason: e.key);
      }
      const p = {'field': 'pageCount', 'min': 1, 'max': 5000, 'limit': 10, 'days': 3};
      _serverTemplates().forEach((reason, tpl) {
        // 'internal': istemci `localKey: unexpected` ile L-Aşama 3'ün genel metnini gösterir (bilinçli).
        if (reason.startsWith('admin') || reason == 'internal') return;
        final expected = tpl
            .replaceAll(r'${p.label}', 'Sayfa sayısı')
            .replaceAll(r'${p.min}', '1')
            .replaceAll(r'${p.max}', '5000')
            .replaceAll(r'${p.limit}', '10')
            .replaceAll(r'${p.days}', '3');
        expect(serverReasonMessage(tr, reason, p), expected, reason: reason);
      });
    });

    test('İngilizce metinler Türkçe içermez ve parametreleri doğru yerleştirir', () {
      for (final r in serverReasonIds) {
        final m = serverReasonMessage(en, r, {'field': 'username', 'min': 3, 'max': 20, 'limit': 1, 'days': 3})!;
        expect(RegExp(r'[çğıöşüÇĞİÖŞÜ]').hasMatch(m), isFalse, reason: '$r: $m');
      }
      expect(serverReasonMessage(en, 'fieldTooShort', {'field': 'username', 'min': 3}), 'Username must be at least 3 characters.');
      expect(serverReasonMessage(en, 'fieldOutOfRange', {'field': 'pageCount', 'min': 1, 'max': 5000}),
          'Page count must be between 1 and 5000.');
      expect(serverReasonMessage(en, 'dailyBookLimit', {'limit': 1}), 'You can add at most 1 book per day.');
      expect(serverReasonMessage(en, 'dailyBookLimit', {'limit': 10}), 'You can add at most 10 books per day.');
      expect(serverReasonMessage(en, 'accountTooNew', {'days': 3}), 'Your account must be at least 3 days old to claim a reward.');
      expect(serverReasonMessage(tr, 'accountTooNew', {'days': 3}), 'Ödül talebi için hesabın en az 3 günlük olmalı.');
    });

    test('authErrorMessage: bilinen sebep seçili dilde; bilinmeyen sebep güvenli geri dönüş', () {
      final e = _err('friendSelf', null, 'Kendine arkadaşlık isteği gönderemezsin.');
      expect(authErrorMessage(e, en), "You can't send a friend request to yourself.");
      expect(authErrorMessage(e, tr), 'Kendine arkadaşlık isteği gönderemezsin.');
      expect(authErrorMessage(e), 'Kendine arkadaşlık isteği gönderemezsin.');
      // Bilinmeyen sebep (yeni sunucu, eski uygulama): 2026-11-27'den beri HER İKİ dilde güvenli genel metin
      final unknown = _err('someFutureReason', null, 'Yeni bir sunucu hatası.');
      expect(authErrorMessage(unknown, tr), tr.errorUnexpected);
      expect(authErrorMessage(unknown, en), en.errorUnexpected);
      // Bilinmeyen alan anahtarı da aynı geri dönüşü kullanır
      final badField = _err('fieldRequired', {'field': 'mystery'}, 'Gizem gerekli.');
      expect(authErrorMessage(badField, tr), tr.errorUnexpected);
      expect(authErrorMessage(badField, en), en.errorUnexpected);
      // Var olan detay anahtarları korunur, sebep okunur
      final ev = AppException('x', code: 'failed-precondition', details: {'emailNotVerified': true, 'reason': 'emailNotVerified'});
      expect(ev.details!['emailNotVerified'], isTrue);
      expect(authErrorMessage(ev, en), 'Please verify your email address before claiming a reward.');
      // Uygulama içi yerel anahtar önceliklidir
      expect(authErrorMessage(AppException('x', code: 'internal', localKey: 'unexpected', details: {'reason': 'internal'}), en),
          en.errorUnexpected);
      expect(_err('x').reason, 'x');
      expect(AppException('m').reason, isNull);
      expect(_err('fieldTooShort', {'field': 'username', 'min': 3}).params, {'field': 'username', 'min': 3});
    });
  });

  group('İki dilli sorular', () {
    final q = <String, dynamic>{
      'text': 'Fransa\'nın başkenti neresidir?',
      'options': ['Liyon', 'Nis', 'Paris', 'Lille'],
      'text_en': 'What is the capital of France?',
      'options_en': ['Lyon', 'Nice', 'Paris', 'Lille'],
    };
    test('dil seçimi + Türkçe geri dönüş', () {
      expect(localizedQuestion(q, tr).text, 'Fransa\'nın başkenti neresidir?');
      expect(localizedQuestion(q, en).text, 'What is the capital of France?');
      expect(localizedQuestion(q, en).options, ['Lyon', 'Nice', 'Paris', 'Lille']);
      final old = {'text': 'Eski soru?', 'options': ['a', 'b', 'c', 'd']};
      expect(localizedQuestion(old, en).text, 'Eski soru?');
      expect(localizedQuestion({...q, 'options_en': ['A', 'B', 'C']}, en).text, q['text']);
      expect(localizedQuestion({...q, 'text_en': ' '}, en).options, q['options']);
      expect(localizedQuestion({...q, 'options_en': ['A', 'B', '', 'D']}, en).options, q['options']);
    });
    test('seçenek sırası iki dilde aynı → aynı indeks aynı cevap', () {
      final t = localizedQuestion(q, tr), e = localizedQuestion(q, en);
      expect(t.options.indexOf('Paris'), 2);
      expect(e.options.indexOf('Paris'), 2);
      expect(t.options.length, e.options.length);
    });
  });

  group('İki dilli ödüller ve geçmiş talepler', () {
    final reward = <String, dynamic>{
      'name': 'Bez Çanta',
      'description': 'Açıklama',
      'name_en': 'Cloth Bag',
      'description_en': 'Description',
    };
    test('ödül adı/açıklaması seçili dilde; İngilizce yoksa Türkçe', () {
      expect(localizedField(reward, 'name', en), 'Cloth Bag');
      expect(localizedField(reward, 'name', tr), 'Bez Çanta');
      expect(localizedField(reward, 'description', en), 'Description');
      expect(localizedField({'name': 'Eski Ödül'}, 'name', en), 'Eski Ödül');
      expect(localizedField({'name': 'Eski', 'name_en': ''}, 'name', en), 'Eski');
      expect(localizedField(null, 'name', en), isNull);
    });
    test('geçmiş talep: Türkçede özgün ad, İngilizcede güncel ödülün name_en alanı', () {
      final claim = {'rewardId': 'cloth_bag', 'rewardName': 'Bez Çanta'};
      expect(claimRewardName(claim, reward, tr), 'Bez Çanta');
      expect(claimRewardName(claim, reward, en), 'Cloth Bag');
      expect(claimRewardName(claim, null, en), 'Bez Çanta'); // ödül silinmiş/okunamadı
      expect(claimRewardName({'rewardId': 'x'}, null, en), en.marketRewardFallbackName);
      // talep belgesi değişmedi
      expect(claim, {'rewardId': 'cloth_bag', 'rewardName': 'Bez Çanta'});
    });
  });

  test('Firebase Auth e-posta dili seçili dile göre', () {
    expect(authEmailLanguageCode(tr), 'tr');
    expect(authEmailLanguageCode(en), 'en');
    expect(authEmailLanguageCode(lookupAppLocalizations(const Locale('en', 'GB'))), 'en');
    // Kaynakta sabit 'tr' kalmadı
    final hard = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart') && f.readAsStringSync().contains("setLanguageCode('tr')"))
        .toList();
    expect(hard, isEmpty);
  });
}
