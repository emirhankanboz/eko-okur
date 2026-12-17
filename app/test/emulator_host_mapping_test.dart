// 2026-12-03: gerçek Android cihaz (USB + adb reverse) için emulator adres çevirisi.
import 'dart:io';

import 'package:eko_okur/core/env.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('EMULATOR_HOST verilmediyse FlutterFire çevirisi açık (AVD/Chrome/Brave aynen); verildiyse kapalı', () {
    expect(Env.automaticHostMappingFor(''), isTrue);
    expect(Env.automaticHostMappingFor('127.0.0.1'), isFalse);
    expect(Env.automaticHostMappingFor('192.168.1.20'), isFalse);
    // Test ortamında --dart-define verilmez → varsayılan davranış.
    expect(Env.emulatorHostExplicit, isFalse);
  });

  test('çeviri parametresi YALNIZCA emulator dalında; canlı dal ve proje kimliği denetimleri değişmedi', () {
    final src = File('lib/core/firebase_init.dart').readAsStringSync().replaceAll('\r\n', '\n');
    final emu = src.substring(src.indexOf('if (target == FirebaseTarget.emulator)'), src.indexOf('} else {'));
    final live = src.substring(src.indexOf('} else {'));
    expect(emu, contains('final mapping = !Env.emulatorHostExplicit;'));
    for (final call in ['useAuthEmulator(host, 9099, automaticHostMapping: mapping)', 'useFirestoreEmulator(host, 8080, automaticHostMapping: mapping)',
      'useFunctionsEmulator(host, 5001, automaticHostMapping: mapping)']) {
      expect(emu, contains(call));
    }
    expect(emu, contains('checkEmulatorProjectId(options.projectId);'));
    expect(live, isNot(contains('automaticHostMapping')));
    expect(live, contains('checkLiveProjectId(options.projectId);'));
  });
}
