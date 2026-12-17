import 'package:eko_okur/core/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// Not: Firebase'e bağlı ekranların testleri emulator üzerinde integration_test ile yapılmalıdır.
// Bu testler Firebase gerektirmeyen ortak bileşenleri doğrular.
void main() {
  testWidgets('XpChip XP değerini Türkçe sayı biçimiyle gösterir', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: XpChip(xp: 15000))));
    expect(find.text('15.000 XP'), findsOneWidget);
  });

  testWidgets('EmptyState başlık ve açıklama gösterir', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: EmptyState(icon: Icons.book, title: 'Boş', subtitle: 'Açıklama')),
    ));
    expect(find.text('Boş'), findsOneWidget);
    expect(find.text('Açıklama'), findsOneWidget);
  });

  testWidgets('ProgressBar değeri 0–1 aralığına sıkıştırır', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: ProgressBar(value: 3))));
    final bar = tester.widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator));
    expect(bar.value, 1.0);
  });

  testWidgets('confirmDialog onaylanınca true döner', (tester) async {
    bool? result;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (c) => Scaffold(
          body: TextButton(
            onPressed: () async => result = await confirmDialog(c, 'Başlık', 'Mesaj', confirm: 'Evet'),
            child: const Text('aç'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('aç'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Evet'));
    await tester.pumpAndSettle();
    expect(result, isTrue);
  });
}
