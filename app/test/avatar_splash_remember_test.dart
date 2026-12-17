import 'dart:async';
import 'dart:io';

import 'package:eko_okur/core/constants.dart';
import 'package:eko_okur/core/locale_controller.dart';
import 'package:eko_okur/core/remember_me.dart';
import 'package:eko_okur/core/theme.dart';
import 'package:eko_okur/core/widgets.dart';
import 'package:eko_okur/features/auth/login_screen.dart';
import 'package:eko_okur/features/profile/avatar_picker.dart';
import 'package:eko_okur/features/splash/splash_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/test_l10n.dart';

Widget _app(Widget child) => MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: ThemeController(ThemeMode.light)),
        ChangeNotifierProvider.value(value: LocaleController()),
      ],
      child: Builder(
        builder: (context) => MaterialApp(
          locale: context.watch<LocaleController>().locale,
          supportedLocales: LocaleController.supportedLocales,
          localizationsDelegates: ekoTestLocalizationsDelegates,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          builder: (context, c) => EkoThemeScope(child: c!),
          // Scaffold (dolayısıyla bir Material ataları) her zaman sağlanır: gerçek kullanımda
          // showModalBottomSheet/Scaffold bunu zaten verir; testte de aynı ortam kurulur.
          home: Scaffold(body: child),
        ),
      ),
    );

void main() {
  setUpAll(() => AppTheme.useGoogleFonts = false);

  group('Avatar varlıkları', () {
    test('25 avatar dosyası gerçekten mevcut ve pubspec.yaml ile kAvatarIds eşleşiyor', () {
      expect(kAvatarIds.length, 25);
      expect(kAvatarIds.first, 'avatar_01');
      expect(kAvatarIds.last, 'avatar_25');
      // Mevcut 20 kimliğin sırası ve adları DEĞİŞMEDİ (kayıtlı avatarId'ler bozulmasın).
      expect(kAvatarIds.take(20), [for (var i = 1; i <= 20; i++) 'avatar_${i.toString().padLeft(2, '0')}']);
      expect(kAvatarIds.skip(20), ['avatar_21', 'avatar_22', 'avatar_23', 'avatar_24', 'avatar_25']);
      expect(kAvatarIds.toSet().length, kAvatarIds.length); // yinelenen kimlik yok
      for (final id in kAvatarIds) {
        final f = File('assets/avatars/$id.png');
        expect(f.existsSync(), isTrue, reason: '${f.path} bulunamadı');
        expect(f.lengthSync(), greaterThan(0));
      }
      // Açılış logosu da gerçekten mevcut (şeffaf, ayrıştırılmış sürüm dahil).
      expect(File('assets/branding/eko_okur_splash.png').existsSync(), isTrue);
      expect(File('assets/branding/eko_okur_logo_transparent.png').existsSync(), isTrue);

      final pubspec = File('pubspec.yaml').readAsStringSync();
      expect(pubspec, contains('assets/avatars/'));
      expect(pubspec, contains('assets/branding/'));
    });

    test('yeni avatarlar (21–25) PNG, RGBA (şeffaf), kare ve mevcutlarla aynı ölçek aralığında', () {
      for (var i = 21; i <= 25; i++) {
        final bytes = File('assets/avatars/avatar_$i.png').readAsBytesSync();
        // PNG imzası
        expect(bytes.sublist(0, 8), [137, 80, 78, 71, 13, 10, 26, 10], reason: 'avatar_$i PNG değil');
        // IHDR: genişlik/yükseklik (big-endian) ve renk tipi 6 = RGBA (alfa kanalı var)
        int u32(int o) => (bytes[o] << 24) | (bytes[o + 1] << 16) | (bytes[o + 2] << 8) | bytes[o + 3];
        final w = u32(16), h = u32(20);
        expect(w, h, reason: 'avatar_$i kare değil');
        expect(w, inInclusiveRange(240, 400), reason: 'avatar_$i boyutu mevcut avatarlarla uyumsuz');
        expect(bytes[25], 6, reason: 'avatar_$i alfa kanallı (RGBA) değil');
      }
    });

    test('isValidAvatarId yalnızca gerçek 25 kimliği kabul eder', () {
      expect(isValidAvatarId('avatar_01'), isTrue);
      expect(isValidAvatarId('avatar_20'), isTrue);
      for (var i = 21; i <= 25; i++) {
        expect(isValidAvatarId('avatar_$i'), isTrue);
      }
      expect(isValidAvatarId('avatar_26'), isFalse);
      expect(isValidAvatarId('avatar_00'), isFalse);
      expect(isValidAvatarId(''), isFalse);
      expect(isValidAvatarId(null), isFalse);
      expect(isValidAvatarId('../../etc/passwd'), isFalse);
    });
  });

  group('UserAvatar (ortak bileşen)', () {
    testWidgets('geçerli avatarId ile yerel görseli gösterir', (tester) async {
      await tester.pumpWidget(_app(const Scaffold(body: UserAvatar(name: 'Elifnur', avatarId: 'avatar_05'))));
      await tester.pumpAndSettle();
      expect(find.byType(Image), findsOneWidget);
      expect(find.text('E'), findsNothing); // baş harf değil, görsel gösteriliyor
    });

    testWidgets('yeni avatarlar (21–25) görselle gösterilir, baş harfe düşmez', (tester) async {
      for (var i = 21; i <= 25; i++) {
        await tester.pumpWidget(_app(Scaffold(body: UserAvatar(name: 'Elifnur', avatarId: 'avatar_$i'))));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.image(AssetImage(avatarAssetPath('avatar_$i'))), findsOneWidget);
        expect(find.text('E'), findsNothing);
      }
    });

    testWidgets('geçersiz/boş avatarId için ÇÖKMEDEN baş harfe döner (eski hesap uyumluluğu)', (tester) async {
      await tester.pumpWidget(_app(const Scaffold(body: UserAvatar(name: 'Zeynep', avatarId: null))));
      expect(tester.takeException(), isNull);
      expect(find.text('Z'), findsOneWidget);

      await tester.pumpWidget(_app(const Scaffold(body: UserAvatar(name: 'Zeynep', avatarId: 'bozuk-veri-99'))));
      expect(tester.takeException(), isNull);
      expect(find.text('Z'), findsOneWidget);
    });

    testWidgets('isim boşsa "?" gösterir, çökmez', (tester) async {
      await tester.pumpWidget(_app(const Scaffold(body: UserAvatar(name: '', avatarId: null))));
      expect(tester.takeException(), isNull);
      expect(find.text('?'), findsOneWidget);
    });
  });

  group('Avatar seçim ekranı', () {
    testWidgets('25 avatarın tamamı grid içinde görüntülenir', (tester) async {
      await tester.pumpWidget(_app(const AvatarPickerSheet(initialAvatarId: null, name: 'Test')));
      await tester.pumpAndSettle();
      // 2026-12-03: başlık + ızgara tek kaydırma alanında (taşma düzeltmesi); ızgara SliverGrid.
      expect(find.byKey(const Key('avatar-picker-scroll')), findsOneWidget);
      expect(find.byType(SliverGrid), findsOneWidget);
      // Sheet'in başlangıç boyutu tüm 25'ini aynı anda ekranda tutmayabilir; kaydırarak say.
      final seen = <String>{};
      for (var i = 0; i < 10; i++) {
        for (final id in kAvatarIds) {
          if (find.image(AssetImage(avatarAssetPath(id))).evaluate().isNotEmpty) seen.add(id);
        }
        await tester.drag(find.byKey(const Key('avatar-picker-scroll')), const Offset(0, -300));
        await tester.pumpAndSettle();
      }
      expect(seen.length, 25);
    });

    testWidgets('yeni avatar (avatar_25) kaydırılıp seçilebilir ve Onayla o kimliği döner', (tester) async {
      String? result;
      await tester.pumpWidget(_app(Builder(builder: (context) {
        return Scaffold(
          body: Center(
            child: FilledButton(
              onPressed: () async {
                result = await showAvatarPickerSheet(context, currentAvatarId: null, name: 'Test');
              },
              child: const Text('aç'),
            ),
          ),
        );
      })));
      await tester.tap(find.text('aç'));
      await tester.pumpAndSettle();
      final target = find.image(AssetImage(avatarAssetPath('avatar_25')));
      await tester.scrollUntilVisible(target, 200, scrollable: find.byType(Scrollable).last);
      await tester.pumpAndSettle();
      await tester.tap(target.first);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.widgetWithText(FilledButton, 'Onayla'));
      await tester.pumpAndSettle();
      expect(result, 'avatar_25');
    });

    testWidgets('kayıtlı yeni avatar (avatar_23) seçim ekranı açılınca seçili gelir', (tester) async {
      await tester.pumpWidget(_app(const AvatarPickerSheet(initialAvatarId: 'avatar_23', name: 'Test')));
      await tester.pumpAndSettle();
      // Üstteki büyük önizleme (UserAvatar, 96 px) kayıtlı yeni avatarı gösterir.
      final preview = tester.widget<UserAvatar>(find.byType(UserAvatar).first);
      expect(preview.avatarId, 'avatar_23');
    });

    testWidgets('seçim yapmadan Onayla boş döner (varsayılan simgeye izin verir)', (tester) async {
      String? result;
      await tester.pumpWidget(_app(Builder(builder: (context) {
        return Scaffold(
          body: Center(
            child: FilledButton(
              onPressed: () async {
                result = await showAvatarPickerSheet(context, currentAvatarId: null, name: 'Test');
              },
              child: const Text('aç'),
            ),
          ),
        );
      })));
      await tester.tap(find.text('aç'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Onayla'));
      await tester.pumpAndSettle();
      expect(result, ''); // '' = bilinçli olarak seçim yapılmadı (null ile karışmasın diye)
    });

    testWidgets('bir avatara dokunup Onayla, o kimliği döner; Vazgeç null döner', (tester) async {
      String? result;
      Future<void> open() async {
        result = null;
        await tester.pumpWidget(_app(Builder(builder: (context) {
          return Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () async {
                  result = await showAvatarPickerSheet(context, currentAvatarId: null, name: 'Test');
                },
                child: const Text('aç'),
              ),
            ),
          );
        })));
        await tester.tap(find.text('aç'));
        await tester.pumpAndSettle();
      }

      await open();
      await tester.tap(find.image(AssetImage(avatarAssetPath('avatar_03'))).first);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.widgetWithText(FilledButton, 'Onayla'));
      await tester.pumpAndSettle();
      expect(result, 'avatar_03');

      await open();
      await tester.tap(find.widgetWithText(OutlinedButton, 'Vazgeç'));
      await tester.pumpAndSettle();
      expect(result, isNull);
    });
  });

  group('Beni Hatırla deposu', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('varsayılan KAPALI', () async {
      expect(await RememberMe.isEnabled(), isFalse);
    });

    test('ayarlanan tercih kalıcı olarak okunur', () async {
      await RememberMe.set(true);
      expect(await RememberMe.isEnabled(), isTrue);
      await RememberMe.set(false);
      expect(await RememberMe.isEnabled(), isFalse);
    });

    test('enforceAtColdStart: Firebase başlatılmamışken bile hata fırlatmaz (güvenli taraf)', () async {
      // Bu testte FirebaseAuth.instance erişimi platform kanalı olmadığı için başarısız olur;
      // enforceAtColdStart bunu yutup sessizce devam etmeli (uygulamayı asla çökertmemeli).
      await expectLater(RememberMe.enforceAtColdStart(), completes);
    });
  });

  group('Giriş/Kayıt üst bölümü (AuthHeader)', () {
    testWidgets('eski yeşil kare + kitap simgesi yerine açılış logosunu (şeffaf) kullanır', (tester) async {
      await tester.pumpWidget(_app(const AuthHeader(subtitle: 'Alt başlık')));
      await tester.pumpAndSettle();
      // Açılış animasyonuyla AYNI varlık kullanılıyor.
      expect(find.image(const AssetImage('assets/branding/eko_okur_logo_transparent.png')), findsOneWidget);
      // Eski tasarımın izleri kalmamalı: yeşil kare kutu / kitap ikonu yok.
      expect(find.byIcon(Icons.auto_stories_rounded), findsNothing);
      // Şeffaf arka planı koruyacak şekilde ek bir zemin (Container/kutu) EKLENMEDİ: logo
      // doğrudan Image olarak, herhangi bir dekorasyonlu Container'a sarılmadan durur.
      final image = tester.widget<Image>(find.byType(Image));
      expect(image.fit, BoxFit.contain); // en-boy oranı korunur, kırpma/esnetme yok
      expect(find.text('Eko Okur'), findsOneWidget);
      expect(find.text('Alt başlık'), findsOneWidget);
    });
  });

  group('Açılış animasyonu', () {
    testWidgets('logo scale=1.0 ile başlar, yumuşakça scale=1.05te sabitlenir, tekrar etmez', (tester) async {
      var navigated = 0;
      await tester.pumpWidget(_app(SplashScreen(
        readySignalForTest: Future<void>.value(),
        onReadyForTest: () => navigated++,
      )));

      double scaleOf() {
        final t = tester.widget<Transform>(find.ancestor(of: find.byType(Image), matching: find.byType(Transform)));
        return t.transform.getMaxScaleOnAxis();
      }

      expect(scaleOf(), closeTo(1.0, 0.001));
      await tester.pump(const Duration(milliseconds: 1400)); // yarı yol
      expect(scaleOf(), greaterThan(1.0));
      expect(scaleOf(), lessThan(SplashScreen.targetScale));
      await tester.pump(SplashScreen.duration); // animasyon tamamen bitsin
      expect(scaleOf(), closeTo(SplashScreen.targetScale, 0.001));

      // Fazladan zaman geçse de (örn. oturum kontrolü sürüyor olsaydı) hedefin ÜZERİNE
      // çıkmaz / küçülmez; tek seferlik, geri dönüşsüz animasyon.
      await tester.pump(const Duration(seconds: 2));
      expect(scaleOf(), closeTo(SplashScreen.targetScale, 0.001));

      await tester.pumpAndSettle();
      expect(navigated, 1); // tam olarak bir kez yönlendirildi
    });

    testWidgets('oturum kontrolü animasyondan uzun sürerse 1.05te kalıp yükleme göstergesi ekler', (tester) async {
      final ready = Completer<void>();
      await tester.pumpWidget(_app(SplashScreen(readySignalForTest: ready.future, onReadyForTest: () {})));
      await tester.pump(SplashScreen.duration);
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      ready.complete();
      // pumpAndSettle KULLANILMAZ: belirsiz süreli CircularProgressIndicator kendi başına
      // asla "yerleşmez" (sürekli kare talep eder); birkaç sabit pump yeterlidir.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
    });

    testWidgets('oturum animasyondan ÖNCE hazır olsa bile animasyon kısa kesilmez (en az bir kez tam oynar)',
        (tester) async {
      await tester.pumpWidget(_app(SplashScreen(
        readySignalForTest: Future<void>.value(), // anında hazır
        onReadyForTest: () {},
      )));
      await tester.pump(const Duration(milliseconds: 1400));
      final t = tester.widget<Transform>(find.ancestor(of: find.byType(Image), matching: find.byType(Transform)));
      // Oturum zaten hazır olsa bile, animasyon süresi dolmadan hâlâ 1.0 ile 1.05 arasında;
      // erken kesilip 1.05'e sıçramamış.
      expect(t.transform.getMaxScaleOnAxis(), lessThan(SplashScreen.targetScale));
      // Bekleyen zamanlayıcıları (minDelay) boşaltıp temiz biter.
      await tester.pumpAndSettle(SplashScreen.duration);
    });
  });

}
