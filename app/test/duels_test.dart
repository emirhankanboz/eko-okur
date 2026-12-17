import 'package:eko_okur/features/social/duels_tab.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Düello filtre etiketleri', () {
    test('her filtre için Türkçe etiket döner', () {
      expect(duelFilterLabel(DuelFilter.active), 'Aktif');
      expect(duelFilterLabel(DuelFilter.completed), 'Tamamlanan');
      expect(duelFilterLabel(DuelFilter.cancelled), 'İptal Edilen');
      expect(duelFilterLabel(DuelFilter.expired), 'Süresi Dolan');
    });
  });

  group('hasPendingDuelAttention', () {
    test('açık ve henüz başlanmamış bir düello varsa true döner', () {
      expect(
        hasPendingDuelAttention([
          {'overallStatus': 'open', 'myLegStatus': 'not_started'},
        ]),
        true,
      );
    });

    test('kendi bölümünü başlatmış veya tamamlamışsa dikkat gerektirmez', () {
      expect(
        hasPendingDuelAttention([
          {'overallStatus': 'open', 'myLegStatus': 'in_progress'},
          {'overallStatus': 'open', 'myLegStatus': 'done'},
        ]),
        false,
      );
    });

    test('tamamlanmış/iptal/süresi dolmuş düellolar dikkat gerektirmez', () {
      expect(
        hasPendingDuelAttention([
          {'overallStatus': 'completed', 'myLegStatus': 'done'},
          {'overallStatus': 'cancelled', 'myLegStatus': 'not_started'},
          {'overallStatus': 'voided', 'myLegStatus': 'not_started'},
        ]),
        false,
      );
    });

    test('boş liste için false döner', () {
      expect(hasPendingDuelAttention(const []), false);
    });
  });
}
