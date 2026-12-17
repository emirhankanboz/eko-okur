import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

const _dbName = 'firebaseLocalStorageDb';
const _storeName = 'firebaseLocalStorage';

/// Firebase JS SDK'nın kalıcı oturum kayıtlarını temizler: `firebase:authUser:` anahtarları (local/sessionStorage) ve
/// IndexedDB `firebaseLocalStorageDb` deposunun İÇERİĞİ. Veritabanı silinmez (silme isteği başka bir bağlantı varken
/// "blocked" kalıp Firebase'in kendi açılışını da bekletebiliyor); yoksa oluşturulmaz (yükseltme iptal edilir).
Future<void> clearPersistedAuthSession() async {
  for (final storage in [web.window.localStorage, web.window.sessionStorage]) {
    final keys = <String>[];
    for (var i = 0; i < storage.length; i++) {
      final k = storage.key(i);
      if (k != null && k.startsWith('firebase:authUser:')) keys.add(k);
    }
    for (final k in keys) {
      storage.removeItem(k);
    }
  }

  final done = Completer<void>();
  void finish() {
    if (!done.isCompleted) done.complete();
  }

  try {
    final req = web.window.indexedDB.open(_dbName);
    req.onupgradeneeded = ((web.Event _) {
      // Veritabanı yok → kayıtlı oturum da yok; boş veritabanı oluşturmadan vazgeç (Firebase kendisi oluşturur).
      req.transaction?.abort();
    }).toJS;
    req.onsuccess = ((web.Event _) {
      final db = req.result as web.IDBDatabase;
      try {
        if (db.objectStoreNames.contains(_storeName)) {
          final tx = db.transaction(_storeName.toJS, 'readwrite');
          tx.objectStore(_storeName).clear();
          tx.oncomplete = ((web.Event _) {
            db.close();
            finish();
          }).toJS;
          tx.onerror = ((web.Event _) {
            db.close();
            finish();
          }).toJS;
        } else {
          db.close();
          finish();
        }
      } catch (_) {
        db.close();
        finish();
      }
    }).toJS;
    req.onerror = ((web.Event e) {
      e.preventDefault(); // yükseltme iptali beklenen bir "hata"dır
      finish();
    }).toJS;
    req.onblocked = ((web.Event _) => finish()).toJS;
  } catch (_) {
    finish();
  }
  // Hiçbir koşulda paneli bekletme.
  await done.future.timeout(const Duration(seconds: 2), onTimeout: () {});
}
