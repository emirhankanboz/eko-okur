// Duyarlı yönetici paneli (2026-12-05): 7 pencere genişliği (320/360/390/430/768/1024/1440), telefon yatay kullanımı,
// klavye açıkken davranış, pencere boyutu değişince durumun korunması ve kritik onay pencerelerinin değişmediği.
// Ölçümler panelin gömülü Roboto yazı tipiyle yapılır (support/responsive_harness.dart).
import 'package:eko_okur_admin/main.dart';
import 'package:eko_okur_admin/content_rules.dart';
import 'package:eko_okur_admin/pages/book_delete_dialog.dart';
import 'package:eko_okur_admin/pages/book_reviews_page.dart';
import 'package:eko_okur_admin/pages/claims_page.dart';
import 'package:eko_okur_admin/pages/dashboard_page.dart';
import 'package:eko_okur_admin/pages/question_form.dart';
import 'package:eko_okur_admin/pages/questions_page.dart';
import 'package:eko_okur_admin/pages/reports_page.dart';
import 'package:eko_okur_admin/pages/reward_form.dart';
import 'package:eko_okur_admin/pages/user_details.dart';
import 'package:eko_okur_admin/pages/users_page.dart';
import 'package:eko_okur_admin/pages/xp_breakdown.dart';
import 'package:eko_okur_admin/responsive.dart';
import 'package:eko_okur_admin/shell.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/responsive_harness.dart';

// ---------------------------------------------------------------- sahte veriler (uzun metinlerle zorlayıcı)

final _ts = DateTime(2026, 12, 5, 14, 30).millisecondsSinceEpoch;

Map<String, dynamic> _user(int i) => {
      'uid': 'u$i',
      'displayName': 'Çok Uzun Görünen Adlı Kullanıcı Örneği $i',
      'username': 'cok_uzun_kullanici_adi_$i',
      'totalXp': 1234567,
      'spendableXp': 98765,
      'counters': {'books': 120, 'ecoActivities': 45, 'correctAnswers': 310},
      'bookStats': {'active': 118},
      'badges': List.filled(12, 'x'),
      'createdAt': _ts,
    };

Map<String, dynamic> _book(String id) => {
      'uid': 'u1',
      'bookId': id,
      'username': 'cok_uzun_kullanici_adi_1',
      'title': 'Uzun Bir Kitap Adı: Sürdürülebilir Yaşam ve Doğa Üzerine Denemeler $id',
      'author': 'Uzun Adlı Bir Yazar',
      'pages': 520,
      'review': 'Değerlendirme metni ' * 8,
      'status': 'pending',
      'submittedAt': _ts,
      'baseXp': 60,
      'duplicate': id == 'b2',
      'possibleDuplicate': id == 'b3',
      'xpAwarded': 0,
    };

Map<String, dynamic> _report(int i) => {
      'id': 'r$i',
      'reason': 'inappropriateName',
      'createdAtMs': _ts,
      'targetDisplayName': 'Şikâyet Edilen Uzun Adlı Kullanıcı',
      'targetUsername': 'sikayet_edilen_kullanici',
      'targetExists': true,
      'targetUid': 't$i',
      'targetCurrentUsername': 'yeni_kullanici_adi_degisti',
      'targetCurrentDisplayName': 'Yeni Görünen Ad',
      'reporterUsername': 'sikayet_eden',
      'note': 'Açıklama metni ' * 6,
      'status': i == 2 ? 'resolved' : 'open',
      'resolution': 'actionTaken',
      'resolvedAtMs': _ts,
      'resolutionNote': 'Kullanıcı adı değiştirildi',
    };

Map<String, dynamic> _claim(int i) => {
      'rewardName': 'Eko Okur Bez Çanta (Sınırlı Üretim) $i',
      'priceXp': 15000,
      'username': 'cok_uzun_kullanici_adi_$i',
      'createdAt': _ts,
      'status': i == 2 ? 'completed' : 'pending',
      'adminNote': i == 2 ? 'Kargoya verildi, takip numarası e-postayla iletildi.' : null,
      'proofPath': i == 1 ? 'claimProofs/c1/proof.pdf' : null,
      'refunded': false,
      'uid': 'u$i',
    };

Map<String, dynamic> _question(int i) => {
      'text': 'Hangi atık türü geri dönüşüm kutusuna atılmamalıdır? Uzun bir soru metni örneği $i',
      'options': ['Cam şişe', 'Plastik', 'Pil', 'Kâğıt'],
      'correctIndex': 2,
      'published': i.isEven,
      'category': 'environment',
    };

const _xp = <String, dynamic>{
  'totalXp': 310,
  'spendableXp': 250,
  'accountAgeDays': 12,
  'claim': {'priceXp': 5000},
  'dailyCaps': {'book': 100, 'eco': 100, 'quiz': 100, 'game': 100},
  'coverage': {'ledgerCount': 5000, 'scanned': 1500, 'complete': false, 'oldestDayKey': '2026-09-01', 'newestDayKey': '2026-11-28'},
  'earned': {'book': 160, 'eco': 15, 'quiz': 100, 'game': 60, 'questDaily': 5, 'questWeekly': 30, 'other': 7},
  'earnedTotal': 377,
  'revoked': 60,
  'revokeUnrecovered': 20,
  'spent': 180,
  'refunded': 100,
  'windows': {
    'last7': {'earned': {'book': 0, 'eco': 10}, 'earnedTotal': 175, 'activeDays': 3, 'complete': false},
    'last30': {'earned': {'book': 160}, 'earnedTotal': 365, 'activeDays': 6, 'complete': true},
  },
  'capDaysLast30': {'book': 1, 'quiz': 1},
};

// ---------------------------------------------------------------- panel kabuğu + gerçek sayfa bileşenleri

const _labels = ['Özet', 'Kullanıcılar', 'Kitap Onayları', 'Şikâyetler', 'Sorular', 'Ödüller', 'Talepler', 'Ayarlar'];
const _icons = [
  Icons.dashboard_outlined,
  Icons.people_outline,
  Icons.fact_check_outlined,
  Icons.flag_outlined,
  Icons.quiz_outlined,
  Icons.storefront_outlined,
  Icons.receipt_long_outlined,
  Icons.settings_outlined,
];

/// Sayfa durum testi için: yazılan metin ve seçilen filtre ekranda kalmalı.
class _StatefulProbe extends StatefulWidget {
  const _StatefulProbe();
  @override
  State<_StatefulProbe> createState() => _StatefulProbeState();
}

class _StatefulProbeState extends State<_StatefulProbe> {
  String _filter = 'pending';
  final _c = TextEditingController();
  @override
  Widget build(BuildContext context) => AdminPage(
        title: 'Ayarlar',
        body: ListView(padding: const EdgeInsets.all(16), children: [
          AdaptiveChoiceBar<String>(
            keyPrefix: 'probe',
            segmentedMinWidth: 470,
            options: const [('pending', 'Beklemede'), ('completed', 'Tamamlandı'), ('rejected', 'Reddedildi')],
            selected: _filter,
            onSelected: (v) => setState(() => _filter = v),
          ),
          Text('seçili: $_filter', key: const Key('probe-filter')),
          TextField(key: const Key('probe-field'), controller: _c),
        ]),
      );
}

List<Widget> _pages() => [
      AdminPage(
        title: 'Özet',
        actions: [IconButton(tooltip: 'Yenile', onPressed: () {}, icon: const Icon(Icons.refresh))],
        body: DashboardGrid(tiles: [
          for (var i = 0; i < 8; i++) ('Tamamlanan talep $i', 12345678, Icons.check_circle),
        ]),
      ),
      UsersPage(list: (_) async => {'users': [for (var i = 0; i < 3; i++) _user(i)], 'nextCursor': 'next'}, setRole: (_, __) async {}),
      BookReviewsPage(list: (_) async => [_book('b1'), _book('b2'), _book('b3')], review: (_, __, ___, ____) async => {}),
      ReportsPage(list: (_) async => [_report(1), _report(2)]),
      AdminPage(
        title: 'Yarışma Soruları',
        floatingActionButton: FloatingActionButton.extended(onPressed: () {}, icon: const Icon(Icons.add), label: const Text('Yeni soru')),
        body: Builder(builder: (context) {
          final pad = pagePadding(context);
          return Column(children: [
            Padding(
              padding: EdgeInsets.all(pad),
              child: AdaptiveChoiceBar<String>(
                keyPrefix: 'q-cat',
                segmentedMinWidth: 600,
                options: [for (final e in quizCategories.entries) (e.key, e.value)],
                selected: 'environment',
                onSelected: (_) {},
              ),
            ),
            Expanded(
              child: ListView(padding: EdgeInsets.symmetric(horizontal: pad), children: [
                for (var i = 0; i < 3; i++)
                  QuestionTile(data: _question(i), onPublished: (_) {}, onEdit: () {}, onDelete: () {}),
              ]),
            ),
          ]);
        }),
      ),
      AdminPage(
        title: 'Market Ödülleri',
        body: ListView(padding: const EdgeInsets.all(16), children: const [
          Card(child: ListTile(leading: Icon(Icons.card_giftcard), title: Text('Bez Çanta'), subtitle: Text('5.000 XP · stok: 50 · aktif'))),
        ]),
      ),
      AdminPage(
        title: 'Ödül Talepleri',
        body: Builder(builder: (context) {
          final pad = pagePadding(context);
          return Column(children: [
            Padding(
              padding: EdgeInsets.fromLTRB(pad, 0, pad, 16),
              child: Align(
                alignment: Alignment.centerLeft,
                child: AdaptiveChoiceBar<String>(
                  keyPrefix: 'claim-filter',
                  segmentedMinWidth: 470,
                  options: [for (final e in claimStatusLabels.entries) (e.key, e.value)],
                  selected: 'pending',
                  onSelected: (_) {},
                ),
              ),
            ),
            Expanded(
              child: ListView(padding: EdgeInsets.symmetric(horizontal: pad), children: [
                for (var i = 0; i < 3; i++)
                  ClaimCard(
                    claimId: 'c$i',
                    data: _claim(i),
                    onOpen: () {},
                    onEmail: () {},
                    onProof: () {},
                    onReject: () {},
                    onComplete: () {},
                  ),
              ]),
            ),
          ]);
        }),
      ),
      const _StatefulProbe(),
    ];

class _ShellHost extends StatefulWidget {
  const _ShellHost();
  @override
  State<_ShellHost> createState() => _ShellHostState();
}

class _ShellHostState extends State<_ShellHost> {
  int _i = 0;
  late final _pageList = _pages();
  @override
  Widget build(BuildContext context) => AdminScaffold(
        items: [
          for (var i = 0; i < 8; i++)
            AdminNavItem(_icons[i], _labels[i],
                badge: i == 2 ? 12 : 0, badgeKey: i == 2 ? const Key('pending-books-badge') : null),
        ],
        pages: _pageList,
        index: _i,
        onSelect: (i) => setState(() => _i = i),
        email: 'cok.uzun.yonetici.eposta.adresi@ornek-alan-adi.com',
        emulator: true,
        onSignOut: () {},
        bellBuilder: (open) => IconButton(key: const Key('bell'), tooltip: 'Bildirimler', onPressed: open, icon: const Icon(Icons.notifications_outlined)),
        notificationPanel: const Drawer(child: Center(child: Text('bildirim paneli'))),
      );
}

Future<void> _goTo(WidgetTester t, int i) async {
  final menu = find.byKey(const Key('admin-menu-button'));
  if (menu.evaluate().isNotEmpty) {
    await t.tap(menu);
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(Key('drawer-item-$i')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(Key('drawer-item-$i')));
  } else {
    final dest = find.descendant(of: find.byKey(const Key('admin-rail')), matching: find.text(_labels[i]));
    await t.ensureVisible(dest);
    await t.tap(dest);
  }
  await t.pumpAndSettle();
}

// ---------------------------------------------------------------- testler

void main() {
  setUpAll(loadAdminFonts);

  test('ekran sınıfı pencere genişliğinden: <600 telefon, 600–1023 tablet, ≥1024 bilgisayar', () {
    expect(screenClassForWidth(320), ScreenClass.compact);
    expect(screenClassForWidth(599), ScreenClass.compact);
    expect(screenClassForWidth(600), ScreenClass.medium);
    expect(screenClassForWidth(768), ScreenClass.medium);
    expect(screenClassForWidth(1023), ScreenClass.medium);
    expect(screenClassForWidth(1024), ScreenClass.expanded);
    expect(screenClassForWidth(1440), ScreenClass.expanded);
  });

  group('kabuk + tüm sayfalar', () {
    for (final vp in kViewports) {
      testWidgets('${vpName(vp)}: gezinme biçimi doğru, 8 sayfada taşma yok, dokunma hedefleri yeterli', (t) async {
        setViewport(t, vp);
        addTearDown(() => resetViewport(t));
        await t.pumpWidget(adminTestApp(const _ShellHost()));
        await t.pumpAndSettle();
        final screen = screenClassForWidth(vp.width);
        expect(find.byKey(const Key('admin-rail')), screen.isCompact ? findsNothing : findsOneWidget);
        expect(find.byKey(const Key('admin-menu-button')), screen.isCompact ? findsOneWidget : findsNothing);
        expect(find.byKey(const Key('admin-top-bar')), screen.isExpanded ? findsOneWidget : findsNothing,
            reason: 'bilgisayarda önceki üst çubuk; telefon/tablette tek başlık çubuğu');
        expect(find.byKey(const Key('bell')), findsOneWidget);
        // Bekleyen sayısı: yan menüde rozet; telefonda menü düğmesinde (menü kapalıyken de görünür).
        expect(find.byKey(Key(screen.isCompact ? 'menu-badge' : 'pending-books-badge')), findsOneWidget);
        if (screen.isCompact) expect(find.descendant(of: find.byKey(const Key('menu-badge')), matching: find.text('12')), findsOneWidget);
        for (var i = 0; i < 8; i++) {
          if (i > 0) await _goTo(t, i);
          expectNoLayoutErrors(t, '${vpName(vp)} sayfa ${_labels[i]}');
          expect(find.byKey(const Key('bell')), findsOneWidget, reason: 'zil her sayfada erişilebilir');
          if (!screen.isExpanded) expectTouchTargets(t, '${vpName(vp)} ${_labels[i]}', min: 48);
          // Sayfa içeriği yatay olarak pencereden taşmaz (kartlar/tablolar).
          for (final e in find.byType(Card).evaluate()) {
            final box = e.renderObject as RenderBox;
            if (!box.attached || !box.hasSize) continue;
            final r = box.localToGlobal(Offset.zero) & box.size;
            if (i == 1 && vp.width >= 1440) continue; // geniş bilgisayarda kullanıcı tablosu önceki gibi yatay kaydırılır
            expect(r.right <= vp.width + 0.5, isTrue, reason: '${vpName(vp)} ${_labels[i]} kart taşıyor: $r');
          }
        }
        // Bildirim paneli her genişlikte açılır.
        await t.tap(find.byKey(const Key('bell')));
        await t.pumpAndSettle();
        expect(find.text('bildirim paneli'), findsOneWidget);
      });
    }

    testWidgets('telefon menüsü: e-posta, ortam işareti, rozet, çıkış; seçim menüyü kapatır', (t) async {
      setViewport(t, const Size(390, 844));
      addTearDown(() => resetViewport(t));
      await t.pumpWidget(adminTestApp(const _ShellHost()));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('admin-menu-button')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('admin-nav-drawer')), findsOneWidget);
      expect(find.text('cok.uzun.yonetici.eposta.adresi@ornek-alan-adi.com'), findsOneWidget);
      expect(find.text('EMULATOR'), findsOneWidget);
      expect(find.byKey(const Key('drawer-sign-out')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('admin-nav-drawer')), matching: find.text('12')), findsOneWidget);
      await t.tap(find.byKey(const Key('drawer-item-6')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('admin-nav-drawer')), findsNothing);
      expect(find.text('Ödül Talepleri'), findsOneWidget);
    });

    testWidgets('kullanıcılar: geniş bilgisayarda tablo; 1024, tablet ve telefonda kart (tablo sığmıyor)', (t) async {
      for (final vp in kViewports) {
        setViewport(t, vp);
        await t.pumpWidget(const SizedBox()); // her genişlikte sıfırdan
        await t.pumpWidget(adminTestApp(const _ShellHost()));
        await t.pumpAndSettle();
        await _goTo(t, 1);
        // Tablo yalnızca bilgisayarda ve tablo içerik genişliğine sığıyorsa (1440); 1024'te işlem sütunu görünmeyeceği için kart.
        final table = screenClassForWidth(vp.width).isExpanded && vp.width >= 1440;
        expect(find.byType(DataTable), table ? findsOneWidget : findsNothing, reason: vpName(vp));
        expect(find.byKey(const Key('user-card-u0')), table ? findsNothing : findsOneWidget, reason: vpName(vp));
        if (!table) {
          // Kartta tüm işlemler (ayrıntı, e-posta, yetki) pencere içinde.
          for (final k in ['user-details-u0', 'user-email-u0', 'user-role-u0']) {
            final r = t.getRect(find.byKey(Key(k)));
            expect(r.left >= 0 && r.right <= vp.width + 0.5, isTrue, reason: '${vpName(vp)} $k $r');
          }
        }
        await t.scrollUntilVisible(find.byKey(const Key('users-load-more')), 300,
            scrollable: find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first);
        expect(find.byKey(const Key('users-load-more')), findsOneWidget, reason: 'sayfalama her genişlikte erişilebilir');
      }
      resetViewport(t);
    });
  });

  group('yatay kullanım ve kısa ekranlar', () {
    for (final vp in kLandscape) {
      testWidgets('${vpName(vp)}: menü kaydırılabilir, çıkış erişilebilir, sayfalarda taşma yok', (t) async {
        setViewport(t, vp);
        addTearDown(() => resetViewport(t));
        await t.pumpWidget(adminTestApp(const _ShellHost()));
        await t.pumpAndSettle();
        for (var i = 0; i < 8; i++) {
          if (i > 0) await _goTo(t, i);
          expectNoLayoutErrors(t, '${vpName(vp)} ${_labels[i]}');
        }
        final logout = find.byWidgetPredicate((w) => w is IconButton && (w.tooltip ?? '').startsWith('Çıkış'));
        if (logout.evaluate().isNotEmpty) {
          await t.ensureVisible(logout);
          await t.pumpAndSettle();
          final r = t.getRect(logout);
          expect(r.bottom <= vp.height && r.top >= 0, isTrue, reason: 'çıkış düğmesi görünür alana kaydırılır: $r');
        }
      });
    }
  });

  group('pencere boyutu değişince durum korunur', () {
    testWidgets('açık sayfa, seçili filtre ve yazılan metin 1440 → 390 → 768 → 320 → 1440 boyunca kaybolmaz', (t) async {
      setViewport(t, const Size(1440, 900));
      addTearDown(() => resetViewport(t));
      await t.pumpWidget(adminTestApp(const _ShellHost()));
      await t.pumpAndSettle();
      await _goTo(t, 7);
      await t.tap(find.text('Reddedildi'));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('probe-field')), 'yarım kalan not');
      for (final vp in const [Size(390, 844), Size(768, 1024), Size(320, 640), Size(844, 390), Size(1440, 900)]) {
        setViewport(t, vp);
        await t.pumpAndSettle();
        expectNoLayoutErrors(t, vpName(vp));
        expect(find.text('seçili: rejected'), findsOneWidget, reason: '${vpName(vp)} filtre');
        expect(find.text('yarım kalan not'), findsOneWidget, reason: '${vpName(vp)} metin');
        expect(find.text('Ayarlar'), findsWidgets, reason: '${vpName(vp)} açık sayfa');
      }
    });

    testWidgets('açık form penceresindeki girilenler boyut değişiminde korunur', (t) async {
      setViewport(t, const Size(1440, 900));
      addTearDown(() => resetViewport(t));
      await t.pumpWidget(adminTestApp(dialogOpener((c) => showDialog<bool>(
            context: c,
            builder: (_) => QuestionFormDialog(onSubmit: (_) async {}),
          ))));
      await t.tap(find.text('aç'));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const ValueKey('q-text')), 'Taslak soru metni');
      await t.enterText(find.byKey(const ValueKey('q-option1')), 'B seçeneği');
      for (final vp in const [Size(390, 844), Size(768, 1024), Size(320, 640), Size(1440, 900)]) {
        setViewport(t, vp);
        await t.pumpAndSettle();
        expectNoLayoutErrors(t, vpName(vp));
        expect(find.text('Taslak soru metni'), findsOneWidget);
        expect(find.text('B seçeneği'), findsOneWidget);
      }
    });
  });

  group('giriş ekranı', () {
    for (final vp in [...kViewports, ...kLandscape]) {
      testWidgets('${vpName(vp)}: sığar; klavye açıkken Giriş düğmesi kaydırılarak erişilebilir', (t) async {
        final phone = vp.shortestSide < 600;
        final keyboard = phone ? (vp.width > vp.height ? vp.height * 0.5 : 300.0) : 0.0;
        setViewport(t, vp);
        addTearDown(() => resetViewport(t));
        await t.pumpWidget(adminTestApp(const LoginPage()));
        await t.pumpAndSettle();
        expectNoLayoutErrors(t, vpName(vp));
        final card = t.getRect(find.byType(Card));
        expect(card.left >= 0 && card.right <= vp.width, isTrue, reason: '$card');
        expect(card.width <= 380.5, isTrue, reason: 'bilgisayardaki 380 px kart korunur');
        if (keyboard > 0) {
          setViewport(t, vp, keyboard: keyboard);
          await t.pumpAndSettle();
          expectNoLayoutErrors(t, '${vpName(vp)} klavye');
          await t.ensureVisible(find.byKey(const Key('login-submit')));
          await t.pumpAndSettle();
          final b = t.getRect(find.byKey(const Key('login-submit')));
          expect(b.bottom <= vp.height - keyboard + 0.5, isTrue, reason: 'düğme klavyenin üstünde: $b');
          expect(b.height >= 48, isTrue);
        }
      });
    }
  });

  group('kritik pencereler: tüm genişliklerde sığar, zorunlu alanlar ve onay mekanizmaları aynen', () {
    for (final vp in kViewports) {
      testWidgets('${vpName(vp)}: kitap onay/ret pencereleri', (t) async {
        setViewport(t, vp);
        addTearDown(() => resetViewport(t));
        final decisions = <String>[];
        await t.pumpWidget(adminTestApp(BookReviewsPage(
          list: (_) async => [_book('b1')],
          review: (_, d, __, ___) async {
            decisions.add(d);
            return {};
          },
        )));
        await t.pumpAndSettle();
        expectNoLayoutErrors(t, vpName(vp));
        // Ret: gerekçe/kategori olmadan onaylanamaz (pencere açık kalır, hata gösterilir).
        await t.ensureVisible(find.byKey(const Key('reject-b1')));
        await t.tap(find.byKey(const Key('reject-b1')));
        await t.pumpAndSettle();
        expectNoLayoutErrors(t, '${vpName(vp)} ret');
        expect(find.byKey(const Key('reject-reason')), findsOneWidget);
        await t.tap(find.byKey(const Key('reject-confirm')));
        await t.pumpAndSettle();
        expect(find.byKey(const Key('reject-confirm')), findsOneWidget, reason: 'gerekçesiz ret kapanmaz');
        expectNoLayoutErrors(t, '${vpName(vp)} ret hata');
        await t.tap(find.text('Vazgeç'));
        await t.pumpAndSettle();
        // Onay: açıklama metni + ayrı onay düğmesi; Vazgeç → işlem yok.
        await t.ensureVisible(find.byKey(const Key('approve-b1')));
        await t.tap(find.byKey(const Key('approve-b1')));
        await t.pumpAndSettle();
        expect(find.byKey(const Key('approve-text')), findsOneWidget);
        expectNoLayoutErrors(t, '${vpName(vp)} onay');
        await t.tap(find.text('Vazgeç'));
        await t.pumpAndSettle();
        expect(decisions, isEmpty);
      });

      testWidgets('${vpName(vp)}: kitap silme penceresi (gerekçe + XP geri alma seçeneği + önizleme)', (t) async {
        setViewport(t, vp);
        addTearDown(() => resetViewport(t));
        await t.pumpWidget(adminTestApp(dialogOpener((c) => showBookDeleteDialog(c,
            title: 'Uzun Bir Kitap Adı: Sürdürülebilir Yaşam ve Doğa Üzerine Denemeler',
            loadPreview: () async => {'earned': 60, 'recoverable': 15, 'unrecoverable': 45, 'pendingClaims': 1}).then((_) {}))));
        await t.tap(find.text('aç'));
        await t.pumpAndSettle();
        expectNoLayoutErrors(t, vpName(vp));
        expect(find.byKey(const Key('book-delete-reason')), findsOneWidget);
        expect(find.byKey(const Key('revoke-xp')), findsOneWidget);
        await t.tap(find.byKey(const Key('revoke-xp')));
        await t.pumpAndSettle();
        expect(find.byKey(const Key('pending-claims-warning')), findsOneWidget);
        expectNoLayoutErrors(t, '${vpName(vp)} uyarı');
      });

      testWidgets('${vpName(vp)}: ödül talebi tamamla/reddet pencereleri (Vazgeç → işlem yok)', (t) async {
        setViewport(t, vp);
        addTearDown(() => resetViewport(t));
        for (final status in ['completed', 'rejected']) {
          await t.pumpWidget(adminTestApp(dialogOpener((c) => resolveClaim(c, 'c1', _claim(1), status))));
          await t.tap(find.text('aç'));
          await t.pumpAndSettle();
          expectNoLayoutErrors(t, '${vpName(vp)} $status');
          expect(find.text(status == 'completed' ? 'Tamamlandı olarak işaretle' : 'Reddet ve XP iade et'), findsOneWidget);
          await t.tap(find.text('Vazgeç'));
          await t.pumpAndSettle();
        }
      });

      testWidgets('${vpName(vp)}: soru ve ödül formları (klavye açıkken de)', (t) async {
        final phone = vp.width < 600;
        setViewport(t, vp);
        addTearDown(() => resetViewport(t));
        for (final dialog in [
          QuestionFormDialog(onSubmit: (_) async {}),
          RewardFormDialog(onSubmit: (_, __) async {}),
        ]) {
          await t.pumpWidget(const SizedBox());
          await t.pumpWidget(adminTestApp(dialogOpener((c) => showDialog<bool>(context: c, builder: (_) => dialog))));
          await t.tap(find.text('aç'));
          await t.pumpAndSettle();
          expectNoLayoutErrors(t, '${vpName(vp)} ${dialog.runtimeType}');
          final save = find.byWidgetPredicate((w) => w is FilledButton && w.onPressed != null);
          await t.tap(save.last); // boş form: doğrulama hataları gösterilir, kapanmaz
          await t.pumpAndSettle();
          expectNoLayoutErrors(t, '${vpName(vp)} ${dialog.runtimeType} hatalar');
          if (phone) {
            setViewport(t, vp, keyboard: 300);
            await t.pumpAndSettle();
            expectNoLayoutErrors(t, '${vpName(vp)} ${dialog.runtimeType} klavye');
            setViewport(t, vp);
            await t.pumpAndSettle();
          }
          final r = t.getRect(find.byType(AlertDialog));
          expect(r.left >= 0 && r.right <= vp.width, isTrue, reason: '$r');
        }
      });

      testWidgets('${vpName(vp)}: kullanıcının kitapları ve XP kaynak analizi', (t) async {
        setViewport(t, vp);
        addTearDown(() => resetViewport(t));
        final deleted = <String>[];
        await t.pumpWidget(adminTestApp(dialogOpener((c) => showDialog<void>(
              context: c,
              builder: (_) => Dialog(
                insetPadding: EdgeInsets.all(screenClassOf(c).isCompact ? 8 : 24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 960, maxHeight: 760),
                  child: UserBooksTable(
                    books: [
                      MapEntry('b1', {..._book('b1'), 'status': 'approved', 'deleted': false, 'createdAt': _ts}),
                      MapEntry('b2', {..._book('b2'), 'deleted': true}),
                    ],
                    busy: const {},
                    onDelete: (id, _) => deleted.add(id),
                  ),
                ),
              ),
            ))));
        await t.tap(find.text('aç'));
        await t.pumpAndSettle();
        expectNoLayoutErrors(t, '${vpName(vp)} kitaplar');
        final del = find.byKey(const Key('delete-book-b1'));
        expect(del, findsOneWidget);
        expect(find.byKey(const Key('delete-book-b2')), findsNothing, reason: 'silinmiş kitapta silme yok');
        await t.ensureVisible(del);
        final r = t.getRect(del);
        expect(r.left >= 0 && r.right <= vp.width, isTrue, reason: 'silme düğmesi kaydırmadan pencerede: $r');
        await t.tap(del);
        expect(deleted, ['b1']);
        await t.pumpWidget(const SizedBox());

        await t.pumpWidget(adminTestApp(dialogOpener((c) => showDialog<void>(
              context: c,
              builder: (_) => Dialog(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 820, maxHeight: 720),
                  child: SingleChildScrollView(child: XpBreakdownCard(uid: 'u1', loader: (_) async => _xp)),
                ),
              ),
            ))));
        await t.tap(find.text('aç'));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('xp-breakdown-load')));
        await t.pumpAndSettle();
        expectNoLayoutErrors(t, '${vpName(vp)} XP');
        expect(find.text('Diğer / tanımsız kayıt'), findsOneWidget);
        expect(find.textContaining('KISMİ'), findsOneWidget);
      });
    }
  });
}
