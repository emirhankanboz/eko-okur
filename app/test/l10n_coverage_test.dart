import 'dart:io';

import 'package:eko_okur/core/api.dart';
import 'package:eko_okur/core/constants.dart';
import 'package:eko_okur/core/l10n.dart';
import 'package:eko_okur/core/l10n_labels.dart';
import 'package:eko_okur/core/locale_controller.dart';
import 'package:eko_okur/core/theme.dart';
import 'package:eko_okur/core/widgets.dart';
import 'package:eko_okur/features/auth/forgot_password_screen.dart';
import 'package:eko_okur/features/auth/login_screen.dart';
import 'package:eko_okur/features/auth/register_screen.dart';
import 'package:eko_okur/features/books/add_book_screen.dart';
import 'package:eko_okur/features/books/books_screen.dart';
import 'package:eko_okur/features/eco/eco_screen.dart';
import 'package:eko_okur/features/game/waste_items.dart';
import 'package:eko_okur/features/home/home_screen.dart';
import 'package:eko_okur/features/market/market_screen.dart';
import 'package:eko_okur/features/profile/avatar_picker.dart';
import 'package:eko_okur/features/share/share_content.dart';
import 'package:eko_okur/features/social/duels_tab.dart';
import 'package:eko_okur/features/social/leaderboard_screen.dart';
import 'package:eko_okur/services/session.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/test_l10n.dart';

final tr = lookupAppLocalizations(const Locale('tr'));
final en = lookupAppLocalizations(const Locale('en'));

Widget _app(Widget home, {LocaleController? lc, ThemeMode mode = ThemeMode.light, double textScale = 1.0}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: ThemeController(mode)),
      ChangeNotifierProvider.value(value: lc ?? LocaleController()),
    ],
    child: Builder(
      builder: (context) => MaterialApp(
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: context.watch<ThemeController>().mode,
        locale: context.watch<LocaleController>().locale,
        supportedLocales: LocaleController.supportedLocales,
        localizationsDelegates: ekoTestLocalizationsDelegates,
        builder: (context, c) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
          child: EkoThemeScope(child: c!),
        ),
        home: home,
      ),
    ),
  );
}

LocaleController _lc(String code) => LocaleController(LocaleController.byCode(code));

void main() {
  setUpAll(() => AppTheme.useGoogleFonts = false);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('Kimlik tabanlı etiketler', () {
    test('Türkçe çıktılar eski sabit metinlerle BİREBİR aynı (Türkçe yazım korunur)', () {
      for (final q in dailyQuests) {
        expect(tr.questTitle('daily', q.id), q.title, reason: 'günlük görev ${q.id}');
      }
      for (final q in weeklyQuests) {
        expect(tr.questTitle('weekly', q.id), q.title, reason: 'haftalık görev ${q.id}');
      }
      for (final e in ecoActivities) {
        expect(tr.ecoActivityTitle(e.id), e.title, reason: 'faaliyet ${e.id}');
      }
      transitModes.forEach((id, label) => expect(tr.transitModeLabel(id), label));
      quizCategories.forEach((id, v) => expect(tr.quizCategoryLabel(id), v.$1));
      for (final b in badgeDefs) {
        expect(tr.badgeTitle(b.id), b.title);
        expect(tr.badgeDescription(b.id), b.description);
      }
      claimStatusLabels.forEach((id, label) => expect(tr.claimStatusLabel(id), label));
      for (final r in roleDefs) {
        expect(tr.roleLabel(r.id), r.label);
      }
      for (final w in wasteItems) {
        expect(tr.wasteItemName(w.id), w.name, reason: 'atık ${w.id}');
      }
      for (final b in bins) {
        expect(tr.binLabel(b.id), b.label);
      }
    });

    test('her kimliğin İngilizce karşılığı var (ham kimliğe düşmez); kimlikler değişmedi', () {
      final ids = <String, String>{
        for (final q in dailyQuests) 'daily:${q.id}': en.questTitle('daily', q.id),
        for (final q in weeklyQuests) 'weekly:${q.id}': en.questTitle('weekly', q.id),
        for (final e in ecoActivities) e.id: en.ecoActivityTitle(e.id),
        for (final id in transitModes.keys) id: en.transitModeLabel(id),
        for (final id in quizCategories.keys) id: en.quizCategoryLabel(id),
        for (final b in badgeDefs) 'badge:${b.id}': en.badgeTitle(b.id),
        for (final b in badgeDefs) 'badgeDesc:${b.id}': en.badgeDescription(b.id),
        for (final id in claimStatusLabels.keys) 'claim:$id': en.claimStatusLabel(id),
        for (final r in roleDefs) 'role:${r.id}': en.roleLabel(r.id),
        for (final w in wasteItems) 'waste:${w.id}': en.wasteItemName(w.id),
        for (final b in bins) 'bin:${b.id}': en.binLabel(b.id),
      };
      ids.forEach((k, v) {
        expect(v.trim(), isNotEmpty, reason: k);
        expect(v, isNot(k.split(':').last), reason: '$k ham kimliğe düştü');
      });
      // Kimlikler ve sıralar aynen korunur (sunucu ile sözleşme)
      expect([for (final q in dailyQuests) q.id], ['open', 'quiz', 'eco']);
      expect([for (final q in weeklyQuests) q.id], ['books', 'activeDays', 'eco']);
      expect(wasteItems.first.id, 'pet_bottle');
      expect(en.questTitle('daily', 'eco'), isNot(en.questTitle('weekly', 'eco')));
    });

    test('bilinmeyen kimlik çökmeden kimliğin kendisini gösterir', () {
      expect(en.badgeTitle('futureBadge'), 'futureBadge');
      expect(en.ecoActivityTitle('x'), 'x');
    });
  });

  group('Kaynak kod taraması', () {
    test('kullanıcıya görünen sabit Türkçe metin kalmadı (izinli istisnalar dışında)', () {
      // İzinli: ARB/üretilen dosyalar; KVKK metinleri (L-Aşama 5); kimlik tanımlarının Türkçe
      // yedek adları (yukarıdaki testle ARB ile birebir eşit tutulur); geliştiriciye yönelik
      // yapılandırma hataları ve debug logları; dil seçicideki "Türkçe" özadı.
      const allowed = {
        'lib/features/auth/legal_texts.dart',
        // 2026-11-27: v2 KVKK metin TASLAKLARI (etkin değil; TR+EN yapı testi consent_language_deleted_user_test.dart)
        'lib/features/auth/legal_texts_draft.dart',
        // 2026-11-30 T-1: kullanım koşulları TASLAĞI (üretilmiş; TR+EN kaynağa birebirlik: terms_acceptance_test.dart)
        'lib/features/auth/terms_texts_draft.dart',
        // 2026-12-03: U1–U7 uygulama metni revizyonları TASLAĞI (etkin değil; hiçbir ekran kullanmaz — next_texts_reject_test.dart)
        'lib/features/auth/app_texts_next_draft.dart',
        'lib/core/name_filter.dart', // ad filtresi: Türkçe harf normalleştirme tablosu (arayüz metni değil)
        'lib/core/constants.dart',
        'lib/features/game/waste_items.dart',
        'lib/core/env.dart',
        'lib/firebase_options.dart',
      };
      final turkish = RegExp(r'[çğıöşüÇĞİÖŞÜ]');
      final singleQuoted = RegExp(r"'(?:[^'\\\n]|\\.)*'");
      final doubleQuoted = RegExp(r'"(?:[^"\\\n]|\\.)*"');
      final offenders = <String>[];
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
        final path = f.path.replaceAll('\\', '/');
        if (!path.endsWith('.dart') || path.startsWith('lib/l10n/') || allowed.contains(path)) continue;
        final lines = f.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          final s = lines[i].trim();
          if (s.startsWith('//') || s.contains('debugPrint(')) continue;
          for (final m in [...singleQuoted.allMatches(lines[i]), ...doubleQuoted.allMatches(lines[i])]) {
            final text = m.group(0)!;
            if (!turkish.hasMatch(text)) continue;
            if (text.contains("'Türkçe'")) continue; // dilin özadı
            offenders.add('$path:${i + 1}: $text');
          }
        }
      }
      expect(offenders, isEmpty, reason: offenders.join('\n'));
    });
  });

  group('Biçimlendirme, çoğul ve placeholder', () {
    test('çoğul ifadeler: İngilizce tekil/çoğul, Türkçe değişmez', () {
      expect(en.booksCount(1), '1 book');
      expect(en.booksCount(3), '3 books');
      expect(tr.booksCount(3), '3 kitap');
      expect(en.commonDaysCount(1), '1 day');
      expect(en.commonDaysCount(7), '7 days');
      expect(tr.commonDaysCount(7), '7 gün');
      expect(en.homeStreakDays(1), '1-day streak');
      expect(en.homeStreakDays(5), '5-day streak');
      expect(en.booksAuthorPages('Orwell', 1), 'Orwell · 1 page');
      expect(en.booksAuthorPages('Orwell', 328), 'Orwell · 328 pages');
      expect(tr.booksAuthorPages('Orwell', 328), 'Orwell · 328 sayfa');
    });

    test('kullanıcı içeriği (ad, kitap adı) olduğu gibi aktarılır', () {
      expect(en.homeGreeting('Elifnur'), 'Welcome, Elifnur');
      // 2026-11-28: silme onay metni XP geri almayı da anlatır (booksDeleteBody → booksDeleteBodyXp/NoXp).
      expect(en.booksDeleteBodyXp('Kürk Mantolu Madonna', 40, 120), contains('"Kürk Mantolu Madonna"'));
      expect(en.booksDeleteBodyNoXp('Kürk Mantolu Madonna'), contains('"Kürk Mantolu Madonna"'));
      expect(en.claimAdminNote('Kargoya verildi'), "Administrator's note: Kargoya verildi");
    });

    testWidgets('sayı ve tarih seçili dile göre (15.000 / 15,000; ay adları)', (tester) async {
      String? num, date;
      Widget probe() => Builder(builder: (c) {
            num = fmtNum(c, 15000);
            date = fmtDay(c, DateTime(2026, 11, 26));
            return const SizedBox();
          });
      await tester.pumpWidget(_app(probe()));
      expect(num, '15.000');
      expect(date, '26 Kasım 2026');
      await tester.pumpWidget(_app(probe(), lc: _lc('en')));
      expect(num, '15,000');
      expect(date, '26 November 2026');
    });

    testWidgets('XpChip dil değişince yeniden biçimlenir (const widget olsa da)', (tester) async {
      final lc = LocaleController();
      await tester.pumpWidget(_app(const Scaffold(body: XpChip(xp: 15000)), lc: lc));
      expect(find.text('15.000 XP'), findsOneWidget);
      await lc.setLanguage(LocaleController.english);
      await tester.pump();
      expect(find.text('15,000 XP'), findsOneWidget);
    });
  });

  group('Hata ve doğrulama mesajları', () {
    test('form doğrulayıcıları seçili dilde; kurallar aynı', () {
      expect(Validators.email('', l10n: en), 'Email is required');
      expect(Validators.email('x', l10n: en), 'Enter a valid email address');
      expect(Validators.email('a@b.co', l10n: en), isNull);
      expect(Validators.password('abc', l10n: en), 'Password must be at least 8 characters');
      expect(Validators.required('', 'Display name', l10n: en), 'Display name is required');
      expect(Validators.required('a', 'Review', min: 50, l10n: en), 'Review must be at least 50 characters');
      expect(Validators.intRange('x', 'Page count', 1, 5000, l10n: en), 'Page count must be a number');
      expect(Validators.intRange('0', 'Page count', 1, 5000, l10n: en), 'Page count must be between 1 and 5000');
      // l10n verilmezse geriye uyumlu Türkçe
      expect(Validators.email(''), 'E-posta gerekli');
    });

    test('Firebase Auth ve istemci hataları çevrilir; sebepsiz sunucu mesajı hiçbir dilde ham gösterilmez', () {
      expect(authErrorMessage(FirebaseAuthException(code: 'wrong-password'), en), 'Incorrect email or password.');
      expect(authErrorMessage(FirebaseAuthException(code: 'wrong-password')), 'E-posta veya şifre hatalı.');
      expect(authErrorMessage(AppException('TR mesaj', code: 'network', localKey: 'network'), en),
          'Connection error. Please check your internet connection and try again.');
      // L-Aşama 4: sebep kodu olmayan (eski sunucu) mesaj Türkçe arayüzde aynen, İngilizcede genel metin
      expect(authErrorMessage(AppException('Sunucu mesajı', code: 'failed-precondition'), en), en.errorUnexpected);
      // 2026-11-27 (kullanıcı onaylı): Türkçede de ham mesaj yerine güvenli genel metin
      expect(authErrorMessage(AppException('Sunucu mesajı', code: 'failed-precondition')), 'Beklenmeyen bir hata oluştu.');
      expect(authErrorMessage(StateError('x'), en), 'An unexpected error occurred.');
    });
  });

  group('Paylaşım kartları ve diğer saf içerik', () {
    test('kartlar seçili dilde; kullanıcı adı, puan ve sıra değişmez', () {
      final def = badgeDefs.firstWhere((b) => b.id == 'bookworm');
      final c = ShareContent.badge(def: def, earned: true, displayName: 'Elifnur', username: 'elif', l10n: en)!;
      expect(c.headline, 'I earned the Bookworm badge!');
      expect(c.eyebrow, 'NEW BADGE');
      expect(c.displayName, 'Elifnur');
      expect(c.fileName, 'eko-okur-rozet-bookworm.png'); // dosya adı sistem tanımlayıcısı
      final r = ShareContent.leaderboardRank(
          rank: 1, displayName: 'E', weekly: true, friendsOnly: false, xp: 12345, l10n: en)!;
      expect(r.message, contains('12,345'));
      expect(r.statusText, 'RANK 1');
      final p = ShareContent.reward(status: 'pending', rewardName: 'Fidan Dikme', icon: 'tree', displayName: 'E', l10n: en)!;
      expect(p.message, contains('"Fidan Dikme"')); // ödül adı (veritabanı içeriği) çevrilmez
      expect(p.statusText, "I've made my reward claim");
    });

    test('diğer saf yardımcılar dil parametresini destekler (varsayılan Türkçe)', () {
      expect(duelFilterLabel(DuelFilter.expired, en), 'Expired');
      expect(duelFilterLabel(DuelFilter.expired), 'Süresi Dolan');
      expect(ClaimStatusStyle.of('pending', en).label, 'Pending');
      expect(ClaimStatusStyle.of('pending').label, 'Beklemede');
    });
  });

  group('Ekranlar: taşma ve büyük yazı boyutu', () {
    final screens = <String, Widget Function()>{
      'giriş': () => const LoginScreen(),
      'kayıt': () => const RegisterScreen(),
      'şifre sıfırlama': () => const ForgotPasswordScreen(),
      'kitap ekleme': () => const AddBookScreen(),
      'kitap düzenleme': () => const AddBookScreen(
          bookId: 'b1', initial: {'title': 'Kürk Mantolu Madonna', 'author': 'Sabahattin Ali', 'pages': 160, 'review': 'x'}),
      // Uygulamada bottom sheet içinde (Material ataları olan) açılır.
      'avatar seçimi': () => const Scaffold(body: AvatarPickerSheet(initialAvatarId: null, name: 'Elifnur')),
      'ana sayfa başlığı': () => Scaffold(body: HomeHeader(displayName: 'Elifnur Kaya', role: roleById('student'))),
      'bileşenler': () => Scaffold(
            body: ListView(children: [
              const BookStatsRow(stats: BookStatsView(active: 12, activeEligible: 9), badgeProgress: 9),
              const EcoImpactCard(co2Kg: 12.5, activities: 7),
              RedeemableRewardCard(
                  id: 'cloth_bag', data: const {'name': 'Bez Çanta', 'priceXp': 1500, 'stock': 3}, balance: 900),
              const LeaderRow(rank: 1, name: 'Elifnur Kaya', username: 'elif', xp: 12345, me: true),
            ]),
          ),
    };
    for (final lang in ['tr', 'en']) {
      for (final width in [320.0, 360.0, 390.0]) {
        for (final scale in [1.0, 1.3]) {
          testWidgets('$lang ${width.toInt()}px ×$scale', (tester) async {
            tester.view.physicalSize = Size(width, 740);
            tester.view.devicePixelRatio = 1.0;
            addTearDown(tester.view.reset);
            for (final e in screens.entries) {
              await tester.pumpWidget(_app(e.value(), lc: _lc(lang), textScale: scale));
              await tester.pumpAndSettle();
              expect(tester.takeException(), isNull, reason: '${e.key} taşma/hata ($lang, $width, ×$scale)');
            }
          });
        }
      }
    }

    testWidgets('İngilizce ekranlar gerçekten İngilizce (örnekler, koyu tema)', (tester) async {
      await tester.pumpWidget(_app(const AddBookScreen(), lc: _lc('en'), mode: ThemeMode.dark));
      await tester.pumpAndSettle();
      expect(find.text("Book I've finished"), findsOneWidget);
      expect(find.text('Book title'), findsOneWidget);
      expect(find.text('Add book'), findsOneWidget);
      await tester.tap(find.text('Add book'));
      await tester.pumpAndSettle();
      expect(find.text('Book title is required'), findsOneWidget); // doğrulama mesajı İngilizce
      await tester.pumpWidget(_app(const RegisterScreen(), lc: _lc('en'), mode: ThemeMode.dark));
      await tester.pumpAndSettle();
      expect(find.text('Sign up'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Create account'), 300, scrollable: find.byType(Scrollable).first);
      expect(find.text('Create account'), findsOneWidget);
      expect(find.text('Username'), findsOneWidget);
    });
  });

  group('Dil değişiminde form korunur', () {
    testWidgets('kitap formuna yazılanlar silinmez, etiketler anında değişir', (tester) async {
      final lc = LocaleController();
      await tester.pumpWidget(_app(const AddBookScreen(), lc: lc));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).at(0), 'Kürk Mantolu Madonna');
      await tester.enterText(find.byType(TextFormField).at(2), '160');
      expect(find.text('Kitap adı'), findsOneWidget);
      await lc.setLanguage(LocaleController.english);
      await tester.pumpAndSettle();
      expect(find.text('Book title'), findsOneWidget);
      expect(find.text('Kürk Mantolu Madonna'), findsOneWidget);
      expect(find.text('160'), findsOneWidget);
      // 2026-11-28: metin onay sistemini anlatır (XP onaydan sonra); XP kuralı aynı (100–199 sayfa = 40 XP).
      expect(find.text('Earns up to 40 XP once approved'), findsOneWidget);
    });
  });
}
