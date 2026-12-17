// D6 (2026-11-28): Android sistem yedeği / cihazdan cihaza aktarım kapalı; uygulamanın kendi yerel saklaması korunur.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
  final rules = File('android/app/src/main/res/xml/data_extraction_rules.xml').readAsStringSync();

  test('manifest: allowBackup=false, fullBackupContent=false (≤ Android 11), dataExtractionRules (Android 12+)', () {
    expect(manifest, contains('android:allowBackup="false"'));
    expect(manifest, contains('android:fullBackupContent="false"'));
    expect(manifest, contains('android:dataExtractionRules="@xml/data_extraction_rules"'));
  });

  test('veri çıkarma kuralları: bulut yedeği ve cihaz aktarımında tüm alanlar hariç', () {
    for (final section in ['cloud-backup', 'device-transfer']) {
      final m = RegExp('<$section>(.*?)</$section>', dotAll: true).firstMatch(rules);
      expect(m, isNotNull, reason: section);
      for (final d in ['root', 'file', 'database', 'sharedpref', 'external']) {
        expect(m![1], contains('<exclude domain="$d" />'), reason: '$section/$d');
      }
      expect(m![1], isNot(contains('<include')), reason: section);
    }
  });

  test('uygulamanın kendi yerel saklaması kaldırılmadı (SharedPreferences tercihleri ve Firestore önbellek temizliği)', () {
    expect(File('lib/core/remember_me.dart').readAsStringSync(), contains('SharedPreferences'));
    expect(File('lib/core/account_cleanup.dart').readAsStringSync(), contains('clearPersistence'));
  });
}
