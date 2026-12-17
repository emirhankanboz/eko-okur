// T-4 (2026-11-30): yönetici kitap silme bildirimi — mevcut "Kitap talebi sonuçları" kartı ve "Anladım" altyapısı.
import 'dart:io';

import 'package:eko_okur/core/locale_controller.dart';
import 'package:eko_okur/core/theme.dart';
import 'package:eko_okur/features/books/books_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'support/test_l10n.dart';

Widget _app(Widget child, {String lang = 'tr', ThemeMode mode = ThemeMode.light}) => MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: ThemeController(mode)),
        ChangeNotifierProvider.value(value: LocaleController(LocaleController.byCode(lang))),
      ],
      child: Builder(
        builder: (context) => MaterialApp(
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: context.watch<ThemeController>().mode,
          locale: context.watch<LocaleController>().locale,
          supportedLocales: LocaleController.supportedLocales,
          localizationsDelegates: ekoTestLocalizationsDelegates,
          builder: (context, c) => EkoThemeScope(child: c!),
          home: Scaffold(body: ListView(padding: const EdgeInsets.all(16), children: [child])),
        ),
      ),
    );

Map<String, dynamic> _book(String title, Map<String, dynamic> notice) =>
    {'title': title, 'status': 'approved', 'deleted': true, 'decisionSeen': false, 'adminDeletion': notice};

void main() {
  final at = DateTime(2026, 11, 30, 12);
  final withXp = _book('Uzun Başlıklı Bir Çevre Kitabı ve Doğa Üzerine Notlar', {
    'reason': 'Kitap bilgileri gerçek değil',
    'at': at,
    'xpRevoked': true,
    'revokedTotal': 60,
    'recovered': 45,
  });
  final noXp = _book('Kısa Kitap', {'reason': 'Aynı kitap iki kez eklenmiş', 'at': at, 'xpRevoked': false, 'revokedTotal': 0, 'recovered': 0});

  for (final lang in ['tr', 'en']) {
    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      testWidgets('ad, gerekçe, tarih, gerçek XP düşüşü, itiraz bilgisi; XP yoksa "değişmedi" — $lang/${mode.name}', (tester) async {
        tester.view.physicalSize = const Size(320, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(_app(
          BookDecisionsCard(decisions: [MapEntry('b1', withXp), MapEntry('b2', noXp)]),
          lang: lang,
          mode: mode,
        ));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'dar ekranda taşma yok');
        final texts = tester.widgetList<Text>(find.byType(Text)).map((t) => t.data ?? '').join('\n');
        final tr = lang == 'tr';
        expect(texts, contains('Uzun Başlıklı Bir Çevre Kitabı'));
        expect(texts, contains(tr ? 'Gerekçe: Kitap bilgileri gerçek değil' : 'Reason: Kitap bilgileri gerçek değil'));
        expect(texts, contains('2026'));
        expect(texts, contains(tr
            ? "Toplam XP'nden 60 XP, harcanabilir XP'nden 45 XP düşüldü."
            : '60 XP was deducted from your total XP and 45 XP from your spendable XP.'));
        expect(texts, contains(tr ? "XP'n değişmedi." : 'Your XP did not change.'));
        expect(RegExp(tr ? 'itiraz' : 'appeal').allMatches(texts).length, 2);
        expect(find.byKey(const Key('book-decisions')), findsOneWidget);
        expect(find.text(tr ? 'Anladım' : 'Got it'), findsOneWidget);
      });
    }
  }

  test('liste: silinen kitabın bildirimi yalnızca yönetici silmesinde gösterilir; kırmızı nokta sorgusu aynı alan', () {
    final src = File('lib/features/books/books_screen.dart').readAsStringSync().replaceAll(RegExp(r'\s+'), ' ');
    expect(src, contains("d.data()['decisionSeen'] == false && (d.data()['deleted'] != true || d.data()['adminDeletion'] is Map)"));
    final repo = File('lib/services/repo.dart').readAsStringSync();
    expect(repo, contains("where('decisionSeen', isEqualTo: false)"));
  });
}
