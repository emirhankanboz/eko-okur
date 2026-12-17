# Kendi Firebase projenizi bağlama

> Emulator ile geliştirme için bu belge GEREKMEZ.

Bu depoda gerçek bir Firebase projesinin yapılandırması yoktur; `your-firebase-project-id` bir yer tutucudur.

## 1. Firebase konsolunda
1. Yeni proje oluşturun. Cloud Functions ve yeni projelerde Cloud Storage **Blaze** (kullandıkça öde) planı ister; bütçe
   uyarısı kurun.
2. **Authentication** → E-posta/Şifre'yi açın. Parola politikasını en az 8 karakter + rakam olarak zorunlu tutun.
   Kapalı test süresince **yeni kullanıcı kaydını (sign-up) kapatın**.
3. **Firestore** → `europe-west3` bölgesinde oluşturun (sonradan değişmez; Functions bölgesiyle aynı olmalı).
   **Storage**'ı da başlatın.

## 2. Proje kimliğini ve yapılandırmayı yazma
```powershell
node scripts\init-firebase-config.js --project <proje-id>
dart pub global activate flutterfire_cli
cd app;   flutterfire configure --project=<proje-id> --platforms=android,ios; cd ..
cd admin; flutterfire configure --project=<proje-id> --platforms=web; cd ..
```
- İlk komut kimliği kodda, testlerde ve betiklerde **birlikte** değiştirir. Elle değiştirirseniz hiçbirini atlamayın:
  `functions/src/config.ts` içindeki `CLOSED_TEST.projectId` eski kalırsa sunucudaki kapalı test kapısı devreye girmez.
- `flutterfire configure` gerçek `firebase_options.dart` ve `google-services.json` / `GoogleService-Info.plist` dosyalarını
  üretir. Hepsi `.gitignore` kapsamındadır.
- Android, `google-services.json` dosyasını Flutter'dan önce okur. Gerçek projenizin dosyası yerindeyken emulator modu
  `[core/duplicate-app]` hatasıyla açılmaz. Emulator'a dönmek için dosyayı depo dışına taşıyıp
  `node scripts\init-firebase-config.js` çalıştırın; canlı derlemeden önce gerçek dosyayı geri koyun.
- Destek e-postasını değiştirin: `support@eko-okur.invalid` (`app/lib/core/legal_config.dart`, `docs/legal/terms/*.txt`,
  ardından `python scripts/build_terms_dart.py` ve `python scripts/build_legal_pages.py`; testlerdeki beklenen değer).

`.firebaserc` varsayılan projesi bilerek `demo-eko-okur` kalır; böylece proje belirtilmeden yapılan dağıtım gerçek projeye gitmez.

## 3. Dağıtım
`firebase.json` dağıtımdan önce `scripts/legal-release-check.js` denetimini çalıştırır. Hukuki metinler ve yetkili onayı
tamamlanmadan dağıtım **bilerek engellenir**; bu denetimi kaldırmayın. Kontrollü test için:

```powershell
gcloud auth application-default login
npm --prefix functions run closed-test:live -- --project <proje-id> --enable
# docs/legal/closed-test-approval.example.json → closed-test-approval.json (yetkili kişi doldurur; Git'e girmez)
powershell -ExecutionPolicy Bypass -File scripts\deploy-closed-test.ps1 -Only rules
powershell -ExecutionPolicy Bypass -File scripts\deploy-closed-test.ps1 -Only functions
npm --prefix functions run seed:live  -- --project <proje-id>
npm --prefix functions run admin:live -- --project <proje-id> --email <yonetici-eposta>
npm --prefix functions run closed-test:live -- --project <proje-id> --add-tester --email <testci-eposta>
```
`system/closedTest` belgesi **kurallardan önce** oluşturulur (`--enable`) ve test süresince silinmez: belge yoksa Firestore
kuralları giriş yapmış her hesaba normal erişim verir. `firestore.n3-candidate.rules` ve `firestore.terms-candidate.rules`
yalnızca testlerde kullanılır; kapalı test kapısını içermezler, **dağıtmayın**.

## Güvenlik önerileri (yayından önce)
- Google Cloud Console → API anahtarları: API listesini daraltın; web anahtarına alan adı kısıtlaması koyun.
- Servis hesabı anahtarı indirmeyin; `gcloud auth application-default login` kullanın.
- Firebase **App Check** kodda hazır ama varsayılan olarak kapalıdır (`APP_CHECK`, `APP_CHECK_ENFORCE`).
- Authentication → Ayarlar → **E-posta numaralandırma koruması** açık olsun.
