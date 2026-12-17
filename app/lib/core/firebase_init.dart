import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../firebase_options.dart';
import 'app_check.dart';
import 'env.dart';

/// Emulator için demo proje. "demo-" önekli projeler gerçek Firebase'e hiç bağlanmaz.
FirebaseOptions _demoOptions() {
  final platform = kIsWeb
      ? 'web'
      : defaultTargetPlatform == TargetPlatform.iOS
          ? 'ios'
          : 'android';
  return FirebaseOptions(
    apiKey: Env.emulatorDemoApiKey,
    appId: '1:1234567890:$platform:0000000000000000',
    messagingSenderId: '1234567890',
    projectId: 'demo-eko-okur',
    storageBucket: 'demo-eko-okur.appspot.com',
  );
}

Future<void> initFirebase() async {
  // Emulator / canlı ortam karışmasına karşı fail-closed kontrol (bkz. env.dart).
  final target = resolveFirebaseTarget(
    useEmulator: Env.useEmulator,
    allowLive: Env.allowLiveFirebase,
    isRelease: kReleaseMode,
  );
  if (target == FirebaseTarget.emulator) {
    final options = _demoOptions();
    checkEmulatorProjectId(options.projectId);
    await Firebase.initializeApp(options: options);
    final host = Env.emulatorHost;
    // Yalnızca EMULATOR_HOST açıkça verildiyse otomatik 10.0.2.2 çevirisi kapanır (USB + adb reverse ile gerçek cihaz).
    final mapping = !Env.emulatorHostExplicit;
    await FirebaseAuth.instance.useAuthEmulator(host, 9099, automaticHostMapping: mapping);
    FirebaseFirestore.instance.useFirestoreEmulator(host, 8080, automaticHostMapping: mapping);
    FirebaseFunctions.instanceFor(region: Env.functionsRegion).useFunctionsEmulator(host, 5001, automaticHostMapping: mapping);
    debugPrint('Eko Okur: Firebase Emulator kullanılıyor ($host)');
  } else {
    final options = DefaultFirebaseOptions.currentPlatform;
    checkLiveProjectId(options.projectId);
    await Firebase.initializeApp(options: options);
    // App Check: varsayılan KAPALI; yalnızca APP_CHECK=true derlemelerinde (bkz. app_check.dart).
    await activateAppCheck(target);
    if (!kReleaseMode) debugPrint('Eko Okur: ⚠️ CANLI Firebase kullanılıyor (${options.projectId})');
  }
}
