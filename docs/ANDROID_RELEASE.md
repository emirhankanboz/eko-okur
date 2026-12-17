# Android Yayınlama (Google Play)

## 1. İmza anahtarı (bir kez)
Anahtarı **proje klasörünün dışında** oluşturun; `keytool` parolayı gizli olarak sorar:
```powershell
keytool -genkeypair -v -storetype PKCS12 -keystore C:\guvenli\klasor\upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```
Anahtarı ve parolayı güvenli bir yerde yedekleyin. **Depoya koymayın.**

`app/android/key.properties.example` dosyasını `key.properties` adıyla kopyalayıp `storeFile` ve `keyAlias` değerlerini
yazın. **Dosyaya parola yazmayın:** parola alanı varsa Gradle her derlemeyi durdurur.

## 2. Denetim ve derleme
```powershell
powershell -ExecutionPolicy Bypass -File scripts\build-android-release.ps1 -CheckOnly
powershell -ExecutionPolicy Bypass -File scripts\build-android-release.ps1
```
Betik parolayı gizli girişle alır ve derleme bitince temizler. Anahtar veya parola yoksa release derlemesi bilerek durur;
debug imzasına düşülmez.

## 3. Sürüm
`app/pubspec.yaml` → `version: 1.0.0+1` (her yüklemede `+` sonrası artmalı).

## 4. Play Console
- Geliştirici hesabı: tek seferlik kayıt ücreti vardır (Google'ın güncel ücretine bak).
- Yeni uygulama → AAB yükle → önce **Dahili test**.
- Kişisel hesaplarda üretime çıkmadan önce kapalı test şartı olabilir (Play'in güncel kuralına bak).
- **Gizlilik politikası URL'si** (KVKK metninden hazırlanmış bir web sayfası).
- **Veri güvenliği formu:** e-posta, kullanıcı adı, uygulama etkinliği; yaklaşık konum (yalnızca
  cihazda/Overpass'a, saklanmaz); şifreleme aktarımda var; hesap silme mümkün.
- **Hesap silme bağlantısı:** Play, uygulama dışından da hesap silme talebi için bir web bağlantısı ister
  (ör. gizlilik sayfasında silme talep e-postası).
- İçerik derecelendirmesi, hedef kitle (13 yaş altı hedefleniyorsa ek aile politikaları!).
- Uygulama içinde para yerine geçen ödül bulunduğu için açıklamada ödüllerin yönetici onaylı
  ve stokla sınırlı olduğunu belirt.
