/// N-1 (2026-11-28): yerel emulator release derlemesinde (LOCAL_EMULATOR_RELEASE) tarayıcıda kalmış Firebase Auth
/// oturum kaydını Firebase başlatılmadan ÖNCE siler. Neden: FlutterFire, Auth örneğini `Firebase.initializeApp` içinde
/// oluşturur; kayıtlı oturum varsa JS SDK onu emulator bağlantısı kurulmadan gerçek identitytoolkit.googleapis.com
/// adresinde doğrulamaya çalışır (400), oturumu siler ve ardından `useAuthEmulator` sessizce başarısız olur → sonraki
/// girişler de gerçek Google'a gider. Debug çalıştırmada (localhost) FlutterFire bunu kendisi çözer; canlı derlemede
/// emulator olmadığından sorun yoktur. Bu yüzden YALNIZCA yerel emulator release derlemesinde çağrılır.
library;

export 'auth_session_stub.dart' if (dart.library.js_interop) 'auth_session_web.dart';
