# iOS Yayınlama Gereksinimleri (App Store)

## Zorunlu
- **macOS + Xcode** (iOS derlemesi Windows'ta yapılamaz). Mac yoksa seçenekler:
  bulut Mac CI hizmetleri (ör. Codemagic, GitHub Actions macOS runner) veya kiralık bulut Mac.
- **Apple Developer Program** üyeliği (yıllık ücretli).
- Firebase'de iOS uygulaması: `flutterfire configure` (Mac'te veya Windows'ta çalıştırılabilir)
  → `ios/Runner/GoogleService-Info.plist` ve `firebase_options.dart`.
- Minimum iOS 15 (`scripts/setup.ps1` Podfile ve proje ayarını 15.0 yapar).

## Projede hazır olanlar
- `Info.plist`: `NSLocationWhenInUseUsageDescription` (Türkçe açıklama), `LSApplicationQueriesSchemes`,
  görünen ad "Eko Okur" — `setup.ps1` ekler.
- Uygulama içi **hesap silme** (Apple'ın zorunlu kuralı) — Profil > Hesabımı sil.
- Yol tarifi Apple Haritalar ile (`maps.apple.com`).

## Mac'te adımlar
```bash
cd app
flutter pub get
cd ios && pod install && cd ..
open ios/Runner.xcworkspace     # Signing & Capabilities → Team seç, Bundle ID: com.ekookur.ekoOkur
flutter build ipa --release
```
Ardından Xcode Organizer veya Transporter ile App Store Connect'e yükle → TestFlight → İnceleme.

## App Store Connect
- Gizlilik politikası URL'si, **App Privacy** (veri türleri: e-posta, kullanıcı içeriği, kullanım verisi;
  konum: uygulama işlevi için, kimlikle ilişkilendirilmez, saklanmaz).
- Ekran görüntüleri (6.7" ve 5.5"), açıklama, anahtar kelimeler, yaş derecelendirmesi.
- İnceleme notu: demo hesap e-posta/şifresi ver (inceleme ekibi giriş yapabilmeli).
