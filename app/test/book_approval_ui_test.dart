// Kitap onay sistemi + kullanıcı silmesinde XP geri alma — arayüz (2026-11-28). Firebase yok: Api.debugCallOverride.
import 'package:eko_okur/core/api.dart';
import 'package:eko_okur/core/locale_controller.dart';
import 'package:eko_okur/core/theme.dart';
import 'package:eko_okur/features/books/add_book_screen.dart';
import 'package:eko_okur/features/books/books_screen.dart';
import 'package:eko_okur/l10n/app_localizations.dart';
import 'package:eko_okur/l10n/app_localizations_en.dart';
import 'package:eko_okur/l10n/app_localizations_tr.dart';
import 'package:eko_okur/services/session.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/test_l10n.dart';

final AppLocalizations _tr = AppLocalizationsTr();
final AppLocalizations _en = AppLocalizationsEn();

Widget _app(Widget home, {String lang = 'tr', ThemeMode mode = ThemeMode.light}) => MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: ThemeController(mode)),
        ChangeNotifierProvider.value(value: LocaleController(LocaleController.byCode(lang))),
      ],
      child: Builder(
        builder: (context) => MaterialApp(
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: mode,
          locale: context.watch<LocaleController>().locale,
          supportedLocales: LocaleController.supportedLocales,
          localizationsDelegates: ekoTestLocalizationsDelegates,
          builder: (context, c) => EkoThemeScope(child: c!),
          home: home,
        ),
      ),
    );

Widget _tile(Map<String, dynamic> data, {String lang = 'tr', ThemeMode mode = ThemeMode.light}) =>
    _app(Scaffold(body: ListView(children: [BookTile(id: 'b1', data: data)])), lang: lang, mode: mode);

const _review = 'Raif Efendi ile Maria Puder arasındaki hikâye çok etkileyiciydi, herkese öneririm.';
Map<String, dynamic> _book(String? status, {int xp = 0, String? reason}) => {
      'title': 'Kürk Mantolu Madonna',
      'author': 'Sabahattin Ali',
      'pages': 160,
      'review': _review,
      'xpAwarded': xp,
      'deleted': false,
      if (status != null) 'status': status,
      if (reason != null) 'rejectReason': reason,
    };

Future<void> _openMenu(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('book-menu-b1')));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => AppTheme.useGoogleFonts = false);
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => Api.debugCallOverride = null);

  group('Kitap ekleme formu', () {
    test('ad ve yazar yalnızca boşluk/noktalama olamaz (sunucuyla aynı amaç)', () {
      expect(bookTextError('...', 'Kitap adı', _tr), _tr.bookTextInvalid('Kitap adı'));
      expect(bookTextError(' — ! ', 'Author', _en), 'Author must contain letters or numbers.');
      expect(bookTextError('1984', 'Kitap adı', _tr), isNull);
      expect(bookTextError('Çalıkuşu', 'Kitap adı', _tr), isNull);
    });

    for (final lang in ['tr', 'en']) {
      testWidgets('gönderim yönetici onayına gider; XP\'nin onaydan sonra kazanılacağı bildirilir ($lang)', (tester) async {
        final l = lang == 'tr' ? _tr : _en;
        final calls = <String, Map<String, dynamic>>{};
        Api.debugCallOverride = (name, data) async {
          calls[name] = data;
          return {'bookId': 'n1', 'status': 'pending', 'xpAwarded': 0, 'baseXp': 40, 'duplicate': false};
        };
        await tester.pumpWidget(_app(
          Scaffold(
            body: Builder(
              builder: (c) => TextButton(
                onPressed: () => Navigator.push(c, MaterialPageRoute(builder: (_) => const AddBookScreen())),
                child: const Text('aç'),
              ),
            ),
          ),
          lang: lang,
        ));
        await tester.tap(find.text('aç'));
        await tester.pumpAndSettle();
        expect(find.text(l.bookAddNote), findsOneWidget);
        final fields = find.byType(TextFormField);
        await tester.enterText(fields.at(0), '   ');
        await tester.enterText(fields.at(1), '...');
        await tester.enterText(fields.at(2), '160');
        await tester.enterText(fields.at(3), _review);
        await tester.ensureVisible(find.byType(FilledButton));
        await tester.tap(find.byType(FilledButton));
        await tester.pump();
        expect(calls, isEmpty, reason: 'geçersiz form sunucuya gitmez');
        expect(find.text(l.bookTextInvalid(l.bookAuthorLabel)), findsOneWidget);
        await tester.enterText(fields.at(0), ' Kürk Mantolu Madonna ');
        await tester.enterText(fields.at(1), 'Sabahattin Ali');
        await tester.tap(find.byType(FilledButton));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(calls['addBook']!['title'], 'Kürk Mantolu Madonna');
        expect(calls['addBook']!['author'], 'Sabahattin Ali');
        expect(calls['addBook']!['pages'], 160);
        expect(calls['addBook']!.containsKey('dayKey'), isFalse);
        expect(find.text(l.bookSubmitted), findsOneWidget);
      });
    }

    testWidgets('reddedilen talebi düzeltip yeniden gönderme: form dolu, YENİ talep (düzenleme değil)', (tester) async {
      await tester.pumpWidget(_app(AddBookScreen(initial: _book('rejected', reason: 'Yanlış yazar'))));
      expect(find.text(_tr.booksFinishedBook), findsOneWidget);
      expect(find.text(_tr.bookAddButton), findsOneWidget);
      expect(find.text('Kürk Mantolu Madonna'), findsOneWidget);
    });
  });

  test('istatistik yalnızca onaylı kitapları sayar (bekleyen/reddedilen/iptal sayılmaz; eski kitap onaylı)', () {
    final s = BookStatsView.fromBooks([
      {'pages': 120},
      {'pages': 20, 'status': 'approved'},
      {'pages': 200, 'status': 'pending'},
      {'pages': 200, 'status': 'rejected'},
      {'pages': 200, 'status': 'cancelled'},
      {'pages': 200, 'deleted': true},
    ]);
    expect(s, const BookStatsView(active: 2, activeEligible: 1));
  });

  group('Kitap kartı durumları', () {
    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      testWidgets('onay bekliyor: rozet + iptal (${mode.name})', (tester) async {
        await tester.pumpWidget(_tile(_book('pending'), mode: mode));
        expect(find.text(_tr.booksStatusPending), findsOneWidget);
        expect(find.text(_tr.booksPendingXp), findsOneWidget);
        await _openMenu(tester);
        expect(find.text(_tr.booksCancelAction), findsOneWidget);
        expect(find.text(_tr.commonDelete), findsNothing);
        expect(find.text(_tr.commonEdit), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('iptal: onay sorulur, sunucu çağrılır', (tester) async {
      final calls = <String>[];
      Api.debugCallOverride = (name, data) async {
        calls.add('$name:${data['bookId']}');
        return {'status': 'cancelled'};
      };
      await tester.pumpWidget(_tile(_book('pending'), lang: 'en'));
      await _openMenu(tester);
      await tester.tap(find.text(_en.booksCancelAction));
      await tester.pumpAndSettle();
      expect(find.textContaining('"Kürk Mantolu Madonna"'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, _en.booksCancelAction));
      await tester.pumpAndSettle();
      expect(calls, ['cancelBookSubmission:b1']);
      expect(find.text(_en.booksCancelled), findsOneWidget);
    });

    testWidgets('reddedildi: gerekçe ayrıntıda; yeniden gönder ve listeden kaldır', (tester) async {
      await tester.pumpWidget(_tile(_book('rejected', reason: 'Sayfa sayısı hatalı')));
      expect(find.text(_tr.booksStatusRejected), findsOneWidget);
      await _openMenu(tester);
      expect(find.text(_tr.booksResubmitAction), findsOneWidget);
      expect(find.text(_tr.booksRemoveAction), findsOneWidget);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kürk Mantolu Madonna'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('book-reject-reason')), findsOneWidget);
      expect(find.text(_tr.booksRejectReason('Sayfa sayısı hatalı')), findsOneWidget);
    });

    testWidgets('onaylı (eski kitap dahil): XP görünür; düzenle ve sil', (tester) async {
      await tester.pumpWidget(_tile(_book(null, xp: 40)));
      expect(find.text('+40 XP'), findsOneWidget);
      expect(find.text(_tr.booksStatusPending), findsNothing);
      await _openMenu(tester);
      expect(find.text(_tr.commonEdit), findsOneWidget);
      expect(find.text(_tr.commonDelete), findsOneWidget);
    });
  });

  group('Onaylı kitabı silme (XP geri alınır)', () {
    Future<void> openDelete(WidgetTester tester, Map<String, dynamic> preview, {String lang = 'tr', Object? deleteError}) async {
      Api.debugCallOverride = (name, data) async {
        if (name == 'previewDeleteBook') return preview;
        if (name == 'deleteBook') {
          if (deleteError != null) throw deleteError;
          return {'deleted': true, 'xpRevoke': {'revokedTotal': preview['earned']}};
        }
        throw StateError(name);
      };
      await tester.pumpWidget(_tile(_book(null, xp: 40), lang: lang));
      await _openMenu(tester);
      await tester.tap(find.text(lang == 'tr' ? _tr.commonDelete : _en.commonDelete));
      await tester.pumpAndSettle();
    }

    testWidgets('yetersiz bakiye: silinmez; bakiye, gerekli ve eksik XP gösterilir', (tester) async {
      await openDelete(tester, {'earned': 40, 'spendableXp': 15, 'missing': 25, 'canDelete': false});
      expect(find.text(_tr.booksDeleteBlockedTitle), findsOneWidget);
      expect(find.text(_tr.booksDeleteBlockedBody(15, 40, 25)), findsOneWidget);
      expect(find.text(_tr.commonDelete), findsNothing, reason: 'silme düğmesi yok');
    });

    testWidgets('yeterli bakiye: onayda geri alınacak XP gösterilir; silinince bildirilir (EN)', (tester) async {
      await openDelete(tester, {'earned': 40, 'spendableXp': 120, 'missing': 0, 'canDelete': true}, lang: 'en');
      expect(find.text(_en.booksDeleteBodyXp('Kürk Mantolu Madonna', 40, 120)), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, _en.commonDelete));
      await tester.pumpAndSettle();
      expect(find.text(_en.booksDeletedXp(40)), findsOneWidget);
    });

    testWidgets('XP kazandırmamış kitap doğrudan silinebilir (bakiye değişmez metni)', (tester) async {
      await openDelete(tester, {'earned': 0, 'spendableXp': 0, 'missing': 0, 'canDelete': true});
      expect(find.text(_tr.booksDeleteBodyNoXp('Kürk Mantolu Madonna')), findsOneWidget);
    });

    testWidgets('önizlemeden sonra bakiye düştüyse sunucunun ret ayrıntısı aynı pencerede gösterilir', (tester) async {
      await openDelete(
        tester,
        {'earned': 40, 'spendableXp': 50, 'missing': 0, 'canDelete': true},
        deleteError: AppException('Bu kitabı silmek için yeterli XP bakiyen yok.', code: 'failed-precondition', details: {
          'reason': 'bookDeleteInsufficientXp',
          'balance': 10,
          'required': 40,
          'missing': 30,
        }),
      );
      await tester.tap(find.widgetWithText(FilledButton, _tr.commonDelete));
      await tester.pumpAndSettle();
      expect(find.text(_tr.booksDeleteBlockedBody(10, 40, 30)), findsOneWidget);
    });
  });

  group('Onay/ret bildirimi', () {
    testWidgets('sonuç kartı onay ve ret gerekçesini gösterir; "Anladım" görüldü olarak işaretler', (tester) async {
      final calls = <String, Map<String, dynamic>>{};
      Api.debugCallOverride = (name, data) async {
        calls[name] = data;
        return {'updated': 2};
      };
      await tester.pumpWidget(_app(Scaffold(
        body: BookDecisionsCard(decisions: [
          MapEntry('a', {..._book('approved', xp: 40), 'decisionSeen': false}),
          MapEntry('r', {..._book('rejected', reason: 'Yanlış yazar'), 'title': 'Sefiller', 'decisionSeen': false}),
        ]),
      )));
      expect(find.text(_tr.booksDecisionApproved('Kürk Mantolu Madonna', 40)), findsOneWidget);
      expect(find.text(_tr.booksDecisionRejected('Sefiller', 'Yanlış yazar')), findsOneWidget);
      await tester.tap(find.text(_tr.booksDecisionsDismiss));
      await tester.pumpAndSettle();
      expect(calls['markBookDecisionsSeen']!['bookIds'], ['a', 'r']);
    });

    testWidgets('görülmemiş sonuç yoksa kart görünmez', (tester) async {
      await tester.pumpWidget(_app(const Scaffold(body: BookDecisionsCard(decisions: []))));
      expect(find.byKey(const Key('book-decisions')), findsNothing);
    });
  });

  test('sunucu hata sebepleri TR/EN metinli (yeni kitap sebepleri)', () {
    for (final r in ['bookAlreadyPending', 'bookPendingReview', 'bookSubmissionClosed', 'bookDeleteInsufficientXp']) {
      expect(authErrorMessage(AppException('x', details: {'reason': r}), _en), isNot('x'), reason: r);
    }
    expect(authErrorMessage(AppException('x', details: {'reason': 'bookAlreadyPending'}), _tr),
        'Bu kitap için zaten onay bekleyen bir talebin var.');
  });
}
