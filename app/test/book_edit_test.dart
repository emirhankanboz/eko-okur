import 'package:eko_okur/features/books/add_book_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// Kitap düzenleme formu (Firebase çağrısı yapılmadan yalnızca arayüz ve doğrulama).
void main() {
  final initial = {
    'title': 'Kürk Mantolu Madonna',
    'author': 'Sabahattin Ali',
    'pages': 160,
    'review': 'Raif Efendi ile Maria Puder arasındaki hikâye çok etkileyiciydi, herkese öneririm.',
  };

  testWidgets('düzenleme modu mevcut bilgileri doldurur ve XP uyarısı gösterir', (tester) async {
    await tester.pumpWidget(MaterialApp(home: AddBookScreen(bookId: 'b1', initial: initial)));
    expect(find.text('Kitabı Düzenle'), findsOneWidget);
    expect(find.text('Kürk Mantolu Madonna'), findsOneWidget);
    expect(find.text('Sabahattin Ali'), findsOneWidget);
    expect(find.text('160'), findsOneWidget);
    expect(find.textContaining('Düzenleme XP kazandırmaz'), findsOneWidget);
    expect(find.text("Sayfa sayısını değiştirmek XP'yi etkilemez"), findsOneWidget);
    expect(find.text('Değişiklikleri Kaydet'), findsOneWidget);
  });

  testWidgets('düzenlemede de değerlendirme en az 50 karakter olmalı', (tester) async {
    await tester.pumpWidget(MaterialApp(home: AddBookScreen(bookId: 'b1', initial: initial)));
    await tester.enterText(find.byType(TextFormField).last, 'Kısa yorum');
    await tester.ensureVisible(find.text('Değişiklikleri Kaydet'));
    await tester.tap(find.text('Değişiklikleri Kaydet'));
    await tester.pump();
    expect(find.text('Değerlendirme en az 50 karakter olmalı'), findsOneWidget);
  });

  testWidgets('ekleme modu varsayılan başlıkla açılır', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: AddBookScreen()));
    expect(find.text('Bitirdiğim Kitap'), findsOneWidget);
    expect(find.text('Kitabı Ekle'), findsOneWidget);
  });
}
