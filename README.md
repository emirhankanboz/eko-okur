# Eko Okur

Kitap okuma alışkanlığını ve çevre bilincini birleştiren, oyunlaştırılmış mobil uygulama.
Kullanıcılar bitirdikleri kitapları ekleyerek, çevre faaliyetleri kaydederek, bilgi yarışması ve
Atık Avcısı oyunu oynayarak XP kazanır; XP'lerini çevre dostu ödüllerde harcar.

| Bölüm | Teknoloji | Klasör |
|---|---|---|
| Mobil uygulama (Android, iOS, geliştirme için Web) | Flutter + Dart | `app/` |
| Yönetici paneli | Flutter Web | `admin/` |
| Sunucu iş kuralları | Cloud Functions (TypeScript, Node 22) | `functions/` |
| Veritabanı / kimlik / dosya kuralları | Firestore, Firebase Auth, Storage | `firestore.rules`, `storage.rules` |

## Bu depoda bilerek bulunmayanlar

| Eksik | Yerine ne var |
|---|---|
| Gerçek Firebase yapılandırması (`firebase_options.dart`, `google-services.json`, `GoogleService-Info.plist`) | `*.example` dosyaları; 2. adımdaki betik yerel kopyaları oluşturur |
| Gerçek proje kimliği ve destek e-postası | `your-firebase-project-id`, `support@eko-okur.invalid` |
| Gerçek yarışma soruları ve cevapları | Aynı biçimde 36 örnek soru (`functions/scripts/seed-questions.ts`) |
| İmza anahtarı | `app/android/key.properties.example` |
| Veriler, yedekler ve iç çalışma raporları | Kod yorumlarında adı geçen bazı belgeler (ör. `PROJECT_HANDOFF.md`, kimi `docs/` dosyaları) bu yüzden depoda yoktur |

Uygulama **Firebase Emulator ile tam çalışır**; hesap, kart veya gerçek proje gerekmez. `docs/legal/terms/` ve `admin/web/`
altındaki hukuki metinler **taslaktır**, yürürlükte değildir.

## 1. Gereksinimler (Windows 11)

| Araç | Sürüm |
|---|---|
| Flutter SDK | güncel stable (Dart 3.6+) |
| Android Studio | güncel (Android SDK + emulator) |
| Node.js | 22 LTS |
| JDK | 21 (Firebase Emulator Suite) |
| Firebase CLI | `npm install -g firebase-tools` |
| Git for Windows | test betiği Git Bash kullanır |

## 2. İlk kurulum

```powershell
node scripts\init-firebase-config.js
cd functions; npm ci; npm run build; cd ..
cd app;   flutter pub get; cd ..
cd admin; flutter pub get; cd ..
```

İlk komut **zorunludur**: örnek Firebase dosyalarını yerel adlarıyla kopyalar. Çalıştırılmazsa Flutter derlemesi
`firebase_options.dart` bulunamadığı için durur. Ağa bağlanmaz, var olan dosyaların üzerine yazmaz.

## 3. Emulator ile çalıştırma

```powershell
powershell -ExecutionPolicy Bypass -File scripts\start-emulators.ps1     # 1. terminal (arayüz: http://localhost:4000)
powershell -ExecutionPolicy Bypass -File scripts\seed-emulator.ps1       # 2. terminal: örnek sorular, ödüller, katsayılar
powershell -ExecutionPolicy Bypass -File scripts\run-app-emulator.ps1    # Android emulator açıkken
```

- Chrome: `run-app-emulator.ps1 -Device chrome` · Fiziksel telefon: `-HostIp <bilgisayarın yerel IP'si>`
- Emulator'lar `0.0.0.0` adresini dinler (telefonla test için); yalnızca güvendiğiniz ağda çalıştırın.
- **Yönetici olmak:** uygulamadan kayıt olun, sonra `seed-emulator.ps1 -AdminEmail <adresiniz>` ve `run-admin-emulator.ps1`.
- Emulator e-posta göndermez; doğrulama bağlantısı 1. terminalde görünür.

## 4. Testler

```powershell
cd functions; npm run test:unit; npm run test:emulator; cd ..
cd app;   flutter analyze; flutter test; cd ..
cd admin; flutter analyze; flutter test; cd ..
```

`test:emulator`, ayrı portlarda ve geçici bir klasörde Firestore/Storage kural testleri dahil entegrasyon testlerini çalıştırır.

## 5. Kendi Firebase projeniz

[`docs/FIREBASE_SETUP.md`](docs/FIREBASE_SETUP.md). Proje kimliğini elle tek tek değil,
`node scripts\init-firebase-config.js --project <proje-id>` ile değiştirin. Yayın: [`docs/ANDROID_RELEASE.md`](docs/ANDROID_RELEASE.md),
[`docs/IOS_RELEASE.md`](docs/IOS_RELEASE.md).

## 6. Güvenlik

- XP, ödül ve arkadaşlık gibi tüm durum değişiklikleri yalnızca Cloud Functions üzerinden yapılır; istemci yazamaz.
- Storage istemciye tamamen kapalıdır. Yarışma cevaplarını yalnızca yönetici okuyabilir.
- Firestore kuralları ve Functions, kapalı test süresince `tester` veya `admin` yetkisi ister.
- Dağıtım, hukuki denetim (`scripts/legal-release-check.js`) geçmeden bilerek durur.
- `.env`, servis hesabı, imza anahtarı, veri dışa aktarımı veya gerçek soru cevabı commit etmeyin.

## 7. Belgeler

[`ARCHITECTURE.md`](ARCHITECTURE.md) · [`PROJECT_SPEC.md`](PROJECT_SPEC.md) · [`DECISIONS.md`](DECISIONS.md) ·
[`DUEL_MANUAL_TEST_GUIDE.md`](DUEL_MANUAL_TEST_GUIDE.md) · [`ASSETS.md`](ASSETS.md) (görsellerin kaynağı)

## 8. Lisans ve telif hakkı

**© 2026 Eko Okur. All Rights Reserved. / Tüm hakları saklıdır.**

Bu proje açık kaynak **değildir** ve herhangi bir açık kaynak lisansı altında sunulmaz. Kaynak kodun herkese açık olarak
görüntülenebilmesi; kodu, tasarımı, metinleri, logoyu, avatarları veya diğer görselleri kullanma, kopyalama, değiştirme, dağıtma
ya da ticari amaçla kullanma izni vermez. Bunlar için proje sahibinden önceden yazılı izin alınmalıdır. GitHub'ın hizmet
koşullarının platform içinde tanıdığı haklar (görüntüleme ve çatallama) bunun istisnasıdır.

This project is **not** open source. No license is granted to use, copy, modify, or distribute any part of it without prior
written permission, except as provided by GitHub's Terms of Service.

Üçüncü taraf bileşenler (yazı tipleri, paketler) kendi lisanslarına tabidir; ayrıntılar: [`ASSETS.md`](ASSETS.md).
