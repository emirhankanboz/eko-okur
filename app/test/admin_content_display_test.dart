// 2026-11-27: admin panelinde oluşturulan/düzenlenen içerik mobil uygulamada seçili dile göre.
// Belge biçimleri admin/lib/content_rules.dart (questionPayload / rewardCreatePayload) çıktısıyla BİREBİR
// aynıdır (admin/test/bilingual_content_test.dart aynı alan kümesini doğrular).
import 'package:eko_okur/core/content_l10n.dart';
import 'package:eko_okur/core/l10n.dart';
import 'package:eko_okur/features/market/market_screen.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

final tr = lookupAppLocalizations(const Locale('tr'));
final en = lookupAppLocalizations(const Locale('en'));

void main() {
  // questionPayload(...) + sayfanın eklediği zaman damgaları (burada önemsiz)
  final panelQuestion = <String, dynamic>{
    'category': 'general',
    'text': 'Panelden eklenen soru metni?',
    'options': ['Bir', 'İki', 'Üç', 'Dört'],
    'text_en': 'Question added from the panel?',
    'options_en': ['One', 'Two', 'Three', 'Four'],
    'correctIndex': 3,
    'explanation': null,
    'published': true,
  };
  // startQuiz/startDuelLeg istemciye yalnızca bunları gönderir (doğru cevap yok)
  final served = {for (final k in ['text', 'options', 'text_en', 'options_en']) k: panelQuestion[k]};

  test('panel sorusu: Türkçede Türkçe, İngilizcede İngilizce; aynı indeks aynı cevap', () {
    final t = localizedQuestion(served, tr), e = localizedQuestion(served, en);
    expect(t.text, 'Panelden eklenen soru metni?');
    expect(e.text, 'Question added from the panel?');
    expect(e.options, ['One', 'Two', 'Three', 'Four']);
    final ci = panelQuestion['correctIndex'] as int;
    expect(t.options[ci], 'Dört');
    expect(e.options[ci], 'Four');
  });

  test('panelden İngilizcesi tamamlanan eski soru da İngilizce görünür; tamamlanmamış olan Türkçe', () {
    final legacy = {'text': 'Örnek çevre sorusu?', 'options': ['Plastik', 'Ağaç', 'Yakıt', 'Cam']};
    expect(localizedQuestion(legacy, en).text, 'Örnek çevre sorusu?');
    final completed = {...legacy, 'text_en': 'Sample environment question?', 'options_en': ['Plastic', 'Wood', 'Fuel', 'Glass']};
    expect(localizedQuestion(completed, en).options[1], 'Wood');
  });

  test('panelden eklenen ödül ve talep adı seçili dile göre', () {
    final reward = <String, dynamic>{
      'name': 'Kitap Ayracı',
      'description': 'Ahşap kitap ayracı.',
      'name_en': 'Bookmark',
      'description_en': 'A wooden bookmark.',
      'priceXp': 3000,
      'stock': 20,
      'icon': null,
      'active': true,
      'order': 4,
    };
    expect(localizedField(reward, 'name', tr), 'Kitap Ayracı');
    expect(localizedField(reward, 'name', en), 'Bookmark');
    expect(localizedField(reward, 'description', en), 'A wooden bookmark.');
    final claim = {'rewardId': 'x', 'rewardName': 'Kitap Ayracı'};
    expect(claimRewardName(claim, reward, en), 'Bookmark');
    expect(claimRewardName(claim, reward, tr), 'Kitap Ayracı');
    expect(claimIconKey({'rewardId': 'x', 'rewardIcon': null}), isNull); // simgesiz ödül → varsayılan
  });
}
