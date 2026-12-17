// İki dilli içerik yönetimi (2026-11-27): saf kurallar + soru/ödül form diyalogları.
import 'dart:async';

import 'package:eko_okur_admin/content_rules.dart';
import 'package:eko_okur_admin/core.dart';
import 'package:eko_okur_admin/pages/question_form.dart';
import 'package:eko_okur_admin/pages/reward_form.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

QuestionDraft _validQ() => QuestionDraft(
      category: 'general',
      text: 'Fransa\'nın başkenti neresidir?',
      options: ['Liyon', 'Nis', 'Paris', 'Lille'],
      textEn: 'What is the capital of France?',
      optionsEn: ['Lyon', 'Nice', 'Paris', 'Lille'],
      correctIndex: 2,
      explanation: '',
      published: true,
    );

final _bilingualDoc = <String, dynamic>{
  'category': 'general',
  'text': 'Fransa\'nın başkenti neresidir?',
  'options': ['Liyon', 'Nis', 'Paris', 'Lille'],
  'text_en': 'What is the capital of France?',
  'options_en': ['Lyon', 'Nice', 'Paris', 'Lille'],
  'correctIndex': 2,
  'explanation': null,
  'published': true,
};
final _legacyDoc = <String, dynamic>{
  'category': 'environment',
  'text': 'Örnek çevre sorusu?',
  'options': ['Örnek seçenek A', 'Örnek seçenek B', 'Örnek seçenek C', 'Örnek seçenek D'],
  'correctIndex': 1,
  'explanation': null,
  'published': true,
};
final _rewardDoc = <String, dynamic>{
  'name': 'Bez Çanta',
  'description': 'Eko Okur bez çanta.',
  'name_en': 'Cloth Bag',
  'description_en': 'An Eko Okur cloth bag.',
  'priceXp': 5000,
  'stock': 50,
  'icon': 'bag',
  'active': true,
  'order': 1,
};
final _legacyReward = <String, dynamic>{'name': 'Fidan Dikme', 'description': 'Bağış.', 'priceXp': 10000, 'stock': 5, 'active': true};

/// Diyaloğu gerçek kullanımdaki gibi showDialog ile açar.
Future<void> _open(WidgetTester t, Widget dialog, {Size size = const Size(1280, 900)}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(
    theme: adminTheme(),
    home: Scaffold(
      body: Builder(
        builder: (c) => Center(
          child: TextButton(onPressed: () => showDialog<bool>(context: c, builder: (_) => dialog), child: const Text('aç')),
        ),
      ),
    ),
  ));
  await t.tap(find.text('aç'));
  await t.pumpAndSettle();
}

Future<void> _type(WidgetTester t, String key, String text) async {
  final f = find.byKey(ValueKey(key));
  await t.ensureVisible(f);
  await t.enterText(f, text);
  await t.pump();
}

Future<void> _tapKey(WidgetTester t, String key) async {
  final f = find.byKey(ValueKey(key));
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pump();
}

Future<void> _fillNewQuestion(WidgetTester t) async {
  final q = _validQ();
  await _type(t, 'q-text', q.text);
  for (var i = 0; i < 4; i++) {
    await _type(t, 'q-option$i', q.options[i]);
  }
  await _type(t, 'q-textEn', q.textEn);
  for (var i = 0; i < 4; i++) {
    await _type(t, 'q-optionEn$i', q.optionsEn[i]);
  }
}

void main() {
  group('Saf kurallar — sorular', () {
    test('eksiksiz iki dilli soru geçerli; yazılacak veri Türkçe yapıyı korur', () {
      final q = _validQ();
      expect(validateQuestion(q), isEmpty);
      final p = questionPayload(q);
      expect(p.keys.toSet(), {'category', 'text', 'options', 'text_en', 'options_en', 'correctIndex', 'explanation', 'published'});
      expect(p['options'], ['Liyon', 'Nis', 'Paris', 'Lille']);
      expect(p['options_en'], ['Lyon', 'Nice', 'Paris', 'Lille']);
      expect(p['correctIndex'], 2);
      expect((p['options'] as List)[2], 'Paris');
      expect((p['options_en'] as List)[2], 'Paris');
      expect(p['explanation'], isNull);
    });

    test('İngilizce alanlar eksikse kaydetme engellenir (Türkçe mesajlar)', () {
      final q = _validQ()
        ..textEn = ''
        ..optionsEn = ['Lyon', '', 'Paris', 'Lille'];
      final e = validateQuestion(q);
      expect(e['textEn'], 'İngilizce soru metni zorunludur.');
      expect(e['optionEn1'], 'İngilizce B seçeneği zorunludur.');
      expect(e.containsKey('text'), isFalse);
    });

    test('her dilde dört geçerli ve birbirinden farklı seçenek', () {
      final q = _validQ()..optionsEn = ['Paris', 'Nice', 'paris', 'Lille'];
      expect(validateQuestion(q)['optionEn2'], contains('A seçeneğiyle aynı olamaz'));
      expect(validateQuestion(_validQ()..text = 'Kısa')['text'], contains('en az 5'));
      expect(validateQuestion(_validQ()..category = 'x')['category'], isNotNull);
    });

    test('eski (İngilizcesiz) belge açılır; İngilizce alanlar boş gelir ve kaydetmek için zorunludur', () {
      final d = QuestionDraft.fromDoc(_legacyDoc);
      expect(d.text, 'Örnek çevre sorusu?');
      expect(d.correctIndex, 1);
      expect(d.textEn, '');
      expect(d.optionsEn, ['', '', '', '']);
      expect(questionHasEnglish(_legacyDoc), isFalse);
      expect(questionHasEnglish(_bilingualDoc), isTrue);
      expect(validateQuestion(d, original: QuestionDraft.fromDoc(_legacyDoc)).containsKey('textEn'), isTrue);
      // eski belgede İngilizce yoktu → çeviri güncelliği uyarısı gerekmez
      expect(staleQuestionFields(QuestionDraft.fromDoc(_legacyDoc), d..text = 'Örnek soru ne demektir?'), isEmpty);
    });

    test('Türkçe değişip İngilizce değişmezse açık onay gerekir', () {
      final orig = QuestionDraft.fromDoc(_bilingualDoc);
      final cur = orig.copy()
        ..text = 'Fransa\'nın başkenti hangi şehirdir?'
        ..options[1] = 'Antalya';
      expect(staleQuestionFields(orig, cur), ['Soru metni', 'B seçeneği']);
      expect(validateQuestion(cur, original: orig)['staleConfirm'], isNotNull);
      expect(validateQuestion(cur, original: orig, staleConfirmed: true), isEmpty);
      // İngilizcesi de güncellenen alan uyarı listesinden çıkar
      cur
        ..textEn = 'Which city is the capital of France?'
        ..optionsEn[1] = 'Antalya';
      expect(staleQuestionFields(orig, cur), isEmpty);
      expect(validateQuestion(cur, original: orig), isEmpty);
    });
  });

  group('Saf kurallar — ödüller ve stok', () {
    test('yeni ödülde iki dil zorunlu; mesajlar Türkçe', () {
      final r = RewardDraft.empty()
        ..name = 'Bez Çanta'
        ..description = 'Açıklama'
        ..priceXp = '5000';
      final e = validateReward(r);
      expect(e['nameEn'], 'İngilizce ödül adı zorunludur.');
      expect(e['descriptionEn'], 'İngilizce açıklama zorunludur.');
      r
        ..nameEn = 'Cloth Bag'
        ..descriptionEn = 'Desc';
      expect(validateReward(r), isEmpty);
      expect(validateReward(r..priceXp = '0')['priceXp'], isNotNull);
      expect(validateReward(r..priceXp = '5000'..stock = '-1')['stock'], isNotNull);
    });

    test('düzenlemede İngilizce alan boşaltılamaz (silinmez)', () {
      final r = RewardDraft.fromDoc(_rewardDoc)..nameEn = '  ';
      expect(validateReward(r, original: RewardDraft.fromDoc(_rewardDoc))['nameEn'], isNotNull);
    });

    test('Türkçe ad değişip İngilizce değişmezse onay gerekir', () {
      final o = RewardDraft.fromDoc(_rewardDoc);
      final c = o.copy()..name = 'Kanvas Çanta';
      expect(staleRewardFields(o, c), ['Ödül adı']);
      expect(validateReward(c, original: o)['staleConfirm'], isNotNull);
      expect(validateReward(c, original: o, staleConfirmed: true), isEmpty);
    });

    test('stok değiştirilmediyse patch stok İÇERMEZ (eş zamanlı talep düşüşü korunur); fiyat aynen', () {
      final form = RewardDraft.fromDoc(_rewardDoc)..descriptionEn = 'New text';
      final plan = planRewardUpdate(form: form, loadedStock: 50, currentStock: 47);
      expect(plan.conflict, isNull);
      expect(plan.patch.containsKey('stock'), isFalse);
      expect(plan.patch['priceXp'], 5000);
      expect(plan.patch['name_en'], 'Cloth Bag');
      expect(plan.patch['description_en'], 'New text');
    });

    test('stok değiştirildi + bu arada stok değişti → çakışma, hiçbir şey yazılmaz', () {
      final form = RewardDraft.fromDoc(_rewardDoc)..stock = '60';
      final plan = planRewardUpdate(form: form, loadedStock: 50, currentStock: 49);
      expect(plan.conflict, contains('açtığınızda: 50, şimdi: 49'));
      expect(plan.patch, isEmpty);
      final ok = planRewardUpdate(form: form, loadedStock: 50, currentStock: 50);
      expect(ok.conflict, isNull);
      expect(ok.patch['stock'], 60);
      final unlimited = planRewardUpdate(form: form..stock = '', loadedStock: 50, currentStock: 50);
      expect(unlimited.patch.containsKey('stock'), isTrue);
      expect(unlimited.patch['stock'], isNull);
    });

    test('yeni ödül verisi iki dilli; kaydetme hata mesajı teknik ayrıntı içermez', () {
      final r = RewardDraft.fromDoc(_rewardDoc);
      final p = rewardCreatePayload(r, order: 4);
      expect(p, {
        'name': 'Bez Çanta',
        'description': 'Eko Okur bez çanta.',
        'name_en': 'Cloth Bag',
        'description_en': 'An Eko Okur cloth bag.',
        'priceXp': 5000,
        'stock': 50,
        'icon': 'bag',
        'active': true,
        'order': 4,
      });
      final m = adminSaveErrorMessage(Exception('[cloud_firestore/permission-denied] projects/your-firebase-project-id ...'));
      expect(m, 'Kaydedilemedi: bu işlem için yönetici yetkisi gerekli.');
      expect(adminSaveErrorMessage(StateError('x')).contains('StateError'), isFalse);
    });
  });

  group('Soru formu', () {
    testWidgets('yeni iki dilli soru: tüm alanlar doluyken kaydedilir; sıra ve doğru cevap korunur', (t) async {
      QuestionDraft? saved;
      await _open(t, QuestionFormDialog(defaultCategory: 'general', onSubmit: (d) async => saved = d));
      expect(find.text('Türkçe içerik'), findsOneWidget);
      expect(find.text('İngilizce içerik'), findsOneWidget);
      await _fillNewQuestion(t);
      await _tapKey(t, 'q-correct');
      await t.tap(find.descendant(of: find.byKey(const ValueKey('q-correct')), matching: find.text('C')));
      await t.pump();
      await _tapKey(t, 'q-save');
      await t.pumpAndSettle();
      expect(saved, isNotNull);
      final p = questionPayload(saved!);
      expect(p['options'], ['Liyon', 'Nis', 'Paris', 'Lille']);
      expect(p['options_en'], ['Lyon', 'Nice', 'Paris', 'Lille']);
      expect(p['correctIndex'], 2);
      expect(p['category'], 'general');
      expect(find.byType(QuestionFormDialog), findsNothing); // başarıda kapanır
    });

    testWidgets('İngilizce eksikken kaydetme engellenir, Türkçe hata gösterilir', (t) async {
      var calls = 0;
      await _open(t, QuestionFormDialog(onSubmit: (_) async => calls++));
      await _type(t, 'q-text', 'Türkçe soru metni burada?');
      for (var i = 0; i < 4; i++) {
        await _type(t, 'q-option$i', 'Seçenek $i');
      }
      await _tapKey(t, 'q-save');
      await t.pumpAndSettle();
      expect(calls, 0);
      expect(find.text('İngilizce soru metni zorunludur.'), findsOneWidget);
      expect(find.byKey(const ValueKey('q-invalid')), findsOneWidget);
      expect(find.byType(QuestionFormDialog), findsOneWidget);
    });

    testWidgets('mevcut iki dilli soru: iki dil otomatik yüklenir; değişmeden kaydedilir', (t) async {
      QuestionDraft? saved;
      await _open(t, QuestionFormDialog(initial: _bilingualDoc, onSubmit: (d) async => saved = d));
      expect(find.text('What is the capital of France?'), findsOneWidget);
      expect(find.text('Nice'), findsOneWidget);
      expect(find.byKey(const ValueKey('q-legacy-notice')), findsNothing);
      await _tapKey(t, 'q-save');
      await t.pumpAndSettle();
      expect(questionPayload(saved!), {..._bilingualDoc});
    });

    testWidgets('İngilizcesi eksik eski soru açılır, uyarı gösterilir; İngilizce doldurulunca kaydedilir', (t) async {
      QuestionDraft? saved;
      await _open(t, QuestionFormDialog(initial: _legacyDoc, onSubmit: (d) async => saved = d));
      expect(find.byKey(const ValueKey('q-legacy-notice')), findsOneWidget);
      expect(find.text('Örnek çevre sorusu?'), findsOneWidget);
      await _tapKey(t, 'q-save');
      await t.pumpAndSettle();
      expect(saved, isNull);
      await _type(t, 'q-textEn', 'Sample environment question?');
      for (final (i, o) in ['Sample option A', 'Sample option B', 'Sample option C', 'Sample option D'].indexed) {
        await _type(t, 'q-optionEn$i', o);
      }
      await _tapKey(t, 'q-save');
      await t.pumpAndSettle();
      final p = questionPayload(saved!);
      expect(p['text'], 'Örnek çevre sorusu?'); // Türkçe değişmedi
      expect(p['options'], _legacyDoc['options']);
      expect(p['correctIndex'], 1);
      expect(p['options_en'], ['Sample option A', 'Sample option B', 'Sample option C', 'Sample option D']);
    });

    testWidgets('Türkçe değişince çeviri uyarısı + açık onay olmadan kaydedilmez', (t) async {
      QuestionDraft? saved;
      await _open(t, QuestionFormDialog(initial: _bilingualDoc, onSubmit: (d) async => saved = d));
      await _type(t, 'q-option1', 'Antalya');
      expect(find.byKey(const ValueKey('q-stale')), findsOneWidget);
      expect(find.textContaining('B seçeneği'), findsWidgets);
      await _tapKey(t, 'q-save');
      await t.pumpAndSettle();
      expect(saved, isNull);
      expect(find.text('Türkçe içerik değişti; İngilizce karşılığını kontrol edip onaylayın.'), findsOneWidget);
      await _tapKey(t, 'stale-confirm');
      await _tapKey(t, 'q-save');
      await t.pumpAndSettle();
      expect(saved!.options[1], 'Antalya');
      expect(saved!.optionsEn[1], 'Nice'); // yönetici bilinçli olarak onayladı
    });

    testWidgets('kaydetme hatasında form açık kalır, girilenler korunur; çift gönderim engellenir', (t) async {
      final pending = Completer<void>();
      var calls = 0;
      await _open(t, QuestionFormDialog(
        initial: _bilingualDoc,
        onSubmit: (_) {
          calls++;
          return pending.future;
        },
      ));
      await _type(t, 'q-textEn', 'What is the capital city of Türkiye?');
      await _tapKey(t, 'q-save');
      await t.tap(find.byKey(const ValueKey('q-save')), warnIfMissed: false); // ikinci dokunuş
      await t.pump();
      expect(calls, 1);
      pending.completeError(Exception('[cloud_firestore/unavailable] The service is currently unavailable.'));
      await t.pumpAndSettle();
      expect(find.byType(QuestionFormDialog), findsOneWidget);
      expect(find.text('What is the capital city of Türkiye?'), findsOneWidget);
      expect(find.textContaining('sunucuya ulaşılamadı'), findsOneWidget);
      expect(find.textContaining('cloud_firestore'), findsNothing);
    });

    for (final size in const [Size(800, 600), Size(1280, 800)]) {
      testWidgets('taşma yok ${size.width.toInt()}×${size.height.toInt()} (yeni + eski + uyarılı)', (t) async {
        await _open(t, QuestionFormDialog(initial: _legacyDoc, onSubmit: (_) async {}), size: size);
        await _type(t, 'q-text', 'Örnek soru ne demektir acaba?');
        await _tapKey(t, 'q-save');
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      });
    }
  });

  group('Ödül formu', () {
    testWidgets('yeni iki dilli ödül', (t) async {
      RewardDraft? saved;
      await _open(t, RewardFormDialog(onSubmit: (d, _) async => saved = d));
      await _tapKey(t, 'r-save');
      await t.pumpAndSettle();
      expect(saved, isNull);
      expect(find.text('İngilizce ödül adı zorunludur.'), findsOneWidget);
      await _type(t, 'r-name', 'Kitap Ayracı');
      await _type(t, 'r-description', 'Ahşap kitap ayracı.');
      await _type(t, 'r-nameEn', 'Bookmark');
      await _type(t, 'r-descriptionEn', 'A wooden bookmark.');
      await _type(t, 'r-priceXp', '3000');
      await _type(t, 'r-stock', '20');
      await _tapKey(t, 'r-save');
      await t.pumpAndSettle();
      final p = rewardCreatePayload(saved!, order: 4);
      expect(p['name_en'], 'Bookmark');
      expect(p['priceXp'], 3000);
      expect(p['stock'], 20);
      expect(p['active'], false);
    });

    testWidgets('mevcut ödül: iki dil yüklenir; stok/fiyat değişmeden kaydedilir', (t) async {
      RewardDraft? saved;
      int? loaded;
      await _open(t, RewardFormDialog(initial: _rewardDoc, onSubmit: (d, l) async {
        saved = d;
        loaded = l;
      }));
      expect(find.text('Cloth Bag'), findsOneWidget);
      expect(find.text('An Eko Okur cloth bag.'), findsOneWidget);
      await _type(t, 'r-descriptionEn', 'An Eko Okur canvas bag.');
      await _tapKey(t, 'r-save');
      await t.pumpAndSettle();
      expect(loaded, 50);
      final plan = planRewardUpdate(form: saved!, loadedStock: loaded, currentStock: 49);
      expect(plan.patch.containsKey('stock'), isFalse);
      expect(plan.patch['priceXp'], 5000);
      expect(plan.patch['name_en'], 'Cloth Bag');
    });

    testWidgets('İngilizcesi eksik eski ödül: uyarı; İngilizce boşken kaydedilmez', (t) async {
      var calls = 0;
      await _open(t, RewardFormDialog(initial: _legacyReward, onSubmit: (_, __) async => calls++));
      expect(find.byKey(const ValueKey('r-legacy-notice')), findsOneWidget);
      await _tapKey(t, 'r-save');
      await t.pumpAndSettle();
      expect(calls, 0);
      expect(find.text('İngilizce açıklama zorunludur.'), findsOneWidget);
    });

    testWidgets('stok çakışması: form açık kalır, mesaj gösterilir; ikinci kayıtta yeni taban kullanılır', (t) async {
      final bases = <int?>[];
      var attempt = 0;
      await _open(t, RewardFormDialog(
        initial: _rewardDoc,
        onSubmit: (d, loaded) async {
          bases.add(loaded);
          if (attempt++ == 0) throw RewardStockConflict('Stok siz düzenlerken değişti (açtığınızda: 50, şimdi: 48).', 48);
        },
      ));
      await _type(t, 'r-stock', '70');
      await _tapKey(t, 'r-save');
      await t.pumpAndSettle();
      expect(find.byType(RewardFormDialog), findsOneWidget);
      expect(find.textContaining('Stok siz düzenlerken değişti'), findsOneWidget);
      expect(find.text('70'), findsOneWidget); // girilen değer korunur
      await _tapKey(t, 'r-save');
      await t.pumpAndSettle();
      expect(bases, [50, 48]);
      expect(find.byType(RewardFormDialog), findsNothing);
    });

    for (final size in const [Size(800, 600), Size(1280, 800)]) {
      testWidgets('taşma yok ${size.width.toInt()}×${size.height.toInt()}', (t) async {
        await _open(t, RewardFormDialog(initial: _legacyReward, onSubmit: (_, __) async {}), size: size);
        await _type(t, 'r-name', 'Fidan');
        await _tapKey(t, 'r-save');
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      });
    }
  });
}
