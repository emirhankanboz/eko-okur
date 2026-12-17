# Görsel ve yazı tipi kaynakları

Durum: **✓** kaynağı doğrulandı · **⚠** depo herkese açılmadan önce proje sahibinin onayı gerekir.

| Dosyalar | Durum | Bilinen kaynak |
|---|---|---|
| `app/assets/google_fonts/*.ttf` (Inter, Manrope) | ✓ | SIL Open Font License 1.1; lisanslar aynı klasörde (`OFL-*.txt`) |
| `admin/assets/fonts/roboto/` | ✓ | Lisans metni aynı klasörde (`LICENSE.txt`) |
| `app/assets/flags/*.png` | ✓ | Proje içinde resmî geometriyle çizildi; dışarıdan indirilmedi |
| `app/assets/branding/eko_okur_splash.png` | ⚠ | Dosyanın içerik kimliği (C2PA) OpenAI görsel modeliyle üretildiğini belirtiyor. Ticari marka benzerliği ve kullanım koşulları proje sahibince kontrol edilmeli |
| `app/assets/branding/eko_okur_logo_transparent.png` ile ondan türetilen simge, açılış ve logo dosyaları (`app/android/**/mipmap-*`, `drawable-*`, `app/ios/**/Assets.xcassets`, `admin/web/legal-assets`, `admin/web/splash`) | ⚠ | Yukarıdaki logodan türetildi; aynı kontrol geçerli |
| `app/assets/avatars/avatar_01.png` … `avatar_25.png` | ⚠ | **Kaynak ve lisans kaydı yok.** Paylaşım hakkı doğrulanamadı |
| `app/web/icons`, `app/web/favicon.png`, `admin/web/icons`, `admin/web/favicon.png` | ⚠ | Flutter'ın varsayılan şablon simgelerine benziyor; Flutter markası ayrı kullanım kurallarına tabidir |

Avatarların hakkı doğrulanamazsa aynı adlarla (25 adet PNG) kendi görsellerinizi koyun: dosya adları
`app/lib/core/constants.dart` ve `functions/src/config.ts` ile eşleşmelidir.
