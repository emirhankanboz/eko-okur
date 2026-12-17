import 'package:eko_okur/core/api.dart';
import 'package:eko_okur/core/constants.dart';
import 'package:eko_okur/core/periods.dart';
import 'package:eko_okur/features/game/waste_items.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Doğrulayıcılar', () {
    test('e-posta', () {
      expect(Validators.email('a@b.co'), isNull);
      expect(Validators.email('ab.co'), isNotNull);
      expect(Validators.email(''), isNotNull);
    });
    test('şifre en az 8 karakter, harf ve rakam', () {
      expect(Validators.password('abc12345'), isNull);
      expect(Validators.password('abcdefgh'), isNotNull);
      expect(Validators.password('a1'), isNotNull);
    });
    test('kullanıcı adı', () {
      expect(Validators.username('eko_okur1'), isNull);
      expect(Validators.username('ab'), isNotNull);
      expect(Validators.username('çok-kötü'), isNotNull);
    });
    test('değerlendirme en az 50 karakter', () {
      expect(Validators.required('a' * 49, 'Değerlendirme', min: 50), isNotNull);
      expect(Validators.required('a' * 50, 'Değerlendirme', min: 50), isNull);
    });
  });

  test('kitap XP tablosu (gösterim) sunucuyla aynı', () {
    expect(XpRules.bookXp(29), 0);
    expect(XpRules.bookXp(30), 20);
    expect(XpRules.bookXp(100), 40);
    expect(XpRules.bookXp(200), 60);
  });

  test('atık listesi sunucu ile aynı uzunlukta ve kutular geçerli', () {
    expect(wasteItems.length, 16);
    final binIds = bins.map((b) => b.id).toSet();
    for (final w in wasteItems) {
      expect(binIds.contains(w.bin), isTrue, reason: w.id);
    }
    expect(wasteItems.first.id, 'pet_bottle');
    expect(wasteItems.last.id, 'bread');
  });

  test('Türkiye saatine göre dönem anahtarları', () {
    expect(Periods.dayKey(DateTime.utc(2026, 11, 10, 21, 30)), '2026-11-11');
    expect(Periods.weekKey(DateTime.utc(2026, 11, 15, 20, 59)), '2026-W46');
    expect(Periods.weekKey(DateTime.utc(2026, 11, 15, 21, 0)), '2026-W47');
    expect(Periods.weekKey(DateTime.utc(2027, 1, 1, 9)), '2026-W53');
  });
}
