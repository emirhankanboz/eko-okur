import 'package:eko_okur_admin/core.dart';
import 'package:eko_okur_admin/pages/xp_breakdown.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

Map<String, dynamic> sample({bool complete = true}) => {
      'uid': 'u1',
      'username': 'okur',
      'totalXp': 310,
      'spendableXp': 250,
      'accountAgeDays': 12,
      'claim': {'id': 'c1', 'priceXp': 5000, 'status': 'pending'},
      'dailyCaps': {'book': 100, 'eco': 100, 'quiz': 100, 'game': 100},
      'coverage': {
        'ledgerCount': complete ? 12 : 5000,
        'scanned': complete ? 12 : 1500,
        'complete': complete,
        'cap': 1500,
        'oldestDayKey': '2026-09-01',
        'newestDayKey': '2026-11-28',
      },
      'earned': {'book': 160, 'eco': 15, 'quiz': 100, 'game': 60, 'questDaily': 5, 'questWeekly': 30, 'other': 0},
      'earnedTotal': 370,
      'revoked': 60,
      'revokeUnrecovered': 20,
      'spent': 180,
      'refunded': 100,
      'windows': {
        'last7': {
          'fromDayKey': '2026-11-22',
          'earned': {'book': 0, 'eco': 10, 'quiz': 100, 'game': 60, 'questDaily': 5, 'questWeekly': 0, 'other': 0},
          'earnedTotal': 175,
          'activeDays': 3,
          'complete': complete,
        },
        'last30': {
          'fromDayKey': '2026-10-30',
          'earned': {'book': 160, 'eco': 10, 'quiz': 100, 'game': 60, 'questDaily': 5, 'questWeekly': 30, 'other': 0},
          'earnedTotal': 365,
          'activeDays': 6,
          'complete': true,
        },
      },
      'capDaysLast30': {'book': 1, 'eco': 0, 'quiz': 1, 'game': 0},
      'reconciliation': complete
          ? {'ledgerTotalXp': 310, 'profileTotalXp': 310, 'totalDiff': 0, 'ledgerSpendableXp': 250, 'profileSpendableXp': 250, 'spendableDiff': 0}
          : null,
    };

Widget host(Widget child) => MaterialApp(
      theme: adminTheme(),
      home: Scaffold(body: SingleChildScrollView(child: SizedBox(width: 900, child: child))),
    );

void main() {
  setUpAll(() => initializeDateFormatting('tr_TR'));

  testWidgets('analiz YALNIZCA düğmeye basınca yüklenir (ekran açılınca okuma yok)', (t) async {
    var calls = 0;
    Map<String, dynamic>? sent;
    await t.binding.setSurfaceSize(const Size(1200, 1400));
    await t.pumpWidget(host(XpBreakdownCard(
      claimId: 'c1',
      loader: (d) async {
        calls++;
        sent = d;
        return sample();
      },
    )));
    await t.pump();
    expect(calls, 0);
    expect(find.text('Analizi yükle'), findsOneWidget);
    await t.tap(find.byKey(const Key('xp-breakdown-load')));
    await t.pumpAndSettle();
    expect(calls, 1);
    expect(sent, {'claimId': 'c1'});
    expect(find.text('Kitap okuma'), findsOneWidget);
    expect(find.text('Atık Avcısı'), findsOneWidget);
    expect(find.text('Çevre faaliyetleri'), findsOneWidget);
    expect(find.text('Bilgi yarışması (quiz)'), findsOneWidget);
    expect(find.text('Günlük görevler (günün ilk açılışı dahil)'), findsOneWidget);
    expect(find.text('Haftalık görevler'), findsOneWidget);
    expect(find.text('Diğer / tanımsız kayıt'), findsNothing, reason: '0 ise gösterilmez');
    expect(find.text('5.000 XP'), findsOneWidget, reason: 'talep maliyeti');
    expect(find.textContaining('Tüm XP geçmişi incelendi: 12 kayıt'), findsOneWidget);
    expect(find.text('Profil bakiyesi XP hareketleriyle birebir uyumlu.'), findsOneWidget);
    expect(find.textContaining('60 XP (20 XP harcandığı için'), findsOneWidget);
    expect(find.textContaining('Düello ve rozetler XP kazandırmaz'), findsOneWidget);
    // Tarafsız dil: suçlayıcı/otomatik karar ifadesi yok.
    for (final w in ['hile', 'şüpheli', 'engellendi', 'otomatik reddedildi']) {
      expect(find.textContaining(w), findsNothing, reason: w);
    }
    await t.binding.setSurfaceSize(null);
  });

  testWidgets('kısmi geçmiş: uyarı, "≥" değerler, kesin uyum iddiası yok', (t) async {
    await t.binding.setSurfaceSize(const Size(1200, 1400));
    await t.pumpWidget(host(XpBreakdownView(data: sample(complete: false))));
    await t.pump();
    expect(find.textContaining('KISMİ: toplam 5.000 kaydın yalnızca en yeni 1.500 kaydı'), findsOneWidget);
    expect(find.text('İncelenen aralık'), findsOneWidget);
    expect(find.text('Son 7 gün (kısmi)'), findsOneWidget);
    expect(find.text('≥ 175'), findsOneWidget);
    expect(find.byKey(const Key('xp-reconciliation')), findsNothing);
    await t.binding.setSurfaceSize(null);
  });

  testWidgets('yükleme hatası kullanıcıya gösterilir; veri yoksa yeniden denenebilir', (t) async {
    await t.pumpWidget(host(XpBreakdownCard(uid: 'u1', loader: (_) async => throw Exception('Yönetici yetkisi gerekli.'))));
    await t.tap(find.byKey(const Key('xp-breakdown-load')));
    await t.pumpAndSettle();
    expect(find.text('Analiz yüklenemedi: Yönetici yetkisi gerekli.'), findsOneWidget);
    expect(find.byKey(const Key('xp-breakdown-load')), findsOneWidget);
  });

  test('metin yardımcıları', () {
    expect(fmtDayKey('2026-11-28'), '28.11.2026');
    expect(fmtDayKey(null), '-');
    expect(xpCoverageText({'ledgerCount': 0}), 'XP hareketi kaydı yok.');
    expect(xpReconciliationText({'totalDiff': 5, 'spendableDiff': -10}), contains('toplam: +5'));
    expect(xpReconciliationText({'totalDiff': 5, 'spendableDiff': -10}), contains('tek başına kötüye kullanım göstergesi değildir'));
    expect(xpCapDaysText({'book': 0}, {'book': 100}), contains('ulaşılmadı'));
    expect(xpCapDaysText({'quiz': 3}, {'quiz': 100}), contains('Quiz: 3 gün (sınır 100 XP)'));
  });
}
