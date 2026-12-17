// D1 (2026-11-28): sıralama önbelleği — gerçek zamanlı dinleyici yerine tek seferlik sorgu + TTL + birleştirme.
import 'dart:async';
import 'package:eko_okur/core/theme.dart';
import 'package:eko_okur/features/social/leaderboard_screen.dart';
import 'package:eko_okur/services/leaderboard_cache.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/test_l10n.dart';

List<LeaderEntry> _rows(int n, {String prefix = 'u', int top = 500}) => [
      for (var i = 0; i < n; i++)
        LeaderEntry('$prefix$i', {'displayName': 'Kişi $i', 'username': 'k$i', 'weeklyXp': top - i, 'totalXp': top - i}),
    ];

void main() {
  late DateTime clock;
  late List<String> calls;
  Object? failWith;

  setUp(() {
    clock = DateTime(2026, 11, 28, 12);
    calls = [];
    failWith = null;
    LeaderboardCache.clear();
    LeaderboardCache.now = () => clock;
    LeaderboardCache.fetchCount = 0;
    LeaderboardCache.ownFetchCount = 0;
    LeaderboardCache.debugFetch = (week, limit) async {
      calls.add('${week ?? 'all'}:$limit');
      if (failWith != null) throw failWith!;
      return _rows(limit);
    };
  });
  tearDown(() {
    LeaderboardCache.debugFetchOwn = null;
    LeaderboardCache.debugCountAbove = null;
    LeaderboardCache.debugFetch = null;
    LeaderboardCache.now = DateTime.now;
    LeaderboardCache.clear();
  });

  Future<List<LeaderEntry>> load({String uid = 'me', int xp = 100, String? week = '2026-W48', int limit = 50, bool force = false}) =>
      LeaderboardCache.load(uid: uid, ownXp: xp, weekKey: week, limit: limit, force: force);

  test('ekranın tekrar açılması TTL içinde yeniden okumaz; TTL dolunca bir kez okur', () async {
    await load();
    await load();
    clock = clock.add(const Duration(minutes: 4));
    await load();
    expect(calls, ['2026-W48:50']);
    clock = clock.add(const Duration(minutes: 2));
    await load();
    expect(calls, ['2026-W48:50', '2026-W48:50']);
  });

  test('eşzamanlı özdeş istekler tek sorguda birleşir', () async {
    final r = await Future.wait([load(), load(), load()]);
    expect(calls.length, 1);
    expect(identical(r[0], r[1]), isTrue);
  });

  test('ilk 50 tazeyse ana sayfa ilk 5 ek okuma yapmadan dilimlenir', () async {
    await load(limit: 50);
    final top5 = await load(limit: 5);
    expect(top5.map((e) => e.uid), ['u0', 'u1', 'u2', 'u3', 'u4']);
    expect(calls, ['2026-W48:50']);
  });

  test('elle yenileme: en az 15 sn aralıkla; arada gelen yenilemeler önbellekten', () async {
    await load();
    await load(force: true);
    expect(calls.length, 1, reason: 'çok sık zorlamalı yenileme yeni sorgu üretmez');
    clock = clock.add(const Duration(seconds: 16));
    await load(force: true);
    expect(calls.length, 2);
  });

  test('kendi XP\'si değişince (kazanma/geri alma) YENİDEN OKUNMAZ; kendi satırı yerelde güncellenip yeniden sıralanır', () async {
    final items = await load(uid: 'u3', xp: 100);
    await load(uid: 'u3', xp: 140);
    expect(calls.length, 1, reason: 'ek okuma yok');
    final at = LeaderboardCache.ownXpAtFetch(uid: 'u3', weekKey: '2026-W48');
    expect(at, 100);
    // haftalık: u3 (497) kesin haftalık XP'si 500 → sırası yükselir (değer TOPLAM farkından tahmin edilmez)
    final up = LeaderboardCache.mergeOwn(items,
        uid: 'u3', ownXpNow: 103, ownXpAtFetch: at, weekly: true, limit: 50, ownWeeklyNow: 500);
    expect(up.firstWhere((e) => e.uid == 'u3').data['weeklyXp'], 500);
    expect(up.indexWhere((e) => e.uid == 'u3'), lessThan(2), reason: 'sırası yükselir');
    // haftalık değer bilinmiyorsa (okuma sürüyor) satır DEĞİŞTİRİLMEZ
    expect(identical(LeaderboardCache.mergeOwn(items, uid: 'u3', ownXpNow: 103, ownXpAtFetch: at, weekly: true, limit: 50), items),
        isTrue);
    // geri alma: dolu listenin SONUNA düşen satır belirsiz (listenin dışındakiler bilinmez) → gösterilmez
    final down = LeaderboardCache.mergeOwn(items,
        uid: 'u3', ownXpNow: 0, ownXpAtFetch: at, weekly: true, limit: 50, ownWeeklyNow: 0);
    expect(down.any((e) => e.uid == 'u3'), isFalse);
    expect(down.length, 49);
    // geri alma ama hâlâ listenin içinde: yeni sırasına iner
    final mid = LeaderboardCache.mergeOwn(items,
        uid: 'u3', ownXpNow: 80, ownXpAtFetch: at, weekly: true, limit: 50, ownWeeklyNow: 480);
    expect(mid.indexWhere((e) => e.uid == 'u3'), 19, reason: '480 → 19 kişi önde (eşit değerde önceki sıra korunur)');
    expect(mid.length, 50);
    // genel sıralamada listede olmayan kullanıcı yeterli XP ile yerelde eklenir; haftalıkta yalnızca KESİN değerle
    final g = LeaderboardCache.mergeOwn(_rows(5), uid: 'ben', ownXpNow: 999, ownXpAtFetch: 10, weekly: false, limit: 5,
        ownProfile: {'displayName': 'Ben'});
    expect(g.first.uid, 'ben');
    expect(g.length, 5);
    expect(
        LeaderboardCache.mergeOwn(_rows(5), uid: 'ben', ownXpNow: 999, ownXpAtFetch: 10, weekly: true, limit: 5)
            .any((e) => e.uid == 'ben'),
        isFalse);
    expect(
        LeaderboardCache.mergeOwn(_rows(5), uid: 'ben', ownXpNow: 999, ownXpAtFetch: 10, weekly: true, limit: 5, ownWeeklyNow: 600)
            .first
            .uid,
        'ben');
    expect(
        identical(LeaderboardCache.mergeOwn(items, uid: 'u3', ownXpNow: 100, ownXpAtFetch: 100, weekly: true, limit: 50), items),
        isTrue);
  });

  test('hafta değişimi yeni sorgu; eski haftanın kaydı atılır; genel sıralama ayrı', () async {
    await load(week: '2026-W48');
    await load(week: '2026-W49');
    await load(week: null);
    expect(calls, ['2026-W48:50', '2026-W49:50', 'all:50']);
    expect(LeaderboardCache.peek(uid: 'me', weekKey: '2026-W48'), isNull);
    expect(LeaderboardCache.peek(uid: 'me', weekKey: '2026-W49'), isNotNull);
  });

  test('hesap değişimi ve oturum kapanışı önbelleği temizler', () async {
    await load(uid: 'me');
    expect(LeaderboardCache.peek(uid: 'other'), isNull, reason: 'başka hesap öncekinin önbelleğini göremez');
    await load(uid: 'other');
    expect(calls.length, 2);
    LeaderboardCache.clear();
    expect(LeaderboardCache.peek(uid: 'other'), isNull);
    await load(uid: 'other');
    expect(calls.length, 3);
  });

  test('başarısız sorgu önbelleğe alınmaz; son başarılı liste korunur; sonra yeniden denenir', () async {
    await load();
    clock = clock.add(const Duration(minutes: 6));
    failWith = Exception('ağ yok');
    await expectLater(load(), throwsException);
    expect(LeaderboardCache.peek(uid: 'me', weekKey: '2026-W48')!.length, 50, reason: 'eski liste gösterilmeye devam eder');
    failWith = null;
    await load();
    expect(calls.length, 3);
  });

  group('D1 doğruluk (2026-11-28)', () {
    test('haftalık: toplam XP artışı geçmiş haftaya işlendiyse (geç onaylanan kitap) haftalık sıra DEĞİŞMEZ', () async {
      final items = await load(uid: 'u3', xp: 100);
      LeaderboardCache.debugFetchOwn = (uid) async => {'weekKey': '2026-W48', 'weeklyXp': 497}; // haftalık aynı
      final wk = await LeaderboardCache.ownWeekly(uid: 'u3', weekKey: '2026-W48', ownXpNow: 140);
      final m = LeaderboardCache.mergeOwn(items, uid: 'u3', ownXpNow: 140, ownXpAtFetch: 100, weekly: true, limit: 50, ownWeeklyNow: wk);
      expect(identical(m, items), isTrue, reason: 'eski kod 497+40=537 ile 1. sıraya çıkarıyordu');
      // genel sıralamada toplam XP doğru biçimde güncellenir
      final g = LeaderboardCache.mergeOwn(items, uid: 'u3', ownXpNow: 537, ownXpAtFetch: 497, weekly: false, limit: 50);
      expect(g.first.uid, 'u3');
      expect(g.first.data['totalXp'], 537);
    });

    test('kendi haftalık XP okuması: XP değeri başına en çok bir okuma; başka haftaya ait profil → 0; hata önbelleğe alınmaz', () async {
      var fail = false;
      LeaderboardCache.debugFetchOwn = (uid) async {
        if (fail) throw Exception('ağ yok');
        return {'weekKey': '2026-W47', 'weeklyXp': 300};
      };
      expect(await LeaderboardCache.ownWeekly(uid: 'me', weekKey: '2026-W48', ownXpNow: 10), 0, reason: 'eski hafta');
      await LeaderboardCache.ownWeekly(uid: 'me', weekKey: '2026-W48', ownXpNow: 10);
      expect(LeaderboardCache.ownFetchCount, 1);
      fail = true;
      await expectLater(LeaderboardCache.ownWeekly(uid: 'me', weekKey: '2026-W48', ownXpNow: 20), throwsException);
      fail = false;
      await LeaderboardCache.ownWeekly(uid: 'me', weekKey: '2026-W48', ownXpNow: 20);
      expect(LeaderboardCache.ownFetchCount, 3, reason: 'başarısız okuma tekrar denenir');
    });

    test('XP kaybı: önbellek tazeyken bile liste BİR KEZ yeniden okunur; artışta okunmaz', () async {
      await load(xp: 100);
      await load(xp: 150);
      expect(calls.length, 1, reason: 'artış: ek okuma yok');
      await load(xp: 60);
      expect(calls.length, 2, reason: 'azalış: belirsizlik → yeniden oku');
      await load(xp: 60);
      expect(calls.length, 2, reason: 'döngü yok');
    });

    test('hesap değişimi yarışı: önceki hesabın uçuştaki sorgusu yeni hesabın önbelleğine yazılmaz', () async {
      final gate = Completer<void>();
      LeaderboardCache.debugFetch = (week, limit) async {
        calls.add('${week ?? 'all'}:$limit');
        await gate.future;
        return _rows(limit);
      };
      final pending = load(uid: 'eski', xp: 999);
      LeaderboardCache.clear(owner: 'yeni'); // oturum değişti
      gate.complete();
      await pending;
      expect(LeaderboardCache.peek(uid: 'yeni', weekKey: '2026-W48'), isNull);
      expect(LeaderboardCache.ownXpAtFetch(uid: 'yeni', weekKey: '2026-W48'), isNull);
      LeaderboardCache.debugFetch = (week, limit) async => _rows(limit);
      await load(uid: 'yeni', xp: 5);
      expect(LeaderboardCache.ownXpAtFetch(uid: 'yeni', weekKey: '2026-W48'), 5);
    });

    test('oturum kapanışı: kendi haftalık XP önbelleği de temizlenir', () async {
      LeaderboardCache.debugFetchOwn = (uid) async => {'weekKey': '2026-W48', 'weeklyXp': 1};
      await LeaderboardCache.ownWeekly(uid: 'me', weekKey: '2026-W48', ownXpNow: 1);
      LeaderboardCache.clear();
      await LeaderboardCache.ownWeekly(uid: 'me', weekKey: '2026-W48', ownXpNow: 1);
      expect(LeaderboardCache.ownFetchCount, 2);
    });

    test('ana sayfa ilk 5: daha yeni ilk 50 varsa eski 5\'lik kayıt yerine ondan dilimlenir (ek okuma yok)', () async {
      await load(limit: 5);
      clock = clock.add(const Duration(minutes: 6));
      await load(limit: 50);
      final top5 = await load(limit: 5);
      expect(calls, ['2026-W48:5', '2026-W48:50']);
      expect(top5.length, 5);
    });

    test('eşit XP eşit sıra: 1, 2, 2, 4 (sunucunun eşitlik sırasından bağımsız)', () {
      expect(competitionRanks([500, 400, 400, 300]), [1, 2, 2, 4]);
      expect(competitionRanks([10, 10, 10]), [1, 1, 1]);
      expect(competitionRanks([]), isEmpty);
      expect(competitionRanks([9, 8, 7, 7, 7, 1]), [1, 2, 3, 3, 3, 6]);
    });

    test('sıra doğrulama: sizden yüksek XP sayısı + 1; haftalık/genel ayrı', () async {
      final asked = <String>[];
      LeaderboardCache.debugCountAbove = (week, xp) async {
        asked.add('${week ?? 'all'}>$xp');
        return 2;
      };
      expect(await LeaderboardCache.verifyRank(weekKey: '2026-W48', xp: 120), 3);
      expect(await LeaderboardCache.verifyRank(xp: 900), 3);
      expect(asked, ['2026-W48>120', 'all>900']);
    });
  });

  group('LeaderboardLoader', () {
    Widget app(Widget child) => MaterialApp(
          theme: AppTheme.light(),
          localizationsDelegates: ekoTestLocalizationsDelegates,
          home: Scaffold(body: child),
        );
    Widget loader({int xp = 100, bool refreshable = true}) => LeaderboardLoader(
          uid: 'u1',
          ownXp: xp,
          weekKey: '2026-W48',
          limit: 50,
          refreshable: refreshable,
          loading: const Text('yükleniyor'),
          errorBuilder: (c, e) => const Text('hata'),
          builder: (c, items) => ListView(children: [
            for (var i = 0; i < items.length; i++)
              LeaderRow(
                rank: i + 1,
                name: '${items[i].data['displayName']}',
                username: '${items[i].data['username']}',
                xp: (items[i].data['weeklyXp'] as num).toInt(),
                me: items[i].uid == 'u1',
              ),
          ]),
        );

    setUpAll(() => AppTheme.useGoogleFonts = false);

    testWidgets('tek okuma; yeniden çizim yeni sorgu üretmez; ilk üçteki kendi satırında paylaşım düğmesi', (tester) async {
      await tester.pumpWidget(app(loader()));
      await tester.pumpAndSettle();
      expect(find.text('Kişi 0'), findsOneWidget);
      await tester.pumpWidget(app(loader()));
      await tester.pumpAndSettle();
      expect(calls.length, 1);
      // u1 = 2. sıra → yalnızca kendi satırında paylaşım (ilk üç kartı)
      expect(find.byIcon(Icons.ios_share_rounded), findsOneWidget);
    });

    testWidgets('aşağı çekerek yenileme (15 sn sonra) yeni sorgu yapar; hata olursa son liste kalır', (tester) async {
      await tester.pumpWidget(app(loader()));
      await tester.pumpAndSettle();
      clock = clock.add(const Duration(seconds: 20));
      failWith = Exception('ağ yok');
      await tester.fling(find.byType(ListView), const Offset(0, 400), 1000);
      await tester.pumpAndSettle();
      expect(calls.length, 2);
      expect(find.text('Kişi 0'), findsOneWidget, reason: 'hata durumunda eski liste');
      expect(find.text('hata'), findsNothing);
    });

    Widget shareRow({required int rank, required Future<int> Function() verify}) => LeaderRow(
          rank: rank,
          name: 'Ben',
          username: 'ben',
          xp: 120,
          me: true,
          verifyRank: verify,
        );

    testWidgets('paylaşım: önbellekte 2. görünse de doğrulanan sıra 4 ise kart OLUŞTURULMAZ (uyarı)', (tester) async {
      await tester.pumpWidget(app(shareRow(rank: 2, verify: () async => 4)));
      await tester.tap(find.byIcon(Icons.ios_share_rounded));
      await tester.pumpAndSettle();
      expect(find.textContaining('4'), findsWidgets);
      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.textContaining('top 3'), findsOneWidget, reason: 'test uygulaması varsayılan dili: İngilizce');
    });

    testWidgets('paylaşım: doğrulama hatası → kart oluşturulmaz, hata uyarısı', (tester) async {
      await tester.pumpWidget(app(shareRow(rank: 1, verify: () async => throw Exception('ağ'))));
      await tester.tap(find.byIcon(Icons.ios_share_rounded));
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.textContaining('could not be verified'), findsOneWidget);
    });

    testWidgets('ilk 3 dışında kendi satırında paylaşım düğmesi yok; başkasının satırında yok', (tester) async {
      await tester.pumpWidget(app(Column(children: [
        LeaderRow(rank: 4, name: 'Ben', username: 'ben', xp: 1, me: true, verifyRank: () async => 1),
        const LeaderRow(rank: 1, name: 'O', username: 'o', xp: 9),
      ])));
      expect(find.byIcon(Icons.ios_share_rounded), findsNothing);
    });

    testWidgets('haftalık + XP değişti: kendi GERÇEK haftalık XP\'si tek okumayla birleştirilir', (tester) async {
      LeaderboardCache.debugFetchOwn = (uid) async => {'weekKey': '2026-W48', 'weeklyXp': 600};
      await tester.pumpWidget(app(loader(xp: 100)));
      await tester.pumpAndSettle();
      await tester.pumpWidget(app(loader(xp: 130)));
      await tester.pumpAndSettle();
      expect(calls.length, 1, reason: 'liste yeniden okunmaz');
      expect(LeaderboardCache.ownFetchCount, 1);
      final first = tester.widgetList<LeaderRow>(find.byType(LeaderRow)).first;
      expect(first.me, isTrue);
      expect(first.xp, 600);
    });

    testWidgets('ilk yüklemede hata: hata görünümü', (tester) async {
      failWith = Exception('ağ yok');
      await tester.pumpWidget(app(loader(refreshable: false)));
      await tester.pumpAndSettle();
      expect(find.text('hata'), findsOneWidget);
    });
  });
}
