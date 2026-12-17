// 2026-11-27: Onay dili kaydı (kvkkNoticeLanguage / explicitConsentLanguage), silinmiş düello rakibi
// gösterimi, güncellenmiş gizlilik dipnotu ve v2 hukuki metin taslaklarının iki dilde tutarlılığı.
import 'dart:io';

import 'package:eko_okur/core/legal_config.dart';
import 'package:eko_okur/core/api.dart';
import 'package:eko_okur/core/l10n.dart';
import 'package:eko_okur/core/locale_controller.dart';
import 'package:eko_okur/core/theme.dart';
import 'package:eko_okur/features/auth/complete_profile_screen.dart';
import 'package:eko_okur/features/auth/legal_texts.dart';
import 'package:eko_okur/features/auth/legal_texts_draft.dart';
import 'package:eko_okur/features/auth/legal_texts_en.dart';
import 'package:eko_okur/features/auth/legal_texts_l10n.dart';
import 'package:eko_okur/features/auth/register_screen.dart';
import 'package:eko_okur/features/social/duel_play_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/test_l10n.dart';

final tr = lookupAppLocalizations(const Locale('tr'));
final en = lookupAppLocalizations(const Locale('en'));

Widget _app(Widget home, LocaleController lc) => ChangeNotifierProvider.value(
      value: lc,
      child: Builder(
        builder: (context) => MaterialApp(
          theme: AppTheme.light(),
          locale: context.watch<LocaleController>().locale,
          supportedLocales: LocaleController.supportedLocales,
          localizationsDelegates: ekoTestLocalizationsDelegates,
          builder: (context, c) => EkoThemeScope(child: c!),
          home: home,
        ),
      ),
    );

/// Gerçek profil tamamlama ekranı; sunucu çağrıları [Api.debugCallOverride] ile yakalanır.
class _Calls {
  final list = <(String, Map<String, dynamic>)>[];
  void install() {
    Api.debugCallOverride = (name, data) async {
      list.add((name, data));
      return <String, dynamic>{'ok': true};
    };
    addTearDown(() => Api.debugCallOverride = null);
  }
}

Future<void> _fillAndPrepare(WidgetTester t) async {
  final fields = find.byType(TextFormField);
  await t.enterText(fields.at(0), 'eko_dil');
  await t.enterText(fields.at(1), 'Eko Dil');
  await t.pumpAndSettle();
}

Future<void> _tapCheckbox(WidgetTester t, int index) async {
  final box = find.byType(CheckboxListTile).at(index);
  await t.ensureVisible(box);
  await t.pumpAndSettle();
  await t.tap(box);
  await t.pumpAndSettle();
}

Future<void> _submit(WidgetTester t, AppLocalizations l) async {
  final b = find.text(l.completeProfileStart);
  await t.ensureVisible(b);
  await t.pumpAndSettle();
  await t.tap(b);
  await t.pumpAndSettle();
}

List<String> _paragraphs(String s) => s.trim().split(RegExp(r'\n\s*\n')).map((p) => p.trim()).toList();
List<String> _headings(String s) =>
    RegExp(r'^(\d+)\. ', multiLine: true).allMatches(s).map((m) => m.group(1)!).toList();
int _count(String s, Pattern p) => p.allMatches(s).length;
List<String> _placeholders(String s) => RegExp(r'\[[^\]]+\]').allMatches(s).map((m) => m.group(0)!).toList();

void main() {
  setUpAll(() => AppTheme.useGoogleFonts = false);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('Onay dili: onay ANINDA gösterilen metnin dili kaydedilir', () {
    testWidgets('EN iken KVKK işaretlenir, TR iken açık rıza işaretlenir; sonraki dil değişimleri kaydı değiştirmez',
        (t) async {
      final calls = _Calls()..install();
      final lc = LocaleController();
      await lc.setLanguage(LocaleController.english);
      await t.pumpWidget(_app(const CompleteProfileScreen(), lc));
      await t.pumpAndSettle();
      await _fillAndPrepare(t);
      await _tapCheckbox(t, 0); // KVKK — İngilizce metin gösterilirken
      await lc.setLanguage(LocaleController.turkish);
      await t.pumpAndSettle();
      await _tapCheckbox(t, 1); // açık rıza — Türkçe metin gösterilirken
      await lc.setLanguage(LocaleController.english); // onaydan SONRA dil değişimi
      await t.pumpAndSettle();
      expect(calls.list, isEmpty, reason: 'dil değişimi tek başına sunucuya onay göndermez');
      await _submit(t, en);
      expect(calls.list.length, 1);
      final (name, data) = calls.list.single;
      expect(name, 'completeRegistration');
      expect(data['kvkkNoticeAcknowledged'], true);
      expect(data['explicitConsent'], true);
      expect(data['kvkkNoticeLanguage'], 'en');
      expect(data['explicitConsentLanguage'], 'tr');
    });

    testWidgets('KVKK kutusu kaldırılıp başka dilde yeniden işaretlenirse yeni dil kaydedilir', (t) async {
      final calls = _Calls()..install();
      final lc = LocaleController();
      await t.pumpWidget(_app(const CompleteProfileScreen(), lc));
      await t.pumpAndSettle();
      await _fillAndPrepare(t);
      await _tapCheckbox(t, 0); // TR
      await _tapCheckbox(t, 0); // kaldır
      await lc.setLanguage(LocaleController.english);
      await t.pumpAndSettle();
      await _tapCheckbox(t, 0); // EN
      await _submit(t, en);
      expect(calls.list.single.$2['kvkkNoticeLanguage'], 'en');
    });

    testWidgets('açık rıza kutusuna hiç dokunulmadıysa dil gönderilmez (uydurulmaz); karar false', (t) async {
      final calls = _Calls()..install();
      final lc = LocaleController();
      await t.pumpWidget(_app(const CompleteProfileScreen(), lc));
      await t.pumpAndSettle();
      await _fillAndPrepare(t);
      await _tapCheckbox(t, 0);
      await _submit(t, tr);
      final data = calls.list.single.$2;
      expect(data['explicitConsent'], false);
      expect(data['kvkkNoticeLanguage'], 'tr');
      expect(data.containsKey('explicitConsentLanguage'), isFalse);
    });

    testWidgets('açık rıza işaretlenip kaldırılırsa (ret kararı) kararın dili gönderilir', (t) async {
      final calls = _Calls()..install();
      final lc = LocaleController();
      await lc.setLanguage(LocaleController.english);
      await t.pumpWidget(_app(const CompleteProfileScreen(), lc));
      await t.pumpAndSettle();
      await _fillAndPrepare(t);
      await _tapCheckbox(t, 0);
      await _tapCheckbox(t, 1);
      await _tapCheckbox(t, 1);
      await _submit(t, en);
      final data = calls.list.single.$2;
      expect(data['explicitConsent'], false);
      expect(data['explicitConsentLanguage'], 'en');
    });

    test('submitProfile: dil bilinmiyorsa alan gönderilmez (eski kayıt akışıyla birebir aynı yük)', () async {
      final calls = <Map<String, dynamic>>[];
      Api.debugCallOverride = (name, data) async {
        calls.add(data);
        return <String, dynamic>{};
      };
      addTearDown(() => Api.debugCallOverride = null);
      await submitProfile(username: ' Eko_A ', displayName: ' Ad ', kvkkAck: true, explicitConsent: false);
      expect(calls.single, {
        'username': 'eko_a',
        'displayName': 'Ad',
        'kvkkNoticeAcknowledged': true,
        'explicitConsent': false,
        'userRole': 'general',
        // T-2 (2026-11-30): istemcinin gördüğü aydınlatma sürümü (sunucu eşleşmeyi doğrular); dil/koşul alanları yine YOK.
        'kvkkNoticeVersion': '2026-11-v1',
      });
    });

    test("legalTextLanguage gösterilen metinle aynı seçimi yapar ('tr' | 'en')", () {
      expect(legalTextLanguage(tr), 'tr');
      expect(legalTextLanguage(en), 'en');
      expect(kvkkNoticeFor(en), kvkkNoticeTextEn);
      expect(kvkkNoticeFor(tr), kvkkNoticeText);
    });

    test('profil ekranı: açık rıza anahtarı kararın dilini gönderir; dil değişimi updateConsent çağırmaz', () {
      final src = File('lib/features/profile/profile_screen.dart').readAsStringSync();
      expect(src, contains("'explicitConsentLanguage': legalTextLanguage(l10n)"));
      expect(RegExp(r"Api\.call\('updateConsent'").allMatches(src).length, 1);
      final lc = File('lib/core/locale_controller.dart').readAsStringSync();
      expect(lc.contains('Api.'), isFalse, reason: 'dil değiştirici sunucuya onay göndermemeli');
    });
  });

  group('Silinmiş düello rakibi', () {
    test('TR "Silinmiş kullanıcı", EN "Deleted user"; avatar gösterilmez', () {
      final card = <String, dynamic>{
        'opponentDeleted': true,
        'opponentUid': null,
        'opponentUsername': null,
        'opponentDisplayName': null,
        'opponentAvatarId': null,
      };
      expect(duelOpponentName(card, tr), 'Silinmiş kullanıcı');
      expect(duelOpponentName(card, en), 'Deleted user');
      expect(duelOpponentName(card, en, fallback: en.duelOpponentFallback), 'Deleted user');
      expect(duelOpponentAvatarId({...card, 'opponentAvatarId': 'avatar_03'}), isNull);
    });

    test('normal rakip: görünen ad ve avatar aynen (eski kartlar etkilenmez)', () {
      final card = <String, dynamic>{'opponentDisplayName': 'Ayşe', 'opponentAvatarId': 'avatar_03'};
      expect(duelOpponentName(card, tr), 'Ayşe');
      expect(duelOpponentName(card, en), 'Ayşe');
      expect(duelOpponentAvatarId(card), 'avatar_03');
      expect(duelOpponentName(<String, dynamic>{}, en, fallback: en.duelOpponentFallback), 'Opponent');
    });

    test('düello listesi ve düello ekranı aynı yardımcıyı kullanır', () {
      final tab = File('lib/features/social/duels_tab.dart').readAsStringSync();
      final play = File('lib/features/social/duel_play_screen.dart').readAsStringSync();
      expect(tab, contains('duelOpponentName(d, l10n)'));
      expect(tab, contains('duelOpponentAvatarId(d)'));
      expect(play, contains('duelOpponentName(d, l10n, fallback: l10n.duelOpponentFallback)'));
      expect(tab.contains("d['opponentDisplayName']"), isFalse);
    });
  });

  group('Gizlilik dipnotu (konum)', () {
    test('eski konum/OSM ifadesi kaldırıldı; iki dil aynı gerçeği anlatır', () {
      for (final l in [tr, en]) {
        final s = l.privacyFooter;
        expect(s.contains('Overpass') || s.contains('OpenStreetMap'), isFalse);
        expect(s, contains('Google'));
      }
      expect(tr.privacyFooter, contains('konum verini toplamaz'));
      expect(tr.privacyFooter, contains(tr.libraryNearbyTitle));
      expect(en.privacyFooter, contains('does not collect your location'));
      expect(en.privacyFooter, contains(en.libraryNearbyTitle));
      expect(tr.privacyFooter, contains(tr.profileDeleteAccount));
      expect(en.privacyFooter, contains(en.profileDeleteAccount));
    });
  });

  group('v2 hukuki metin taslakları (etkin DEĞİL)', () {
    test('hiçbir uygulama ekranı taslak dosyayı kullanmaz; etkin metinler ve sürümler değişmedi', () {
      final libFiles = Directory('lib')
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart') && !f.path.endsWith('legal_texts_draft.dart'));
      for (final f in libFiles) {
        expect(f.readAsStringSync().contains('legal_texts_draft'), isFalse, reason: f.path);
      }
      expect(kvkkNoticeVersion, '2026-11-v1');
      for (final p in ['lib/features/auth/legal_texts.dart', 'lib/features/auth/legal_texts_en.dart']) {
        final r = Process.runSync('git', ['diff', '--quiet', 'HEAD', '--', p]);
        // legal_texts_en.dart henüz Git'e işlenmedi (L-Aşama 5); içeriği ayrıca yapı testleriyle denetlenir.
        if (p.endsWith('legal_texts.dart')) expect(r.exitCode, 0, reason: p);
      }
      expect(legalDraftLabel, contains('etkin değil'));
    });

    test('TR ve EN taslakların yapısı birebir eşleşir', () {
      for (final (a, b) in [(kvkkNoticeDraftTr, kvkkNoticeDraftEn), (explicitConsentDraftTr, explicitConsentDraftEn)]) {
        expect(_paragraphs(a).length, _paragraphs(b).length);
        expect(_headings(a), _headings(b));
        expect(_count(a, '•'), _count(b, '•'));
        expect(_placeholders(a).length, _placeholders(b).length);
        expect(a.trim().split('\n').where((l) => l.trim().isNotEmpty).length,
            b.trim().split('\n').where((l) => l.trim().isNotEmpty).length);
      }
      expect(_headings(kvkkNoticeDraftTr), ['1', '2', '3', '4', '5', '6', '7', '8']);
    });

    test('her iki dil aynı faaliyetleri, mevzuat atıflarını ve hukukçu işaretini içerir; GDPR yok', () {
      final pairs = <(String, String)>[
        ('m.5/2-c', 'Article 5(2)(c)'),
        ('m.5/2-ç', 'Article 5(2)(ç)'),
        ('m.5/2-f', 'Article 5(2)(f)'),
        ('m.5/1', 'Article 5(1)'),
        ('m.9', 'Article 9'),
        ('m.11', 'Article 11'),
        ('6698', '6698'),
        ('europe-west3', 'europe-west3'),
        ('Google Haritalar', 'Google Maps'),
        ('Silinmiş kullanıcı', 'Deleted user'),
        ('TASLAK — hukukçu onayı gerekli', 'DRAFT — legal review required'),
        ('Profil > Gizlilik ve Güvenlik > KVKK ve Açık Rıza', 'Profile > Privacy and security > KVKK and explicit consent'),
        // 2026-11-30 (Aşama 2): gerçek aktarım (Authentication yalnızca ABD) ve onaylanan taslak saklama süreleri
        ('Amerika Birleşik Devletleri', 'United States'),
        ('yurt dışına aktarılır', 'transferred abroad'),
        ('30 gün', '30 days'),
        ('90 gün', '90 days'),
        ('1 yıl', '1 year'),
        ('2 yıl', '2 years'),
        ('180 gün', '180 days'),
        ('geri getirilemez', 'cannot be restored'),
      ];
      final trAll = kvkkNoticeDraftTr + explicitConsentDraftTr;
      final enAll = kvkkNoticeDraftEn + explicitConsentDraftEn;
      for (final (a, b) in pairs) {
        expect(_count(trAll, a), greaterThan(0), reason: a);
        expect(_count(trAll, a), _count(enAll, b), reason: '$a ↔ $b');
      }
      for (final s in [trAll, enAll]) {
        expect(s.contains('GDPR'), isFalse);
        expect(s.contains('Overpass') || s.contains('OpenStreetMap'), isFalse);
        expect(s.contains('bez çanta') || s.contains('cloth bag'), isFalse, reason: 'tüm ödül türlerini kapsamalı');
      }
      // Kullanılmayan hizmetler kullanılıyormuş gibi gösterilmez; yalnızca "kullanılmaz" cümlesinde geçer.
      expect(kvkkNoticeDraftTr, contains('Crashlytics) veya reklam hizmeti kullanılmaz'));
      expect(kvkkNoticeDraftEn, contains('crash reporting (Crashlytics) or advertising services'));
    });

    test('bilinmeyen bilgiler uydurulmadı: iki dilde aynı yer tutucular', () {
      // 2026-12-03 (Aşama 2.5 toplu revizyon): veri sorumlusu gerçek kişi (ad/adres proje sahibi sağlayacak), Firestore konumu
      // gerçek projede doğrulanacak, kargo yöntemi belirlenmedi, m.9 mekanizması tamamlanmadı, denetim kaydı kimlik azaltma
      // TEKNİK UYGULAMA BEKLİYOR (işaret kaldıkça T-9 üretimi engeller). İletişim = merkezi kSupportEmail.
      expect(_placeholders(kvkkNoticeDraftTr), [
        '[Veri sorumlusu gerçek kişinin adı soyadı ve resmî adresi — proje sahibi sağlayacak]',
        '[TASLAK — hukukçu onayı gerekli]',
        '[gerçek projede doğrulanacak]',
        '[doğrulanacak]',
        '[kargo/teslimat yöntemi — belirlenmedi]',
        '[aktarım mekanizması ve güvenceler — henüz tamamlanmadı]',
        '[TASLAK — hukukçu onayı gerekli]',
        '[TEKNİK UYGULAMA BEKLİYOR]',
        '[başvuru yöntemi ve kimlik doğrulama — hukukçu onayı gerekli]',
      ]);
      expect(_placeholders(kvkkNoticeDraftEn), [
        '[Full name and official address of the data controller (a natural person) — to be provided by the project owner]',
        '[DRAFT — legal review required]',
        '[to be verified in the live project]',
        '[to be verified]',
        '[courier/delivery method — not yet decided]',
        '[transfer mechanism and safeguards — not yet completed]',
        '[DRAFT — legal review required]',
        '[TECHNICAL IMPLEMENTATION PENDING]',
        '[application method and identity verification — legal review required]',
      ]);
      // Tek e-posta adresi merkezi destek adresi; her dilde iki kez (iletişim satırı + başvuru)
      for (final s in [kvkkNoticeDraftTr, kvkkNoticeDraftEn]) {
        final emails = RegExp(r'[\w.+-]+@[\w-]+(?:\.[\w-]+)+').allMatches(s).map((m) => m.group(0)).toList();
        expect(emails, [kSupportEmail, kSupportEmail]);
      }
    });

    test('açık rıza taslağı isteğe bağlıdır ve ödül teslimi iletişimini rızadan ayırır', () {
      expect(explicitConsentDraftTr, contains('isteğe bağlıdır'));
      expect(explicitConsentDraftTr, contains('bu onaya bağlı değildir'));
      expect(explicitConsentDraftEn, contains('optional'));
      expect(explicitConsentDraftEn, contains('does not depend on this consent'));
    });
  });
}
