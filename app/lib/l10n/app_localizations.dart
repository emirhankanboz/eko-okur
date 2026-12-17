import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_tr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
      : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('tr'),
    Locale('en')
  ];

  /// Dil seçici butonunun ipucu metni.
  ///
  /// In tr, this message translates to:
  /// **'Dil seçimi'**
  String get languagePickerTooltip;

  /// Dil seçici butonu için ekran okuyucu etiketi.
  ///
  /// In tr, this message translates to:
  /// **'Dil: {language}. Değiştirmek için dokun.'**
  String languagePickerSemantics(String language);

  /// Ana sayfa başlığı; name = kullanıcının görünen adının ilk kelimesi (çevrilmez).
  ///
  /// In tr, this message translates to:
  /// **'Hoş geldin, {name}'**
  String homeGreeting(String name);

  /// Görünen ad yokken ana sayfa başlığı.
  ///
  /// In tr, this message translates to:
  /// **'Hoş geldin'**
  String get homeGreetingAnonymous;

  /// Ana sayfadaki avatar butonunun ekran okuyucu etiketi.
  ///
  /// In tr, this message translates to:
  /// **'Profil'**
  String get homeProfileSemantics;

  /// Tema butonu ipucu (koyu temadayken).
  ///
  /// In tr, this message translates to:
  /// **'Açık temaya geç'**
  String get themeSwitchToLight;

  /// Tema butonu ipucu (açık temadayken).
  ///
  /// In tr, this message translates to:
  /// **'Koyu temaya geç'**
  String get themeSwitchToDark;

  /// Giriş ekranı logo altı slogan.
  ///
  /// In tr, this message translates to:
  /// **'Oku, doğayı koru, XP kazan.'**
  String get authLoginSubtitle;

  /// E-posta alanı etiketi.
  ///
  /// In tr, this message translates to:
  /// **'E-posta'**
  String get authEmailLabel;

  /// Şifre alanı etiketi.
  ///
  /// In tr, this message translates to:
  /// **'Şifre'**
  String get authPasswordLabel;

  /// Giriş ekranında şifre boşken doğrulama mesajı.
  ///
  /// In tr, this message translates to:
  /// **'Şifre gerekli'**
  String get authPasswordRequired;

  /// Oturumu cihazda açık tutma seçeneği.
  ///
  /// In tr, this message translates to:
  /// **'Beni Hatırla'**
  String get authRememberMe;

  /// Şifre sıfırlama ekranına giden bağlantı.
  ///
  /// In tr, this message translates to:
  /// **'Şifremi unuttum'**
  String get authForgotPassword;

  /// Giriş butonu.
  ///
  /// In tr, this message translates to:
  /// **'Giriş Yap'**
  String get authLoginButton;

  /// Giriş ekranından kayıt ekranına giden buton.
  ///
  /// In tr, this message translates to:
  /// **'Hesabın yok mu? Kayıt ol'**
  String get authGoToRegister;

  /// Kayıt ekranı başlığı (AppBar).
  ///
  /// In tr, this message translates to:
  /// **'Kayıt Ol'**
  String get registerTitle;

  /// Kayıt ekranı logo altı slogan.
  ///
  /// In tr, this message translates to:
  /// **'Kitap oku, doğa için adım at, ödülleri topla.'**
  String get registerSubtitle;

  /// Onay penceresinin varsayılan onay butonu.
  ///
  /// In tr, this message translates to:
  /// **'Onayla'**
  String get commonConfirm;

  /// No description provided for @commonCancel.
  ///
  /// In tr, this message translates to:
  /// **'Vazgeç'**
  String get commonCancel;

  /// No description provided for @commonSave.
  ///
  /// In tr, this message translates to:
  /// **'Kaydet'**
  String get commonSave;

  /// No description provided for @commonClose.
  ///
  /// In tr, this message translates to:
  /// **'Kapat'**
  String get commonClose;

  /// Biçimlendirilmiş XP miktarı (xp = yerel biçimde sayı, ör. 15.000 / 15,000).
  ///
  /// In tr, this message translates to:
  /// **'{xp} XP'**
  String commonXp(String xp);

  /// No description provided for @rewardQuestCompleted.
  ///
  /// In tr, this message translates to:
  /// **'Görev tamamlandı: +{xp} XP'**
  String rewardQuestCompleted(String xp);

  /// No description provided for @rewardNewBadge.
  ///
  /// In tr, this message translates to:
  /// **'Yeni rozet: {title} 🏅'**
  String rewardNewBadge(String title);

  /// No description provided for @errorNetwork.
  ///
  /// In tr, this message translates to:
  /// **'Bağlantı hatası. İnternet bağlantını kontrol edip tekrar dene.'**
  String get errorNetwork;

  /// No description provided for @errorServerUnreachable.
  ///
  /// In tr, this message translates to:
  /// **'Sunucuya ulaşılamadı. Lütfen tekrar dene.'**
  String get errorServerUnreachable;

  /// No description provided for @errorSessionExpired.
  ///
  /// In tr, this message translates to:
  /// **'Oturumun sona ermiş. Lütfen yeniden giriş yap.'**
  String get errorSessionExpired;

  /// No description provided for @errorUnexpected.
  ///
  /// In tr, this message translates to:
  /// **'Beklenmeyen bir hata oluştu.'**
  String get errorUnexpected;

  /// No description provided for @authErrorInvalidEmail.
  ///
  /// In tr, this message translates to:
  /// **'Geçersiz e-posta adresi.'**
  String get authErrorInvalidEmail;

  /// No description provided for @authErrorUserDisabled.
  ///
  /// In tr, this message translates to:
  /// **'Bu hesap devre dışı bırakılmış.'**
  String get authErrorUserDisabled;

  /// No description provided for @authErrorWrongCredentials.
  ///
  /// In tr, this message translates to:
  /// **'E-posta veya şifre hatalı.'**
  String get authErrorWrongCredentials;

  /// No description provided for @authErrorEmailInUse.
  ///
  /// In tr, this message translates to:
  /// **'Bu e-posta adresiyle zaten bir hesap var.'**
  String get authErrorEmailInUse;

  /// No description provided for @authErrorWeakPassword.
  ///
  /// In tr, this message translates to:
  /// **'Şifre çok zayıf. En az 8 karakter kullan; harf ve rakam içersin.'**
  String get authErrorWeakPassword;

  /// No description provided for @authErrorTooManyRequests.
  ///
  /// In tr, this message translates to:
  /// **'Çok fazla deneme yapıldı. Biraz bekleyip tekrar dene.'**
  String get authErrorTooManyRequests;

  /// No description provided for @authErrorNoInternet.
  ///
  /// In tr, this message translates to:
  /// **'İnternet bağlantısı yok.'**
  String get authErrorNoInternet;

  /// No description provided for @authErrorRecentLogin.
  ///
  /// In tr, this message translates to:
  /// **'Güvenlik için şifreni yeniden girmelisin.'**
  String get authErrorRecentLogin;

  /// No description provided for @authErrorGeneric.
  ///
  /// In tr, this message translates to:
  /// **'Kimlik doğrulama hatası.'**
  String get authErrorGeneric;

  /// No description provided for @validationEmailRequired.
  ///
  /// In tr, this message translates to:
  /// **'E-posta gerekli'**
  String get validationEmailRequired;

  /// No description provided for @validationEmailInvalid.
  ///
  /// In tr, this message translates to:
  /// **'Geçerli bir e-posta gir'**
  String get validationEmailInvalid;

  /// No description provided for @validationPasswordTooShort.
  ///
  /// In tr, this message translates to:
  /// **'Şifre en az 8 karakter olmalı'**
  String get validationPasswordTooShort;

  /// No description provided for @validationPasswordLettersDigits.
  ///
  /// In tr, this message translates to:
  /// **'Şifre harf ve rakam içermeli'**
  String get validationPasswordLettersDigits;

  /// No description provided for @validationUsernameFormat.
  ///
  /// In tr, this message translates to:
  /// **'3–20 karakter; küçük harf, rakam ve _'**
  String get validationUsernameFormat;

  /// No description provided for @validationRequired.
  ///
  /// In tr, this message translates to:
  /// **'{label} gerekli'**
  String validationRequired(String label);

  /// No description provided for @validationMinLength.
  ///
  /// In tr, this message translates to:
  /// **'{label} en az {min} karakter olmalı'**
  String validationMinLength(String label, int min);

  /// No description provided for @validationMaxLength.
  ///
  /// In tr, this message translates to:
  /// **'{label} en fazla {max} karakter olabilir'**
  String validationMaxLength(String label, int max);

  /// No description provided for @validationNotNumber.
  ///
  /// In tr, this message translates to:
  /// **'{label} sayı olmalı'**
  String validationNotNumber(String label);

  /// No description provided for @validationRange.
  ///
  /// In tr, this message translates to:
  /// **'{label} {min}–{max} arasında olmalı'**
  String validationRange(String label, int min, int max);

  /// No description provided for @questDailyOpen.
  ///
  /// In tr, this message translates to:
  /// **'Günün ilk açılışı'**
  String get questDailyOpen;

  /// No description provided for @questDailyQuiz.
  ///
  /// In tr, this message translates to:
  /// **'Bir bilgi yarışması tamamla'**
  String get questDailyQuiz;

  /// No description provided for @questDailyEco.
  ///
  /// In tr, this message translates to:
  /// **'Bir çevre faaliyeti kaydet'**
  String get questDailyEco;

  /// No description provided for @questWeeklyBooks.
  ///
  /// In tr, this message translates to:
  /// **'İki uygun kitap bitir'**
  String get questWeeklyBooks;

  /// No description provided for @questWeeklyActiveDays.
  ///
  /// In tr, this message translates to:
  /// **'Beş farklı gün uygulamayı kullan'**
  String get questWeeklyActiveDays;

  /// No description provided for @questWeeklyEco.
  ///
  /// In tr, this message translates to:
  /// **'Üç çevre faaliyeti tamamla'**
  String get questWeeklyEco;

  /// No description provided for @ecoWalk.
  ///
  /// In tr, this message translates to:
  /// **'Araba yerine yürüyüş'**
  String get ecoWalk;

  /// No description provided for @ecoBike.
  ///
  /// In tr, this message translates to:
  /// **'Araba yerine bisiklet'**
  String get ecoBike;

  /// No description provided for @ecoTransit.
  ///
  /// In tr, this message translates to:
  /// **'Araba yerine toplu taşıma'**
  String get ecoTransit;

  /// No description provided for @ecoRecycle.
  ///
  /// In tr, this message translates to:
  /// **'Geri dönüşüm'**
  String get ecoRecycle;

  /// No description provided for @ecoWater.
  ///
  /// In tr, this message translates to:
  /// **'Su tasarrufu'**
  String get ecoWater;

  /// No description provided for @ecoElectricity.
  ///
  /// In tr, this message translates to:
  /// **'Elektrik tasarrufu'**
  String get ecoElectricity;

  /// No description provided for @ecoNoBag.
  ///
  /// In tr, this message translates to:
  /// **'Tek kullanımlık poşet kullanmama'**
  String get ecoNoBag;

  /// No description provided for @transitBus.
  ///
  /// In tr, this message translates to:
  /// **'Otobüs'**
  String get transitBus;

  /// No description provided for @transitMetro.
  ///
  /// In tr, this message translates to:
  /// **'Metro'**
  String get transitMetro;

  /// No description provided for @transitTram.
  ///
  /// In tr, this message translates to:
  /// **'Tramvay'**
  String get transitTram;

  /// No description provided for @quizCategoryEnvironment.
  ///
  /// In tr, this message translates to:
  /// **'Çevre ve Sürdürülebilirlik'**
  String get quizCategoryEnvironment;

  /// No description provided for @quizCategoryLiterature.
  ///
  /// In tr, this message translates to:
  /// **'Kitaplar ve Edebiyat'**
  String get quizCategoryLiterature;

  /// No description provided for @quizCategoryGeneral.
  ///
  /// In tr, this message translates to:
  /// **'Genel Kültür'**
  String get quizCategoryGeneral;

  /// Rozet adı (rol adı ile aynı Türkçe sözcük ama ayrı kavram).
  ///
  /// In tr, this message translates to:
  /// **'Kitap Kurdu'**
  String get badgeBookwormTitle;

  /// No description provided for @badgeBookwormDescription.
  ///
  /// In tr, this message translates to:
  /// **'10 uygun kitap bitir'**
  String get badgeBookwormDescription;

  /// Rozet adı.
  ///
  /// In tr, this message translates to:
  /// **'Doğa Dostu'**
  String get badgeNatureFriendTitle;

  /// No description provided for @badgeNatureFriendDescription.
  ///
  /// In tr, this message translates to:
  /// **'20 çevre faaliyeti kaydet'**
  String get badgeNatureFriendDescription;

  /// No description provided for @badgeQuizMasterTitle.
  ///
  /// In tr, this message translates to:
  /// **'Bilgi Ustası'**
  String get badgeQuizMasterTitle;

  /// No description provided for @badgeQuizMasterDescription.
  ///
  /// In tr, this message translates to:
  /// **'100 doğru cevap ver'**
  String get badgeQuizMasterDescription;

  /// No description provided for @badgeRecycleHeroTitle.
  ///
  /// In tr, this message translates to:
  /// **'Geri Dönüşüm Kahramanı'**
  String get badgeRecycleHeroTitle;

  /// No description provided for @badgeRecycleHeroDescription.
  ///
  /// In tr, this message translates to:
  /// **'Atık Avcısı\'nda toplam 500 puan'**
  String get badgeRecycleHeroDescription;

  /// No description provided for @badgeSteadyReaderTitle.
  ///
  /// In tr, this message translates to:
  /// **'İstikrarlı Okur'**
  String get badgeSteadyReaderTitle;

  /// No description provided for @badgeSteadyReaderDescription.
  ///
  /// In tr, this message translates to:
  /// **'7 günlük giriş serisi'**
  String get badgeSteadyReaderDescription;

  /// No description provided for @claimStatusPending.
  ///
  /// In tr, this message translates to:
  /// **'Bekliyor'**
  String get claimStatusPending;

  /// No description provided for @claimStatusCompleted.
  ///
  /// In tr, this message translates to:
  /// **'Tamamlandı'**
  String get claimStatusCompleted;

  /// No description provided for @claimStatusRejected.
  ///
  /// In tr, this message translates to:
  /// **'Reddedildi'**
  String get claimStatusRejected;

  /// No description provided for @claimStatusCancelled.
  ///
  /// In tr, this message translates to:
  /// **'İptal edildi'**
  String get claimStatusCancelled;

  /// Profil rolü (rozetten ayrı kavram).
  ///
  /// In tr, this message translates to:
  /// **'Kitap Kurdu'**
  String get roleBookworm;

  /// No description provided for @roleStudent.
  ///
  /// In tr, this message translates to:
  /// **'Öğrenci'**
  String get roleStudent;

  /// Profil rolü (rozet adı "Friend of Nature" ile karışmasın).
  ///
  /// In tr, this message translates to:
  /// **'Doğa Dostu'**
  String get roleNature;

  /// No description provided for @roleGeneral.
  ///
  /// In tr, this message translates to:
  /// **'Genel Kullanıcı'**
  String get roleGeneral;

  /// No description provided for @profileUsernameLabel.
  ///
  /// In tr, this message translates to:
  /// **'Kullanıcı adı'**
  String get profileUsernameLabel;

  /// No description provided for @profileUsernameHelper.
  ///
  /// In tr, this message translates to:
  /// **'Arkadaşların seni bu adla bulur'**
  String get profileUsernameHelper;

  /// No description provided for @profileDisplayNameLabel.
  ///
  /// In tr, this message translates to:
  /// **'Görünen ad'**
  String get profileDisplayNameLabel;

  /// No description provided for @consentKvkkCheckbox.
  ///
  /// In tr, this message translates to:
  /// **'KVKK Aydınlatma Metni\'ni okudum (zorunlu)'**
  String get consentKvkkCheckbox;

  /// T-1 kullanım koşulları
  ///
  /// In tr, this message translates to:
  /// **'Kullanım koşullarını okudum ve kabul ediyorum (zorunlu)'**
  String get consentTermsCheckbox;

  /// T-1 kullanım koşulları
  ///
  /// In tr, this message translates to:
  /// **'Kullanım Koşulları'**
  String get legalTermsTitle;

  /// T-1 kullanım koşulları
  ///
  /// In tr, this message translates to:
  /// **'Devam etmek için kullanım koşullarını kabul etmelisin.'**
  String get registerTermsRequired;

  /// No description provided for @consentReadText.
  ///
  /// In tr, this message translates to:
  /// **'Metni oku'**
  String get consentReadText;

  /// KVKK aydınlatma metni başlığı (metnin kendisi L-Aşama 5'e kadar Türkçe).
  ///
  /// In tr, this message translates to:
  /// **'Aydınlatma Metni'**
  String get legalNoticeTitle;

  /// No description provided for @consentExplicitCheckbox.
  ///
  /// In tr, this message translates to:
  /// **'Bilgilendirme e-postaları için açık rıza veriyorum (isteğe bağlı)'**
  String get consentExplicitCheckbox;

  /// No description provided for @legalConsentTitle.
  ///
  /// In tr, this message translates to:
  /// **'Açık Rıza Metni'**
  String get legalConsentTitle;

  /// No description provided for @avatarChoiceTitle.
  ///
  /// In tr, this message translates to:
  /// **'Avatarını Seç'**
  String get avatarChoiceTitle;

  /// No description provided for @avatarChoiceOptional.
  ///
  /// In tr, this message translates to:
  /// **'İsteğe bağlı · dokunup bir avatar seç'**
  String get avatarChoiceOptional;

  /// No description provided for @avatarChoiceTapToChange.
  ///
  /// In tr, this message translates to:
  /// **'Değiştirmek için dokun'**
  String get avatarChoiceTapToChange;

  /// No description provided for @avatarPickerSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'Seni temsil edecek bir avatar seç. İstersen bu adımı atlayabilirsin.'**
  String get avatarPickerSubtitle;

  /// No description provided for @registerKvkkRequired.
  ///
  /// In tr, this message translates to:
  /// **'Devam etmek için aydınlatma metnini okuduğunu onaylamalısın.'**
  String get registerKvkkRequired;

  /// No description provided for @registerPasswordRepeat.
  ///
  /// In tr, this message translates to:
  /// **'Şifre (tekrar)'**
  String get registerPasswordRepeat;

  /// No description provided for @registerPasswordMismatch.
  ///
  /// In tr, this message translates to:
  /// **'Şifreler eşleşmiyor'**
  String get registerPasswordMismatch;

  /// No description provided for @authShowPassword.
  ///
  /// In tr, this message translates to:
  /// **'Şifreyi göster'**
  String get authShowPassword;

  /// No description provided for @authHidePassword.
  ///
  /// In tr, this message translates to:
  /// **'Şifreyi gizle'**
  String get authHidePassword;

  /// No description provided for @profileRoleLabel.
  ///
  /// In tr, this message translates to:
  /// **'Kullanıcı rolü'**
  String get profileRoleLabel;

  /// No description provided for @profileRoleHelper.
  ///
  /// In tr, this message translates to:
  /// **'Bu seçim yönetici yetkisi vermez.'**
  String get profileRoleHelper;

  /// No description provided for @registerCreateAccount.
  ///
  /// In tr, this message translates to:
  /// **'Hesap Oluştur'**
  String get registerCreateAccount;

  /// No description provided for @completeProfileKvkkRequired.
  ///
  /// In tr, this message translates to:
  /// **'Aydınlatma metnini okuduğunu onaylamalısın.'**
  String get completeProfileKvkkRequired;

  /// No description provided for @completeProfileTitle.
  ///
  /// In tr, this message translates to:
  /// **'Profilini Tamamla'**
  String get completeProfileTitle;

  /// Kısa çıkış butonu (AppBar / onay butonu).
  ///
  /// In tr, this message translates to:
  /// **'Çıkış'**
  String get commonSignOutShort;

  /// No description provided for @completeProfileIntro.
  ///
  /// In tr, this message translates to:
  /// **'Eko Okur\'u kullanmaya başlamak için bir kullanıcı adı seç.'**
  String get completeProfileIntro;

  /// No description provided for @completeProfileStart.
  ///
  /// In tr, this message translates to:
  /// **'Başla'**
  String get completeProfileStart;

  /// Hesabın var olup olmadığını SIZDIRMAYAN ortak mesaj.
  ///
  /// In tr, this message translates to:
  /// **'Bu adrese kayıtlı bir hesap varsa şifre sıfırlama bağlantısı gönderildi.'**
  String get forgotPasswordSent;

  /// No description provided for @forgotPasswordTitle.
  ///
  /// In tr, this message translates to:
  /// **'Şifre Sıfırlama'**
  String get forgotPasswordTitle;

  /// No description provided for @forgotPasswordIntro.
  ///
  /// In tr, this message translates to:
  /// **'Hesabına kayıtlı e-posta adresini gir. Sana şifreni sıfırlaman için bir bağlantı göndereceğiz.'**
  String get forgotPasswordIntro;

  /// No description provided for @forgotPasswordSend.
  ///
  /// In tr, this message translates to:
  /// **'Bağlantı Gönder'**
  String get forgotPasswordSend;

  /// No description provided for @navHome.
  ///
  /// In tr, this message translates to:
  /// **'Ana Sayfa'**
  String get navHome;

  /// No description provided for @navBooks.
  ///
  /// In tr, this message translates to:
  /// **'Kitaplar'**
  String get navBooks;

  /// No description provided for @navGame.
  ///
  /// In tr, this message translates to:
  /// **'Oyun'**
  String get navGame;

  /// XP ile ödül alınan bölümün adı (alt menü ve başlıklar).
  ///
  /// In tr, this message translates to:
  /// **'Market'**
  String get navMarket;

  /// Profil sekmesi ve ekran başlığı.
  ///
  /// In tr, this message translates to:
  /// **'Profil'**
  String get profileTitle;

  /// No description provided for @profileEditTooltip.
  ///
  /// In tr, this message translates to:
  /// **'Profili düzenle'**
  String get profileEditTooltip;

  /// No description provided for @profileTotalXp.
  ///
  /// In tr, this message translates to:
  /// **'Toplam XP'**
  String get profileTotalXp;

  /// No description provided for @profileBestStreak.
  ///
  /// In tr, this message translates to:
  /// **'En iyi seri'**
  String get profileBestStreak;

  /// No description provided for @commonDaysCount.
  ///
  /// In tr, this message translates to:
  /// **'{count} gün'**
  String commonDaysCount(int count);

  /// Profildeki kitap sayısı istatistiğinin etiketi.
  ///
  /// In tr, this message translates to:
  /// **'Kitap'**
  String get profileBooksStat;

  /// No description provided for @profileSectionAccount.
  ///
  /// In tr, this message translates to:
  /// **'Hesabım'**
  String get profileSectionAccount;

  /// No description provided for @badgesTitle.
  ///
  /// In tr, this message translates to:
  /// **'Rozetler'**
  String get badgesTitle;

  /// No description provided for @profileBadgesSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'{earned}/{total} kazanıldı · paylaş'**
  String profileBadgesSubtitle(int earned, int total);

  /// No description provided for @friendsTitle.
  ///
  /// In tr, this message translates to:
  /// **'Arkadaşlar'**
  String get friendsTitle;

  /// No description provided for @profilePendingRequest.
  ///
  /// In tr, this message translates to:
  /// **'Bekleyen istek var'**
  String get profilePendingRequest;

  /// No description provided for @ledgerTitle.
  ///
  /// In tr, this message translates to:
  /// **'XP Hareketleri'**
  String get ledgerTitle;

  /// No description provided for @profileSectionAppearance.
  ///
  /// In tr, this message translates to:
  /// **'Görünüm'**
  String get profileSectionAppearance;

  /// No description provided for @profileSectionPrivacy.
  ///
  /// In tr, this message translates to:
  /// **'Gizlilik ve Güvenlik'**
  String get profileSectionPrivacy;

  /// No description provided for @privacyTitle.
  ///
  /// In tr, this message translates to:
  /// **'KVKK ve Açık Rıza'**
  String get privacyTitle;

  /// No description provided for @profileChangePassword.
  ///
  /// In tr, this message translates to:
  /// **'Şifre değiştir'**
  String get profileChangePassword;

  /// No description provided for @profilePasswordLinkSent.
  ///
  /// In tr, this message translates to:
  /// **'Şifre değiştirme bağlantısı {email} adresine gönderildi.'**
  String profilePasswordLinkSent(String email);

  /// No description provided for @profileSignOut.
  ///
  /// In tr, this message translates to:
  /// **'Çıkış yap'**
  String get profileSignOut;

  /// No description provided for @profileSignOutConfirm.
  ///
  /// In tr, this message translates to:
  /// **'Hesabından çıkış yapılsın mı?'**
  String get profileSignOutConfirm;

  /// No description provided for @profileDeleteAccount.
  ///
  /// In tr, this message translates to:
  /// **'Hesabımı sil'**
  String get profileDeleteAccount;

  /// No description provided for @deleteAccountTitle.
  ///
  /// In tr, this message translates to:
  /// **'Hesabı sil'**
  String get deleteAccountTitle;

  /// No description provided for @deleteAccountBody.
  ///
  /// In tr, this message translates to:
  /// **'Bu işlem geri alınamaz. Profilin, kitapların, faaliyetlerin, XP\'lerin ve arkadaşlıkların silinir. Bekleyen ödül taleplerin iptal edilir. Onaylamak için şifreni gir.'**
  String get deleteAccountBody;

  /// No description provided for @deleteAccountConfirm.
  ///
  /// In tr, this message translates to:
  /// **'Kalıcı olarak sil'**
  String get deleteAccountConfirm;

  /// No description provided for @deleteAccountDone.
  ///
  /// In tr, this message translates to:
  /// **'Hesabın silindi. Eko Okur\'u kullandığın için teşekkürler 🌱'**
  String get deleteAccountDone;

  /// No description provided for @verifyEmailTitle.
  ///
  /// In tr, this message translates to:
  /// **'E-posta adresin doğrulanmadı'**
  String get verifyEmailTitle;

  /// No description provided for @verifyEmailBody.
  ///
  /// In tr, this message translates to:
  /// **'Market ödüllerini talep edebilmek için e-postandaki doğrulama bağlantısına tıkla.'**
  String get verifyEmailBody;

  /// No description provided for @verifyEmailSent.
  ///
  /// In tr, this message translates to:
  /// **'Doğrulama e-postası gönderildi.'**
  String get verifyEmailSent;

  /// No description provided for @verifyEmailResend.
  ///
  /// In tr, this message translates to:
  /// **'Tekrar gönder'**
  String get verifyEmailResend;

  /// No description provided for @verifyEmailNotYet.
  ///
  /// In tr, this message translates to:
  /// **'Henüz doğrulanmamış görünüyor.'**
  String get verifyEmailNotYet;

  /// No description provided for @verifyEmailDone.
  ///
  /// In tr, this message translates to:
  /// **'Doğruladım'**
  String get verifyEmailDone;

  /// XP hareketi kategorisi.
  ///
  /// In tr, this message translates to:
  /// **'Kitap'**
  String get ledgerCategoryBook;

  /// No description provided for @ledgerCategoryEco.
  ///
  /// In tr, this message translates to:
  /// **'Çevre faaliyeti'**
  String get ledgerCategoryEco;

  /// No description provided for @ledgerCategoryQuiz.
  ///
  /// In tr, this message translates to:
  /// **'Bilgi yarışması'**
  String get ledgerCategoryQuiz;

  /// Atık ayırma oyununun adı.
  ///
  /// In tr, this message translates to:
  /// **'Atık Avcısı'**
  String get gameWasteHunterName;

  /// No description provided for @ledgerCategoryQuest.
  ///
  /// In tr, this message translates to:
  /// **'Görev ödülü'**
  String get ledgerCategoryQuest;

  /// No description provided for @ledgerRefund.
  ///
  /// In tr, this message translates to:
  /// **'Ödül iadesi'**
  String get ledgerRefund;

  /// XP Hareketleri: yönetici sahte/uygunsuz kitabı silip o kitaptan kazanılan XP'yi geri aldı (ledger reason revoke:admin).
  ///
  /// In tr, this message translates to:
  /// **'Kitap XP\'si geri alındı'**
  String get ledgerBookRevoked;

  /// No description provided for @ledgerEmpty.
  ///
  /// In tr, this message translates to:
  /// **'Henüz XP hareketi yok'**
  String get ledgerEmpty;

  /// T-8 hukuki bilgiler ve destek
  ///
  /// In tr, this message translates to:
  /// **'Hukuki bilgiler ve destek'**
  String get legalInfoTitle;

  /// T-8 hukuki bilgiler ve destek
  ///
  /// In tr, this message translates to:
  /// **'KVKK Aydınlatma Metni'**
  String get legalInfoNotice;

  /// T-8 hukuki bilgiler ve destek
  ///
  /// In tr, this message translates to:
  /// **'Gizlilik politikası'**
  String get legalInfoPrivacyPolicy;

  /// T-8 hukuki bilgiler ve destek
  ///
  /// In tr, this message translates to:
  /// **'Kullanım koşulları'**
  String get legalInfoTerms;

  /// T-8 hukuki bilgiler ve destek
  ///
  /// In tr, this message translates to:
  /// **'Hesap silme'**
  String get legalInfoDeletion;

  /// T-8 hukuki bilgiler ve destek
  ///
  /// In tr, this message translates to:
  /// **'Destek ve iletişim'**
  String get legalInfoSupport;

  /// T-8 hukuki bilgiler ve destek
  ///
  /// In tr, this message translates to:
  /// **'İtiraz başvurusu'**
  String get legalInfoAppeal;

  /// T-8 hukuki bilgiler ve destek
  ///
  /// In tr, this message translates to:
  /// **'Uygulama içinde, internet olmadan okunabilir'**
  String get legalInfoOfflineHint;

  /// T-8 hukuki bilgiler ve destek
  ///
  /// In tr, this message translates to:
  /// **'Henüz yayımlanmadı'**
  String get legalInfoNotPublished;

  /// T-8 hukuki bilgiler ve destek
  ///
  /// In tr, this message translates to:
  /// **'Henüz yürürlükte değil'**
  String get legalInfoTermsNotActive;

  /// T-8 hukuki bilgiler ve destek
  ///
  /// In tr, this message translates to:
  /// **'Destek iletişim bilgisi henüz yayımlanmadı'**
  String get legalInfoSupportMissing;

  /// T-8 hukuki bilgiler ve destek
  ///
  /// In tr, this message translates to:
  /// **'Tarayıcıda açılır'**
  String get legalInfoOpensExternally;

  /// T-8 hukuki bilgiler ve destek
  ///
  /// In tr, this message translates to:
  /// **'Bağlantı açılamadı. Lütfen daha sonra tekrar dene.'**
  String get legalInfoLinkFailed;

  /// T-8 hukuki bilgiler ve destek
  ///
  /// In tr, this message translates to:
  /// **'• Hesabını Profil > Hesabımı sil adımıyla uygulama içinden kalıcı olarak silebilirsin.\n• Silme işlemi kalıcıdır ve geri alınamaz; silinen hesap, XP, kitaplar ve rozetler geri getirilemez.\n• Bekleyen ödül taleplerin iptal edilir.\n• Bazı sınırlı kayıtlar yasal yükümlülükler nedeniyle kişisel bilgilerinden arındırılarak saklanabilir; ayrıntılar gizlilik politikasında açıklanır.'**
  String get legalInfoDeletionBody;

  /// T-8 hukuki bilgiler ve destek
  ///
  /// In tr, this message translates to:
  /// **'• Bir yönetici işleminin (ör. kitap silme veya ödül talebinin reddi) hatalı olduğunu düşünüyorsan, işlemden itibaren {days} gün içinde destek kanalı üzerinden itiraz edebilirsin.\n• İtirazlara {businessDays} iş günü içinde yanıt vermeyi hedefleriz.\n• Bu süreler kanundan doğan diğer haklarını sınırlamaz.\n• Silinmiş bir hesap itiraz sonucunda da geri getirilemez.'**
  String legalInfoAppealBody(int days, int businessDays);

  /// T-8 hukuki bilgiler ve destek
  ///
  /// In tr, this message translates to:
  /// **'• Destek iletişim bilgisi yayımlandığında bu ekranda yer alacak.'**
  String get legalInfoAppealSupportPending;

  /// T-2 yeniden bilgilendirme
  ///
  /// In tr, this message translates to:
  /// **'Hukuki metinler güncellendi'**
  String get legalUpdateTitle;

  /// T-2 yeniden bilgilendirme
  ///
  /// In tr, this message translates to:
  /// **'Aşağıdaki metinlerin yeni sürümü yürürlüğe girdi. Yalnızca değişen metinler gösterilir; her biri ayrı bir işlemdir.'**
  String get legalUpdateIntro;

  /// T-2 yeniden bilgilendirme
  ///
  /// In tr, this message translates to:
  /// **'Kişisel verilerinin işlenmesine ilişkin aydınlatma metni güncellendi (sürüm {version}). Bu bir onay değil, bilgilendirmedir.'**
  String legalUpdateNoticeBody(String version);

  /// T-2 yeniden bilgilendirme
  ///
  /// In tr, this message translates to:
  /// **'Güncellenen aydınlatma metnini okudum'**
  String get legalUpdateNoticeCheckbox;

  /// T-2 yeniden bilgilendirme
  ///
  /// In tr, this message translates to:
  /// **'Kullanım koşulları güncellendi (sürüm {version}).'**
  String legalUpdateTermsBody(String version);

  /// T-2 yeniden bilgilendirme
  ///
  /// In tr, this message translates to:
  /// **'Açık rıza metni güncellendi (sürüm {version}). Daha önce verdiğin rıza yeni metni kapsamaz; yeniden vermek isteğe bağlıdır.'**
  String legalUpdateConsentBody(String version);

  /// T-2 yeniden bilgilendirme
  ///
  /// In tr, this message translates to:
  /// **'İsteğe bağlı — vermesen de uygulamayı kullanmaya devam edebilirsin.'**
  String get legalUpdateConsentOptional;

  /// T-2 yeniden bilgilendirme
  ///
  /// In tr, this message translates to:
  /// **'Devam et'**
  String get legalUpdateContinue;

  /// T-2 yeniden bilgilendirme
  ///
  /// In tr, this message translates to:
  /// **'Daha sonra'**
  String get legalUpdateLater;

  /// T-2 yeniden bilgilendirme
  ///
  /// In tr, this message translates to:
  /// **'Kaydedilemedi, lütfen tekrar dene.'**
  String get legalUpdateFailed;

  /// T-2 yeniden bilgilendirme
  ///
  /// In tr, this message translates to:
  /// **'Açık rızanı her zaman Profil > Gizlilik ve Güvenlik bölümünden geri çekebilir, hesabını aynı bölümden silebilirsin.'**
  String get legalUpdateRights;

  /// T-8 itiraz bilgisinde destek adresi
  ///
  /// In tr, this message translates to:
  /// **'• Destek ve itiraz adresi: {email}'**
  String legalInfoAppealSupportContact(String email);

  /// No description provided for @privacyReadNotice.
  ///
  /// In tr, this message translates to:
  /// **'KVKK Aydınlatma Metni\'ni oku'**
  String get privacyReadNotice;

  /// No description provided for @privacyConsentToggle.
  ///
  /// In tr, this message translates to:
  /// **'Bilgilendirme e-postaları için açık rıza'**
  String get privacyConsentToggle;

  /// Gizlilik ekranı dipnotu (2026-11-27 güncellendi): uygulama konum toplamaz; kütüphane özelliği Google Haritalar’ı harici açar (library_map_screen.dart). Google’ın kendi veri işleme faaliyetleri hakkında taahhüt içermez.
  ///
  /// In tr, this message translates to:
  /// **'Eko Okur konum verini toplamaz ve sunucularımıza göndermez; “Yakınımdaki kütüphaneler” seçeneği Google Haritalar’ı harici olarak açar. Hesabını Profil > Hesabımı sil adımıyla kalıcı olarak silebilirsin.'**
  String get privacyFooter;

  /// No description provided for @themeSystem.
  ///
  /// In tr, this message translates to:
  /// **'Sistem'**
  String get themeSystem;

  /// No description provided for @themeLight.
  ///
  /// In tr, this message translates to:
  /// **'Açık'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In tr, this message translates to:
  /// **'Koyu'**
  String get themeDark;

  /// No description provided for @avatarUpdated.
  ///
  /// In tr, this message translates to:
  /// **'Avatarın güncellendi'**
  String get avatarUpdated;

  /// No description provided for @profileUpdated.
  ///
  /// In tr, this message translates to:
  /// **'Profil güncellendi'**
  String get profileUpdated;

  /// No description provided for @editProfileTitle.
  ///
  /// In tr, this message translates to:
  /// **'Profili Düzenle'**
  String get editProfileTitle;

  /// No description provided for @questsTitle.
  ///
  /// In tr, this message translates to:
  /// **'Görevler'**
  String get questsTitle;

  /// No description provided for @librariesTitle.
  ///
  /// In tr, this message translates to:
  /// **'Kütüphaneler'**
  String get librariesTitle;

  /// No description provided for @leaderboardTitle.
  ///
  /// In tr, this message translates to:
  /// **'Sıralama'**
  String get leaderboardTitle;

  /// No description provided for @homeTodayQuests.
  ///
  /// In tr, this message translates to:
  /// **'Bugünün görevleri'**
  String get homeTodayQuests;

  /// No description provided for @commonSeeAll.
  ///
  /// In tr, this message translates to:
  /// **'Tümü'**
  String get commonSeeAll;

  /// No description provided for @homeWeeklyLeaders.
  ///
  /// In tr, this message translates to:
  /// **'Bu haftanın liderleri'**
  String get homeWeeklyLeaders;

  /// No description provided for @homeXpBalance.
  ///
  /// In tr, this message translates to:
  /// **'XP bakiyen'**
  String get homeXpBalance;

  /// No description provided for @homeStreakDays.
  ///
  /// In tr, this message translates to:
  /// **'{count} gün seri'**
  String homeStreakDays(int count);

  /// No description provided for @homeStartStreak.
  ///
  /// In tr, this message translates to:
  /// **'Seri başlat'**
  String get homeStartStreak;

  /// No description provided for @homeTotalEarned.
  ///
  /// In tr, this message translates to:
  /// **'Toplam kazanılan {xp} XP · Günün ilk girişi +5 XP'**
  String homeTotalEarned(String xp);

  /// No description provided for @homeExploreRewards.
  ///
  /// In tr, this message translates to:
  /// **'Ödülleri keşfet'**
  String get homeExploreRewards;

  /// No description provided for @homeWeeklyEmptyTitle.
  ///
  /// In tr, this message translates to:
  /// **'Bu hafta henüz kimse XP kazanmadı'**
  String get homeWeeklyEmptyTitle;

  /// No description provided for @homeWeeklyEmptySubtitle.
  ///
  /// In tr, this message translates to:
  /// **'İlk sen ol!'**
  String get homeWeeklyEmptySubtitle;

  /// No description provided for @booksTitle.
  ///
  /// In tr, this message translates to:
  /// **'Kitaplarım'**
  String get booksTitle;

  /// Kitap ekleme butonu ve ekleme ekranı başlığı.
  ///
  /// In tr, this message translates to:
  /// **'Bitirdiğim Kitap'**
  String get booksFinishedBook;

  /// No description provided for @booksXpInfo.
  ///
  /// In tr, this message translates to:
  /// **'30–99 sayfa 20 XP · 100–199 sayfa 40 XP · 200+ sayfa 60 XP. Günlük kitap XP sınırı 100. {minPages} sayfadan kısa kitaplar görev ve rozetlere sayılmaz.'**
  String booksXpInfo(int minPages);

  /// No description provided for @booksLibrarySection.
  ///
  /// In tr, this message translates to:
  /// **'Kütüphanem'**
  String get booksLibrarySection;

  /// No description provided for @booksCount.
  ///
  /// In tr, this message translates to:
  /// **'{count} kitap'**
  String booksCount(int count);

  /// No description provided for @booksEmptyTitle.
  ///
  /// In tr, this message translates to:
  /// **'Henüz kitap eklemedin'**
  String get booksEmptyTitle;

  /// No description provided for @booksEmptySubtitle.
  ///
  /// In tr, this message translates to:
  /// **'Bitirdiğin bir kitabı ekleyerek XP kazanmaya başla.'**
  String get booksEmptySubtitle;

  /// No description provided for @booksAddFirst.
  ///
  /// In tr, this message translates to:
  /// **'İlk kitabını ekle'**
  String get booksAddFirst;

  /// No description provided for @booksStatTotal.
  ///
  /// In tr, this message translates to:
  /// **'Toplam kitap'**
  String get booksStatTotal;

  /// No description provided for @booksStatEligible.
  ///
  /// In tr, this message translates to:
  /// **'Uygun kitap'**
  String get booksStatEligible;

  /// No description provided for @booksDeleteTitle.
  ///
  /// In tr, this message translates to:
  /// **'Kitabı sil'**
  String get booksDeleteTitle;

  /// No description provided for @commonDelete.
  ///
  /// In tr, this message translates to:
  /// **'Sil'**
  String get commonDelete;

  /// No description provided for @booksDeleted.
  ///
  /// In tr, this message translates to:
  /// **'Kitap silindi.'**
  String get booksDeleted;

  /// author = kullanıcının girdiği yazar adı (çevrilmez).
  ///
  /// In tr, this message translates to:
  /// **'{author} · {pages} sayfa'**
  String booksAuthorPages(String author, int pages);

  /// No description provided for @commonEdit.
  ///
  /// In tr, this message translates to:
  /// **'Düzenle'**
  String get commonEdit;

  /// No description provided for @booksDuplicatePill.
  ///
  /// In tr, this message translates to:
  /// **'Daha önce eklenmiş · XP yok'**
  String get booksDuplicatePill;

  /// No description provided for @booksActionsTooltip.
  ///
  /// In tr, this message translates to:
  /// **'Kitap işlemleri'**
  String get booksActionsTooltip;

  /// No description provided for @bookUpdated.
  ///
  /// In tr, this message translates to:
  /// **'Kitap güncellendi. XP durumun değişmedi.'**
  String get bookUpdated;

  /// No description provided for @bookEditTitle.
  ///
  /// In tr, this message translates to:
  /// **'Kitabı Düzenle'**
  String get bookEditTitle;

  /// No description provided for @bookEditNote.
  ///
  /// In tr, this message translates to:
  /// **'Düzenleme XP kazandırmaz; daha önce kazandığın XP korunur.'**
  String get bookEditNote;

  /// No description provided for @bookAddNote.
  ///
  /// In tr, this message translates to:
  /// **'Yalnızca bitirdiğin kitapları ekle. Kitabın yönetici onayından sonra listene işlenir ve XP kazandırır.'**
  String get bookAddNote;

  /// No description provided for @bookTitleLabel.
  ///
  /// In tr, this message translates to:
  /// **'Kitap adı'**
  String get bookTitleLabel;

  /// No description provided for @bookAuthorLabel.
  ///
  /// In tr, this message translates to:
  /// **'Yazar adı'**
  String get bookAuthorLabel;

  /// No description provided for @bookPagesLabel.
  ///
  /// In tr, this message translates to:
  /// **'Toplam sayfa sayısı'**
  String get bookPagesLabel;

  /// No description provided for @bookPagesEditHelper.
  ///
  /// In tr, this message translates to:
  /// **'Sayfa sayısını değiştirmek XP\'yi etkilemez'**
  String get bookPagesEditHelper;

  /// No description provided for @bookPagesXpHelper.
  ///
  /// In tr, this message translates to:
  /// **'Onaylanırsa en fazla {xp} XP kazandırır'**
  String bookPagesXpHelper(int xp);

  /// No description provided for @bookPagesValidationLabel.
  ///
  /// In tr, this message translates to:
  /// **'Sayfa sayısı'**
  String get bookPagesValidationLabel;

  /// No description provided for @bookReviewLabel.
  ///
  /// In tr, this message translates to:
  /// **'Değerlendirmen'**
  String get bookReviewLabel;

  /// No description provided for @bookReviewMinHelper.
  ///
  /// In tr, this message translates to:
  /// **'En az {min} karakter ({left} kaldı)'**
  String bookReviewMinHelper(int min, int left);

  /// No description provided for @bookReviewGreat.
  ///
  /// In tr, this message translates to:
  /// **'Harika!'**
  String get bookReviewGreat;

  /// No description provided for @bookReviewValidationLabel.
  ///
  /// In tr, this message translates to:
  /// **'Değerlendirme'**
  String get bookReviewValidationLabel;

  /// No description provided for @bookSaveChanges.
  ///
  /// In tr, this message translates to:
  /// **'Değişiklikleri Kaydet'**
  String get bookSaveChanges;

  /// No description provided for @bookAddButton.
  ///
  /// In tr, this message translates to:
  /// **'Kitabı Ekle'**
  String get bookAddButton;

  /// No description provided for @ecoScreenTitle.
  ///
  /// In tr, this message translates to:
  /// **'Çevre Etkim'**
  String get ecoScreenTitle;

  /// No description provided for @ecoTabToday.
  ///
  /// In tr, this message translates to:
  /// **'Bugün'**
  String get ecoTabToday;

  /// No description provided for @ecoTabHistory.
  ///
  /// In tr, this message translates to:
  /// **'Geçmiş'**
  String get ecoTabHistory;

  /// No description provided for @ecoLogSection.
  ///
  /// In tr, this message translates to:
  /// **'Faaliyet kaydet'**
  String get ecoLogSection;

  /// No description provided for @ecoLogSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'Her türden günde bir kez · bugün {done}/{total} tamamlandı'**
  String ecoLogSubtitle(int done, int total);

  /// No description provided for @ecoDailyCapNote.
  ///
  /// In tr, this message translates to:
  /// **'Günlük çevre XP sınırı 100. Kaydettiğin faaliyetleri gerçekten yapmış olman beklenir.'**
  String get ecoDailyCapNote;

  /// No description provided for @ecoEstimatedContribution.
  ///
  /// In tr, this message translates to:
  /// **'Tahmini katkın'**
  String get ecoEstimatedContribution;

  /// No description provided for @ecoCo2Saved.
  ///
  /// In tr, this message translates to:
  /// **'CO₂e tasarruf'**
  String get ecoCo2Saved;

  /// Sayının altında görünen etiket (sayı ayrı gösterilir).
  ///
  /// In tr, this message translates to:
  /// **'çevre faaliyeti'**
  String get ecoActivitiesMetric;

  /// No description provided for @ecoHowCalculated.
  ///
  /// In tr, this message translates to:
  /// **'Nasıl hesaplanıyor?'**
  String get ecoHowCalculated;

  /// No description provided for @ecoMethodTitle.
  ///
  /// In tr, this message translates to:
  /// **'Hesaplama yöntemi'**
  String get ecoMethodTitle;

  /// Katsayılar ve kaynak Firestore config/emissionFactors'tan gelir (değerler çevrilmez).
  ///
  /// In tr, this message translates to:
  /// **'Tasarruf = (ortalama araba emisyonu − seçilen ulaşımın emisyonu) × mesafe.\n\nKullanılan katsayılar (kg CO₂e / km): araba {car}, otobüs {bus}, metro {metro}, tramvay {tram}, yürüyüş/bisiklet 0.\n\nKaynak: {source}\n\nBu değerler gerçek ölçüm değil, ortalama katsayılara dayalı TAHMİNLERDİR. Geri dönüşüm, su ve elektrik tasarrufu için güvenilir bir kişisel tahmin üretilemediğinden karbon değeri gösterilmez.'**
  String ecoMethodBody(
      String car, String bus, String metro, String tram, String source);

  /// No description provided for @commonOk.
  ///
  /// In tr, this message translates to:
  /// **'Tamam'**
  String get commonOk;

  /// No description provided for @ecoDoneToday.
  ///
  /// In tr, this message translates to:
  /// **'Bugün yapıldı'**
  String get ecoDoneToday;

  /// No description provided for @ecoLogResultWithCo2.
  ///
  /// In tr, this message translates to:
  /// **'+{xp} XP · tahmini {co2} kg CO₂e tasarruf'**
  String ecoLogResultWithCo2(int xp, String co2);

  /// No description provided for @ecoDistance.
  ///
  /// In tr, this message translates to:
  /// **'Mesafe'**
  String get ecoDistance;

  /// No description provided for @ecoTransitType.
  ///
  /// In tr, this message translates to:
  /// **'Toplu taşıma türü'**
  String get ecoTransitType;

  /// No description provided for @ecoConfirmQuestion.
  ///
  /// In tr, this message translates to:
  /// **'Bu faaliyeti bugün gerçekten yaptığını onaylıyor musun?'**
  String get ecoConfirmQuestion;

  /// No description provided for @ecoSaveWithXp.
  ///
  /// In tr, this message translates to:
  /// **'Kaydet · +{xp} XP'**
  String ecoSaveWithXp(int xp);

  /// No description provided for @ecoHistoryEmptyTitle.
  ///
  /// In tr, this message translates to:
  /// **'Henüz faaliyet kaydetmedin'**
  String get ecoHistoryEmptyTitle;

  /// No description provided for @ecoHistoryEmptySubtitle.
  ///
  /// In tr, this message translates to:
  /// **'Bugün sekmesinden ilk çevre faaliyetini kaydedebilirsin.'**
  String get ecoHistoryEmptySubtitle;

  /// No description provided for @questsIntro.
  ///
  /// In tr, this message translates to:
  /// **'Görevler otomatik takip edilir. Günlük görevler gece yarısı, haftalık görevler pazartesi gece yarısı (Türkiye saati) yenilenir. Görev XP\'leri günlük kategori sınırlarından bağımsızdır.'**
  String get questsIntro;

  /// No description provided for @questsDaily.
  ///
  /// In tr, this message translates to:
  /// **'Günlük'**
  String get questsDaily;

  /// No description provided for @questsWeekly.
  ///
  /// In tr, this message translates to:
  /// **'Haftalık'**
  String get questsWeekly;

  /// No description provided for @questsDailyCaps.
  ///
  /// In tr, this message translates to:
  /// **'Bugünkü XP Sınırların'**
  String get questsDailyCaps;

  /// No description provided for @capEco.
  ///
  /// In tr, this message translates to:
  /// **'Çevre'**
  String get capEco;

  /// No description provided for @capQuiz.
  ///
  /// In tr, this message translates to:
  /// **'Yarışma'**
  String get capQuiz;

  /// Günlük XP sınırı satırı (tekil; alt menüdeki "Games" ile karışmasın).
  ///
  /// In tr, this message translates to:
  /// **'Oyun'**
  String get capGame;

  /// No description provided for @badgesCollection.
  ///
  /// In tr, this message translates to:
  /// **'Rozet koleksiyonun'**
  String get badgesCollection;

  /// No description provided for @badgesIntro.
  ///
  /// In tr, this message translates to:
  /// **'Rozetler XP vermez; geçerli etkinliklerin, günlük XP sınırın dolsa bile ilerlemeye sayılır. Kazandığın rozeti paylaşım kartıyla paylaşabilirsin.'**
  String get badgesIntro;

  /// No description provided for @badgeEarned.
  ///
  /// In tr, this message translates to:
  /// **'Kazanıldı'**
  String get badgeEarned;

  /// No description provided for @commonShare.
  ///
  /// In tr, this message translates to:
  /// **'Paylaş'**
  String get commonShare;

  /// No description provided for @badgeProgressLabel.
  ///
  /// In tr, this message translates to:
  /// **'İlerleme'**
  String get badgeProgressLabel;

  /// No description provided for @badgeLockedHint.
  ///
  /// In tr, this message translates to:
  /// **'Bu rozeti kazandığında burada paylaşım kartın hazırlanacak.'**
  String get badgeLockedHint;

  /// No description provided for @badgeShareCardTitle.
  ///
  /// In tr, this message translates to:
  /// **'Paylaşım kartın'**
  String get badgeShareCardTitle;

  /// No description provided for @shareOrSavePng.
  ///
  /// In tr, this message translates to:
  /// **'Paylaş veya PNG kaydet'**
  String get shareOrSavePng;

  /// No description provided for @badgeNoDateNote.
  ///
  /// In tr, this message translates to:
  /// **'Bu rozet, kazanılma tarihi kaydı eklenmeden önce kazanıldığı için kartta tarih gösterilmez.'**
  String get badgeNoDateNote;

  /// Google Maps'e gönderilen arama sorgusu (kullanıcıya görünmez ama dile göre olmalı).
  ///
  /// In tr, this message translates to:
  /// **'kütüphaneler yakınımda'**
  String get libraryMapsQuery;

  /// No description provided for @libraryMapsOpenError.
  ///
  /// In tr, this message translates to:
  /// **'Google Maps açılamadı.'**
  String get libraryMapsOpenError;

  /// No description provided for @libraryNearbyTitle.
  ///
  /// In tr, this message translates to:
  /// **'Yakınımdaki kütüphaneler'**
  String get libraryNearbyTitle;

  /// No description provided for @libraryNearbySubtitle.
  ///
  /// In tr, this message translates to:
  /// **'Bulunduğun bölgedeki kütüphaneleri Google Maps üzerinden keşfet.'**
  String get libraryNearbySubtitle;

  /// No description provided for @libraryFindButton.
  ///
  /// In tr, this message translates to:
  /// **'Google Maps\'te Kütüphaneleri Bul'**
  String get libraryFindButton;

  /// No description provided for @libraryInfo.
  ///
  /// In tr, this message translates to:
  /// **'Google Maps açıldığında, yüklüyse harita uygulamasında, değilse tarayıcında yakındaki kütüphaneleri görürsün. Adresleri, çalışma saatlerini ve yol tarifini doğrudan Google Maps üzerinden inceleyebilirsin. Eko Okur bu arama için konum izni istemez ve hiçbir konum bilgisi kaydetmez.'**
  String get libraryInfo;

  /// No description provided for @marketTabRewards.
  ///
  /// In tr, this message translates to:
  /// **'Ödüller'**
  String get marketTabRewards;

  /// No description provided for @marketTabOrders.
  ///
  /// In tr, this message translates to:
  /// **'Siparişlerim'**
  String get marketTabOrders;

  /// No description provided for @marketVerifyEmailBanner.
  ///
  /// In tr, this message translates to:
  /// **'Ödül talep edebilmek için e-posta adresini doğrulamalısın (Profil sekmesi).'**
  String get marketVerifyEmailBanner;

  /// No description provided for @marketRewardsSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'Talep anında XP düşer; reddedilirse otomatik iade edilir.'**
  String get marketRewardsSubtitle;

  /// No description provided for @marketNoRewards.
  ///
  /// In tr, this message translates to:
  /// **'Şu anda aktif ödül yok'**
  String get marketNoRewards;

  /// No description provided for @marketSpendableBalance.
  ///
  /// In tr, this message translates to:
  /// **'Harcanabilir bakiye'**
  String get marketSpendableBalance;

  /// No description provided for @marketTotalEarned.
  ///
  /// In tr, this message translates to:
  /// **'Toplam kazanılan: {xp} XP · Harcamalar sıralamanı etkilemez'**
  String marketTotalEarned(String xp);

  /// No description provided for @marketRewardFallbackName.
  ///
  /// In tr, this message translates to:
  /// **'Ödül'**
  String get marketRewardFallbackName;

  /// No description provided for @marketRedeemConfirm.
  ///
  /// In tr, this message translates to:
  /// **'{xp} XP bakiyenden hemen düşülecek ve siparişin \"Beklemede\" olarak oluşturulacak. Talep reddedilirse XP otomatik iade edilir.'**
  String marketRedeemConfirm(String xp);

  /// No description provided for @marketBagDeliveryNote.
  ///
  /// In tr, this message translates to:
  /// **'Teslimat için hesabındaki e-posta adresinden seninle iletişime geçilecek.'**
  String get marketBagDeliveryNote;

  /// No description provided for @marketClaimButton.
  ///
  /// In tr, this message translates to:
  /// **'Talep Et'**
  String get marketClaimButton;

  /// No description provided for @marketOrderReceived.
  ///
  /// In tr, this message translates to:
  /// **'Siparişin alındı!'**
  String get marketOrderReceived;

  /// No description provided for @marketRemainingBalance.
  ///
  /// In tr, this message translates to:
  /// **'Kalan bakiye: {xp} XP.'**
  String marketRemainingBalance(String xp);

  /// No description provided for @marketTrackOrders.
  ///
  /// In tr, this message translates to:
  /// **'Durumunu \"Siparişlerim\"den takip edebilirsin.'**
  String get marketTrackOrders;

  /// Başarılı ödül talebinden sonra açılan bilgilendirme penceresinin başlığı (tüm ödül türleri).
  ///
  /// In tr, this message translates to:
  /// **'Talebin başarıyla alındı!'**
  String get marketClaimSuccessTitle;

  /// No description provided for @marketClaimSuccessBody.
  ///
  /// In tr, this message translates to:
  /// **'1-3 iş günü içerisinde e-posta yoluyla seninle iletişime geçeceğiz. Lütfen bu süre içerisinde e-posta kutunu ve spam klasörünü kontrol et.'**
  String get marketClaimSuccessBody;

  /// E-posta doğrulanmamışken ödül kartındaki (pasif) talep butonu.
  ///
  /// In tr, this message translates to:
  /// **'Önce e-postanı doğrula'**
  String get marketVerifyEmailFirst;

  /// No description provided for @marketOutOfStock.
  ///
  /// In tr, this message translates to:
  /// **'Stokta yok'**
  String get marketOutOfStock;

  /// No description provided for @marketStock.
  ///
  /// In tr, this message translates to:
  /// **'Stok: {count}'**
  String marketStock(String count);

  /// No description provided for @marketXpNeeded.
  ///
  /// In tr, this message translates to:
  /// **'{xp} XP daha kazanman gerekiyor'**
  String marketXpNeeded(String xp);

  /// No description provided for @marketNotEnoughXp.
  ///
  /// In tr, this message translates to:
  /// **'Yetersiz XP'**
  String get marketNotEnoughXp;

  /// No description provided for @marketNoOrdersTitle.
  ///
  /// In tr, this message translates to:
  /// **'Henüz siparişin yok'**
  String get marketNoOrdersTitle;

  /// No description provided for @marketNoOrdersSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'Ödüller sekmesinden XP\'lerinle bir ödül talep edebilirsin.'**
  String get marketNoOrdersSubtitle;

  /// Sipariş kartındaki durum rozeti (mevcut Türkçe "Beklemede" korunur; sabit listede "Bekliyor").
  ///
  /// In tr, this message translates to:
  /// **'Beklemede'**
  String get claimStatusAwaiting;

  /// No description provided for @claimRefunded.
  ///
  /// In tr, this message translates to:
  /// **'XP bakiyene iade edildi.'**
  String get claimRefunded;

  /// No description provided for @claimRejectedNote.
  ///
  /// In tr, this message translates to:
  /// **'Talep reddedildi.'**
  String get claimRejectedNote;

  /// No description provided for @claimUnderReview.
  ///
  /// In tr, this message translates to:
  /// **'Talebin yönetici tarafından inceleniyor.'**
  String get claimUnderReview;

  /// note = yöneticinin yazdığı serbest metin (çevrilmez).
  ///
  /// In tr, this message translates to:
  /// **'Yönetici notu: {note}'**
  String claimAdminNote(String note);

  /// No description provided for @claimShareMine.
  ///
  /// In tr, this message translates to:
  /// **'Talebimi paylaş'**
  String get claimShareMine;

  /// No description provided for @claimShareContribution.
  ///
  /// In tr, this message translates to:
  /// **'Katkımı paylaş'**
  String get claimShareContribution;

  /// No description provided for @gameArenaTitle.
  ///
  /// In tr, this message translates to:
  /// **'Oyun Alanı'**
  String get gameArenaTitle;

  /// No description provided for @quizTitle.
  ///
  /// In tr, this message translates to:
  /// **'Bilgi Yarışması'**
  String get quizTitle;

  /// No description provided for @gameWasteIntro.
  ///
  /// In tr, this message translates to:
  /// **'60 saniye boyunca düşen atıkları doğru geri dönüşüm kutusuna sürükle. Her doğru atık +5 puan. Puanların XP\'ye dönüşür (oyun başına en fazla 40 XP, günlük oyun XP sınırı 100).'**
  String get gameWasteIntro;

  /// No description provided for @gameStart.
  ///
  /// In tr, this message translates to:
  /// **'Oyunu Başlat'**
  String get gameStart;

  /// No description provided for @quizIntro.
  ///
  /// In tr, this message translates to:
  /// **'Her yarışma 10 soru. Doğru cevap +5 XP. Günlük yarışma XP sınırı 100. Bir yarışma tamamlamak günlük görevi de tamamlar (+10 XP).'**
  String get quizIntro;

  /// No description provided for @gameTooFast.
  ///
  /// In tr, this message translates to:
  /// **'Çok hızlı! ✋'**
  String get gameTooFast;

  /// No description provided for @gameWrongBin.
  ///
  /// In tr, this message translates to:
  /// **'{item} → yanlış kutu ❌'**
  String gameWrongBin(String item);

  /// No description provided for @gameLeaveTitle.
  ///
  /// In tr, this message translates to:
  /// **'Oyundan çık?'**
  String get gameLeaveTitle;

  /// No description provided for @gameLeaveBody.
  ///
  /// In tr, this message translates to:
  /// **'Oyun yarıda kalırsa puan ve XP kaydedilmez.'**
  String get gameLeaveBody;

  /// No description provided for @gameLeaveConfirm.
  ///
  /// In tr, this message translates to:
  /// **'Çık'**
  String get gameLeaveConfirm;

  /// No description provided for @commonPleaseWait.
  ///
  /// In tr, this message translates to:
  /// **'Lütfen bekle...'**
  String get commonPleaseWait;

  /// No description provided for @gameEnded.
  ///
  /// In tr, this message translates to:
  /// **'Oyun sonlandırıldı.'**
  String get gameEnded;

  /// No description provided for @commonGoBack.
  ///
  /// In tr, this message translates to:
  /// **'Geri Dön'**
  String get commonGoBack;

  /// Saniye birimi (oyun ve düello süresi).
  ///
  /// In tr, this message translates to:
  /// **'{value} sn'**
  String unitSeconds(String value);

  /// No description provided for @gameScore.
  ///
  /// In tr, this message translates to:
  /// **'Puan: {points}'**
  String gameScore(int points);

  /// No description provided for @gameDragHint.
  ///
  /// In tr, this message translates to:
  /// **'Atıkları doğru kutuya sürükle!'**
  String get gameDragHint;

  /// No description provided for @gameNotVerifiedTitle.
  ///
  /// In tr, this message translates to:
  /// **'Oyun doğrulanamadı'**
  String get gameNotVerifiedTitle;

  /// No description provided for @gameOverTitle.
  ///
  /// In tr, this message translates to:
  /// **'Oyun bitti!'**
  String get gameOverTitle;

  /// No description provided for @gameRejectedBody.
  ///
  /// In tr, this message translates to:
  /// **'Oyun verisi sunucu doğrulamasından geçemedi (süre veya hareket uyumsuzluğu). Bu oyundan XP verilmedi.'**
  String get gameRejectedBody;

  /// No description provided for @gameCorrectWaste.
  ///
  /// In tr, this message translates to:
  /// **'Doğru atık'**
  String get gameCorrectWaste;

  /// No description provided for @gameWrongWaste.
  ///
  /// In tr, this message translates to:
  /// **'Yanlış atık'**
  String get gameWrongWaste;

  /// No description provided for @gameScoreLabel.
  ///
  /// In tr, this message translates to:
  /// **'Oyun puanı'**
  String get gameScoreLabel;

  /// No description provided for @gameXpEarned.
  ///
  /// In tr, this message translates to:
  /// **'Kazanılan XP'**
  String get gameXpEarned;

  /// No description provided for @gameCapReached.
  ///
  /// In tr, this message translates to:
  /// **'Günlük oyun XP sınırına ulaştın; puanların rozet ilerlemene yine de sayıldı.'**
  String get gameCapReached;

  /// No description provided for @gamePlayAgain.
  ///
  /// In tr, this message translates to:
  /// **'Tekrar Oyna'**
  String get gamePlayAgain;

  /// No description provided for @gameBackToArena.
  ///
  /// In tr, this message translates to:
  /// **'Oyun Alanına Dön'**
  String get gameBackToArena;

  /// No description provided for @wasteItemPetBottle.
  ///
  /// In tr, this message translates to:
  /// **'Pet şişe'**
  String get wasteItemPetBottle;

  /// No description provided for @wasteItemCan.
  ///
  /// In tr, this message translates to:
  /// **'Metal kutu'**
  String get wasteItemCan;

  /// No description provided for @wasteItemYogurtCup.
  ///
  /// In tr, this message translates to:
  /// **'Yoğurt kabı'**
  String get wasteItemYogurtCup;

  /// No description provided for @wasteItemDetergent.
  ///
  /// In tr, this message translates to:
  /// **'Deterjan şişesi'**
  String get wasteItemDetergent;

  /// No description provided for @wasteItemNewspaper.
  ///
  /// In tr, this message translates to:
  /// **'Gazete'**
  String get wasteItemNewspaper;

  /// No description provided for @wasteItemCardboard.
  ///
  /// In tr, this message translates to:
  /// **'Karton kutu'**
  String get wasteItemCardboard;

  /// No description provided for @wasteItemNotebook.
  ///
  /// In tr, this message translates to:
  /// **'Defter'**
  String get wasteItemNotebook;

  /// No description provided for @wasteItemPaperBag.
  ///
  /// In tr, this message translates to:
  /// **'Kâğıt torba'**
  String get wasteItemPaperBag;

  /// No description provided for @wasteItemGlassBottle.
  ///
  /// In tr, this message translates to:
  /// **'Cam şişe'**
  String get wasteItemGlassBottle;

  /// No description provided for @wasteItemJar.
  ///
  /// In tr, this message translates to:
  /// **'Kavanoz'**
  String get wasteItemJar;

  /// No description provided for @wasteItemPerfume.
  ///
  /// In tr, this message translates to:
  /// **'Parfüm şişesi'**
  String get wasteItemPerfume;

  /// No description provided for @wasteItemApple.
  ///
  /// In tr, this message translates to:
  /// **'Elma kabuğu'**
  String get wasteItemApple;

  /// No description provided for @wasteItemBanana.
  ///
  /// In tr, this message translates to:
  /// **'Muz kabuğu'**
  String get wasteItemBanana;

  /// No description provided for @wasteItemLeaf.
  ///
  /// In tr, this message translates to:
  /// **'Kuru yaprak'**
  String get wasteItemLeaf;

  /// No description provided for @wasteItemEggShell.
  ///
  /// In tr, this message translates to:
  /// **'Yumurta kabuğu'**
  String get wasteItemEggShell;

  /// No description provided for @wasteItemBread.
  ///
  /// In tr, this message translates to:
  /// **'Bayat ekmek'**
  String get wasteItemBread;

  /// No description provided for @binPlastic.
  ///
  /// In tr, this message translates to:
  /// **'Plastik\nMetal'**
  String get binPlastic;

  /// No description provided for @binPaper.
  ///
  /// In tr, this message translates to:
  /// **'Kâğıt'**
  String get binPaper;

  /// No description provided for @binGlass.
  ///
  /// In tr, this message translates to:
  /// **'Cam'**
  String get binGlass;

  /// No description provided for @binOrganic.
  ///
  /// In tr, this message translates to:
  /// **'Organik'**
  String get binOrganic;

  /// No description provided for @quizExpired.
  ///
  /// In tr, this message translates to:
  /// **'Yarışma süresi (30 dk) doldu. Lütfen yeni bir yarışma başlat.'**
  String get quizExpired;

  /// No description provided for @quizStartFailed.
  ///
  /// In tr, this message translates to:
  /// **'Yarışma başlatılamadı'**
  String get quizStartFailed;

  /// No description provided for @quizQuestionProgress.
  ///
  /// In tr, this message translates to:
  /// **'Soru {current}/{total}'**
  String quizQuestionProgress(int current, int total);

  /// No description provided for @quizXpPerCorrect.
  ///
  /// In tr, this message translates to:
  /// **'+5 XP / doğru'**
  String get quizXpPerCorrect;

  /// No description provided for @commonBack.
  ///
  /// In tr, this message translates to:
  /// **'Geri'**
  String get commonBack;

  /// No description provided for @quizSubmitting.
  ///
  /// In tr, this message translates to:
  /// **'Gönderiliyor...'**
  String get quizSubmitting;

  /// No description provided for @quizFinish.
  ///
  /// In tr, this message translates to:
  /// **'Bitir'**
  String get quizFinish;

  /// No description provided for @quizNext.
  ///
  /// In tr, this message translates to:
  /// **'Sonraki'**
  String get quizNext;

  /// No description provided for @quizCorrectCount.
  ///
  /// In tr, this message translates to:
  /// **'{correct}/{total} doğru'**
  String quizCorrectCount(String correct, String total);

  /// No description provided for @quizCapReached.
  ///
  /// In tr, this message translates to:
  /// **'Günlük yarışma XP sınırına ulaştın.'**
  String get quizCapReached;

  /// No description provided for @quizAnswerKey.
  ///
  /// In tr, this message translates to:
  /// **'Cevap Anahtarı'**
  String get quizAnswerKey;

  /// No description provided for @quizCorrectAnswer.
  ///
  /// In tr, this message translates to:
  /// **'Doğru cevap: {answer}'**
  String quizCorrectAnswer(String answer);

  /// No description provided for @quizYourAnswer.
  ///
  /// In tr, this message translates to:
  /// **'Senin cevabın: {answer}'**
  String quizYourAnswer(String answer);

  /// No description provided for @quizNew.
  ///
  /// In tr, this message translates to:
  /// **'Yeni Yarışma'**
  String get quizNew;

  /// No description provided for @friendsTabMine.
  ///
  /// In tr, this message translates to:
  /// **'Arkadaşlarım'**
  String get friendsTabMine;

  /// No description provided for @friendsTabRequests.
  ///
  /// In tr, this message translates to:
  /// **'İstekler'**
  String get friendsTabRequests;

  /// No description provided for @friendsTabRequestsCount.
  ///
  /// In tr, this message translates to:
  /// **'İstekler ({count})'**
  String friendsTabRequestsCount(int count);

  /// No description provided for @friendsTabSearch.
  ///
  /// In tr, this message translates to:
  /// **'Ara'**
  String get friendsTabSearch;

  /// No description provided for @friendsTabDuels.
  ///
  /// In tr, this message translates to:
  /// **'Düellolar'**
  String get friendsTabDuels;

  /// No description provided for @friendsEmptyTitle.
  ///
  /// In tr, this message translates to:
  /// **'Henüz arkadaşın yok'**
  String get friendsEmptyTitle;

  /// No description provided for @friendsEmptySubtitle.
  ///
  /// In tr, this message translates to:
  /// **'\"Ara\" sekmesinden kullanıcı adıyla arkadaş ekle.'**
  String get friendsEmptySubtitle;

  /// No description provided for @friendRemoveTitle.
  ///
  /// In tr, this message translates to:
  /// **'Arkadaşlıktan çıkar'**
  String get friendRemoveTitle;

  /// No description provided for @friendRemoveBody.
  ///
  /// In tr, this message translates to:
  /// **'@{username} arkadaş listenden çıkarılsın mı?'**
  String friendRemoveBody(String username);

  /// No description provided for @friendRemoveConfirm.
  ///
  /// In tr, this message translates to:
  /// **'Çıkar'**
  String get friendRemoveConfirm;

  /// No description provided for @friendRemoved.
  ///
  /// In tr, this message translates to:
  /// **'Arkadaşlıktan çıkarıldı'**
  String get friendRemoved;

  /// No description provided for @friendsIncoming.
  ///
  /// In tr, this message translates to:
  /// **'Gelen istekler'**
  String get friendsIncoming;

  /// No description provided for @friendsNoPending.
  ///
  /// In tr, this message translates to:
  /// **'Bekleyen istek yok.'**
  String get friendsNoPending;

  /// No description provided for @friendReject.
  ///
  /// In tr, this message translates to:
  /// **'Reddet'**
  String get friendReject;

  /// No description provided for @friendAccept.
  ///
  /// In tr, this message translates to:
  /// **'Kabul et'**
  String get friendAccept;

  /// No description provided for @friendRequestRejected.
  ///
  /// In tr, this message translates to:
  /// **'İstek reddedildi'**
  String get friendRequestRejected;

  /// No description provided for @friendNowFriends.
  ///
  /// In tr, this message translates to:
  /// **'Artık arkadaşsınız! 🎉'**
  String get friendNowFriends;

  /// No description provided for @friendsOutgoing.
  ///
  /// In tr, this message translates to:
  /// **'Gönderdiğim istekler'**
  String get friendsOutgoing;

  /// No description provided for @friendOutgoingPending.
  ///
  /// In tr, this message translates to:
  /// **'@{username} · bekliyor'**
  String friendOutgoingPending(String username);

  /// No description provided for @friendRequestWithdrawn.
  ///
  /// In tr, this message translates to:
  /// **'İstek geri çekildi'**
  String get friendRequestWithdrawn;

  /// No description provided for @friendWithdraw.
  ///
  /// In tr, this message translates to:
  /// **'Geri çek'**
  String get friendWithdraw;

  /// No description provided for @friendSearchLabel.
  ///
  /// In tr, this message translates to:
  /// **'Kullanıcı adı ara'**
  String get friendSearchLabel;

  /// No description provided for @friendRequestSent.
  ///
  /// In tr, this message translates to:
  /// **'İstek gönderildi'**
  String get friendRequestSent;

  /// No description provided for @friendAdd.
  ///
  /// In tr, this message translates to:
  /// **'Ekle'**
  String get friendAdd;

  /// No description provided for @friendNotFound.
  ///
  /// In tr, this message translates to:
  /// **'Kullanıcı bulunamadı'**
  String get friendNotFound;

  /// No description provided for @leaderboardScreenTitle.
  ///
  /// In tr, this message translates to:
  /// **'Liderlik Tablosu'**
  String get leaderboardScreenTitle;

  /// No description provided for @leaderYouSuffix.
  ///
  /// In tr, this message translates to:
  /// **'{name} (sen)'**
  String leaderYouSuffix(String name);

  /// No description provided for @leaderShareTooltip.
  ///
  /// In tr, this message translates to:
  /// **'Dereceni paylaş'**
  String get leaderShareTooltip;

  /// No description provided for @leaderShareNotTop3.
  ///
  /// In tr, this message translates to:
  /// **'Sıralama güncellendi: şu an {rank}. sıradasın. Paylaşım kartı yalnızca ilk 3 için oluşturulur.'**
  String leaderShareNotTop3(int rank);

  /// No description provided for @leaderShareVerifyFailed.
  ///
  /// In tr, this message translates to:
  /// **'Güncel sıran şu an doğrulanamadı. Lütfen biraz sonra tekrar dene.'**
  String get leaderShareVerifyFailed;

  /// Liderlik kapsamı (arkadaşlar değil, tüm kullanıcılar).
  ///
  /// In tr, this message translates to:
  /// **'Genel'**
  String get leaderScopeEveryone;

  /// No description provided for @leaderAllTime.
  ///
  /// In tr, this message translates to:
  /// **'Tüm Zamanlar'**
  String get leaderAllTime;

  /// No description provided for @leaderWeeklyNote.
  ///
  /// In tr, this message translates to:
  /// **'Bu hafta ({week}) kazanılan XP. Pazartesi gece yarısı sıfırlanır.'**
  String leaderWeeklyNote(String week);

  /// No description provided for @leaderAllTimeNote.
  ///
  /// In tr, this message translates to:
  /// **'Toplam kazanılan XP. Market harcamaları sıralamayı etkilemez.'**
  String get leaderAllTimeNote;

  /// No description provided for @leaderEmpty.
  ///
  /// In tr, this message translates to:
  /// **'Henüz sıralama yok'**
  String get leaderEmpty;

  /// No description provided for @leaderFriendsEmptySubtitle.
  ///
  /// In tr, this message translates to:
  /// **'Arkadaşlar ekranından kullanıcı adıyla arkadaş ekleyebilirsin.'**
  String get leaderFriendsEmptySubtitle;

  /// No description provided for @duelFilterActive.
  ///
  /// In tr, this message translates to:
  /// **'Aktif'**
  String get duelFilterActive;

  /// No description provided for @duelFilterCompleted.
  ///
  /// In tr, this message translates to:
  /// **'Tamamlanan'**
  String get duelFilterCompleted;

  /// No description provided for @duelFilterCancelled.
  ///
  /// In tr, this message translates to:
  /// **'İptal Edilen'**
  String get duelFilterCancelled;

  /// No description provided for @duelFilterExpired.
  ///
  /// In tr, this message translates to:
  /// **'Süresi Dolan'**
  String get duelFilterExpired;

  /// No description provided for @duelStatWins.
  ///
  /// In tr, this message translates to:
  /// **'Galibiyet'**
  String get duelStatWins;

  /// No description provided for @duelStatLosses.
  ///
  /// In tr, this message translates to:
  /// **'Mağlubiyet'**
  String get duelStatLosses;

  /// No description provided for @duelStatDraws.
  ///
  /// In tr, this message translates to:
  /// **'Beraberlik'**
  String get duelStatDraws;

  /// No description provided for @duelStartNew.
  ///
  /// In tr, this message translates to:
  /// **'Yeni Düello Başlat'**
  String get duelStartNew;

  /// No description provided for @duelEmptyActiveTitle.
  ///
  /// In tr, this message translates to:
  /// **'Henüz aktif düellon yok'**
  String get duelEmptyActiveTitle;

  /// No description provided for @duelEmptyActiveSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'Bir arkadaşını bilgi yarışmasına davet et.'**
  String get duelEmptyActiveSubtitle;

  /// No description provided for @duelEmptyCompleted.
  ///
  /// In tr, this message translates to:
  /// **'Tamamlanan düello yok'**
  String get duelEmptyCompleted;

  /// No description provided for @duelEmptyCancelled.
  ///
  /// In tr, this message translates to:
  /// **'İptal Edilen düello yok'**
  String get duelEmptyCancelled;

  /// No description provided for @duelEmptyExpired.
  ///
  /// In tr, this message translates to:
  /// **'Süresi Dolan düello yok'**
  String get duelEmptyExpired;

  /// No description provided for @duelYouWon.
  ///
  /// In tr, this message translates to:
  /// **'Kazandın'**
  String get duelYouWon;

  /// No description provided for @duelYouLost.
  ///
  /// In tr, this message translates to:
  /// **'Kaybettin'**
  String get duelYouLost;

  /// No description provided for @duelDraw.
  ///
  /// In tr, this message translates to:
  /// **'Berabere'**
  String get duelDraw;

  /// No description provided for @duelExpired.
  ///
  /// In tr, this message translates to:
  /// **'Süresi doldu'**
  String get duelExpired;

  /// No description provided for @duelWaitingOpponent.
  ///
  /// In tr, this message translates to:
  /// **'Rakip bekleniyor'**
  String get duelWaitingOpponent;

  /// No description provided for @duelInProgress.
  ///
  /// In tr, this message translates to:
  /// **'Devam ediyor'**
  String get duelInProgress;

  /// No description provided for @duelAwaitingReply.
  ///
  /// In tr, this message translates to:
  /// **'Yanıt bekleniyor'**
  String get duelAwaitingReply;

  /// No description provided for @duelYourTurn.
  ///
  /// In tr, this message translates to:
  /// **'Seni bekliyor'**
  String get duelYourTurn;

  /// No description provided for @duelCancelAction.
  ///
  /// In tr, this message translates to:
  /// **'İptal et'**
  String get duelCancelAction;

  /// No description provided for @duelCancelTitle.
  ///
  /// In tr, this message translates to:
  /// **'Düelloyu iptal et'**
  String get duelCancelTitle;

  /// No description provided for @duelCancelBody.
  ///
  /// In tr, this message translates to:
  /// **'Bu düello daveti geri çekilsin mi?'**
  String get duelCancelBody;

  /// No description provided for @duelCancelled.
  ///
  /// In tr, this message translates to:
  /// **'Düello iptal edildi'**
  String get duelCancelled;

  /// No description provided for @duelCannotCancel.
  ///
  /// In tr, this message translates to:
  /// **'Rakip artık başladığı için iptal edilemiyor'**
  String get duelCannotCancel;

  /// No description provided for @duelSyncing.
  ///
  /// In tr, this message translates to:
  /// **'İlerleme senkronize ediliyor...'**
  String get duelSyncing;

  /// No description provided for @duelTitle.
  ///
  /// In tr, this message translates to:
  /// **'Düello'**
  String get duelTitle;

  /// No description provided for @duelOpenFailed.
  ///
  /// In tr, this message translates to:
  /// **'Düello açılamadı'**
  String get duelOpenFailed;

  /// No description provided for @duelLateJoinWarning.
  ///
  /// In tr, this message translates to:
  /// **'Düellonun 24 saatlik süresi dolmak üzere: normal 150 sn yerine sadece {seconds} sn\'n var.'**
  String duelLateJoinWarning(int seconds);

  /// No description provided for @duelRetry.
  ///
  /// In tr, this message translates to:
  /// **'Tekrar Dene'**
  String get duelRetry;

  /// No description provided for @duelOpponentFallback.
  ///
  /// In tr, this message translates to:
  /// **'Rakip'**
  String get duelOpponentFallback;

  /// Hesabını silmiş düello rakibinin adı yerine gösterilir (kart: opponentDeleted).
  ///
  /// In tr, this message translates to:
  /// **'Silinmiş kullanıcı'**
  String get deletedUserName;

  /// No description provided for @duelExpiredTitle.
  ///
  /// In tr, this message translates to:
  /// **'Düellonun 24 saatlik süresi doldu'**
  String get duelExpiredTitle;

  /// No description provided for @duelExpiredSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'Bu düello sonuçlanmadı; istatistiklerine eklenmedi.'**
  String get duelExpiredSubtitle;

  /// No description provided for @duelMyScoreCorrect.
  ///
  /// In tr, this message translates to:
  /// **'{score}/10 doğru'**
  String duelMyScoreCorrect(int score);

  /// No description provided for @duelWaitingResult.
  ///
  /// In tr, this message translates to:
  /// **'{name} tamamlayınca sonuç burada görünecek.'**
  String duelWaitingResult(String name);

  /// No description provided for @duelContinueTitle.
  ///
  /// In tr, this message translates to:
  /// **'Düelloya devam et'**
  String get duelContinueTitle;

  /// No description provided for @duelStartTitle.
  ///
  /// In tr, this message translates to:
  /// **'Düelloyu başlat'**
  String get duelStartTitle;

  /// No description provided for @duelContinueButton.
  ///
  /// In tr, this message translates to:
  /// **'Devam Et'**
  String get duelContinueButton;

  /// No description provided for @duelResultWin.
  ///
  /// In tr, this message translates to:
  /// **'Kazandın! 🎉'**
  String get duelResultWin;

  /// No description provided for @duelYouLabel.
  ///
  /// In tr, this message translates to:
  /// **'Sen'**
  String get duelYouLabel;

  /// No description provided for @duelNewTitle.
  ///
  /// In tr, this message translates to:
  /// **'Yeni Düello'**
  String get duelNewTitle;

  /// No description provided for @duelPickFriend.
  ///
  /// In tr, this message translates to:
  /// **'Arkadaş seç'**
  String get duelPickFriend;

  /// No description provided for @duelNoFriendsTitle.
  ///
  /// In tr, this message translates to:
  /// **'Düello göndermek için önce bir arkadaşın olmalı'**
  String get duelNoFriendsTitle;

  /// No description provided for @duelNoFriendsSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'Arkadaşlarım sekmesinden kullanıcı adıyla arkadaş ekle.'**
  String get duelNoFriendsSubtitle;

  /// No description provided for @duelPickCategory.
  ///
  /// In tr, this message translates to:
  /// **'Kategori seç'**
  String get duelPickCategory;

  /// No description provided for @duelPickCategorySubtitle.
  ///
  /// In tr, this message translates to:
  /// **'İkiniz de aynı 10 soruyu çözeceksiniz.'**
  String get duelPickCategorySubtitle;

  /// No description provided for @duelSend.
  ///
  /// In tr, this message translates to:
  /// **'Düello Gönder'**
  String get duelSend;

  /// No description provided for @duelSendTo.
  ///
  /// In tr, this message translates to:
  /// **'{name}\'e Düello Gönder'**
  String duelSendTo(String name);

  /// No description provided for @shareEyebrowNewBadge.
  ///
  /// In tr, this message translates to:
  /// **'YENİ ROZET'**
  String get shareEyebrowNewBadge;

  /// No description provided for @shareBadgeHeadline.
  ///
  /// In tr, this message translates to:
  /// **'{badge} rozetini kazandım!'**
  String shareBadgeHeadline(String badge);

  /// No description provided for @shareBadgeMsgBookworm.
  ///
  /// In tr, this message translates to:
  /// **'On uygun kitabı bitirdim. Her sayfa yeni bir dünya, her kitap yeni bir adım.'**
  String get shareBadgeMsgBookworm;

  /// No description provided for @shareBadgeMsgNatureFriend.
  ///
  /// In tr, this message translates to:
  /// **'Yirmi çevre faaliyetiyle doğa için küçük ama gerçek adımlar attım.'**
  String get shareBadgeMsgNatureFriend;

  /// No description provided for @shareBadgeMsgQuizMaster.
  ///
  /// In tr, this message translates to:
  /// **'Bilgi yarışmalarında yüz doğru cevaba ulaştım.'**
  String get shareBadgeMsgQuizMaster;

  /// No description provided for @shareBadgeMsgRecycleHero.
  ///
  /// In tr, this message translates to:
  /// **'Atık Avcısı\'nda 500 puana ulaşıp atıkları doğru ayrıştırdım.'**
  String get shareBadgeMsgRecycleHero;

  /// No description provided for @shareBadgeMsgSteadyReader.
  ///
  /// In tr, this message translates to:
  /// **'Yedi gün üst üste okuma alışkanlığımı sürdürdüm.'**
  String get shareBadgeMsgSteadyReader;

  /// No description provided for @shareBadgeText.
  ///
  /// In tr, this message translates to:
  /// **'Eko Okur\'da \"{badge}\" rozetini kazandım! {emoji} #EkoOkur'**
  String shareBadgeText(String badge, String emoji);

  /// No description provided for @shareRewardStatusPending.
  ///
  /// In tr, this message translates to:
  /// **'Ödül talebimi oluşturdum'**
  String get shareRewardStatusPending;

  /// No description provided for @shareRewardPendingTree.
  ///
  /// In tr, this message translates to:
  /// **'Doğaya bir fidan kazandırmak için ilk adımı attım!'**
  String get shareRewardPendingTree;

  /// No description provided for @shareRewardPendingBag.
  ///
  /// In tr, this message translates to:
  /// **'Plastiğe hayır demek için ilk adımı attım!'**
  String get shareRewardPendingBag;

  /// No description provided for @shareRewardPendingPet.
  ///
  /// In tr, this message translates to:
  /// **'Sokak dostlarımız için ilk adımı attım!'**
  String get shareRewardPendingPet;

  /// No description provided for @shareRewardPendingOther.
  ///
  /// In tr, this message translates to:
  /// **'Çevre için ilk adımı attım!'**
  String get shareRewardPendingOther;

  /// No description provided for @shareRewardMessagePending.
  ///
  /// In tr, this message translates to:
  /// **'Okuyarak ve çevre faaliyetleriyle kazandığım XP ile \"{reward}\" ödülü için talep oluşturdum. Talebim değerlendiriliyor.'**
  String shareRewardMessagePending(String reward);

  /// No description provided for @shareRewardStatusCompleted.
  ///
  /// In tr, this message translates to:
  /// **'Ödüle katkı sağladım'**
  String get shareRewardStatusCompleted;

  /// No description provided for @shareRewardCompletedTree.
  ///
  /// In tr, this message translates to:
  /// **'Bir fidanın toprakla buluşmasına katkı sağladım!'**
  String get shareRewardCompletedTree;

  /// No description provided for @shareRewardCompletedBag.
  ///
  /// In tr, this message translates to:
  /// **'Plastik yerine bez çantayı seçtim!'**
  String get shareRewardCompletedBag;

  /// No description provided for @shareRewardCompletedPet.
  ///
  /// In tr, this message translates to:
  /// **'Sokak dostlarımızın mamasına katkı sağladım!'**
  String get shareRewardCompletedPet;

  /// No description provided for @shareRewardCompletedOther.
  ///
  /// In tr, this message translates to:
  /// **'Bir iyilik ödülüne katkı sağladım!'**
  String get shareRewardCompletedOther;

  /// No description provided for @shareRewardMessageCompleted.
  ///
  /// In tr, this message translates to:
  /// **'Eko Okur\'da kazandığım XP ile \"{reward}\" ödülüne katkı sağladım. Okumak doğaya da iyi geliyor.'**
  String shareRewardMessageCompleted(String reward);

  /// No description provided for @shareEyebrowRewardClaim.
  ///
  /// In tr, this message translates to:
  /// **'ÖDÜL TALEBİ'**
  String get shareEyebrowRewardClaim;

  /// No description provided for @shareEyebrowContribution.
  ///
  /// In tr, this message translates to:
  /// **'KATKI'**
  String get shareEyebrowContribution;

  /// No description provided for @shareRewardTextPending.
  ///
  /// In tr, this message translates to:
  /// **'{headline} \"{reward}\" için ödül talebimi oluşturdum. #EkoOkur'**
  String shareRewardTextPending(String headline, String reward);

  /// No description provided for @shareLeaderHeadline1.
  ///
  /// In tr, this message translates to:
  /// **'Liderlik tablosunda zirvedeyim!'**
  String get shareLeaderHeadline1;

  /// No description provided for @shareLeaderHeadline2.
  ///
  /// In tr, this message translates to:
  /// **'Liderlik tablosunda 2. sıradayım!'**
  String get shareLeaderHeadline2;

  /// No description provided for @shareLeaderHeadline3.
  ///
  /// In tr, this message translates to:
  /// **'Liderlik tablosunda 3. sıradayım!'**
  String get shareLeaderHeadline3;

  /// No description provided for @shareLeaderMessage.
  ///
  /// In tr, this message translates to:
  /// **'Eko Okur\'da {period} {scope} sıralamasında {xp} XP ile {rank}. sıradayım. Okumak ve doğaya iyi gelmek bir arada!'**
  String shareLeaderMessage(String period, String scope, String xp, int rank);

  /// No description provided for @shareLeaderStatus.
  ///
  /// In tr, this message translates to:
  /// **'{rank}. SIRA'**
  String shareLeaderStatus(int rank);

  /// No description provided for @shareLeaderText.
  ///
  /// In tr, this message translates to:
  /// **'{headline} Eko Okur {period} {scope} sıralamasında {rank}. sıradayım! #EkoOkur'**
  String shareLeaderText(
      String headline, String period, String scope, int rank);

  /// No description provided for @shareSheetTitle.
  ///
  /// In tr, this message translates to:
  /// **'Paylaşım kartı'**
  String get shareSheetTitle;

  /// No description provided for @shareSheetHintWeb.
  ///
  /// In tr, this message translates to:
  /// **'Tarayıcın destekliyorsa paylaşım menüsü açılır; desteklemiyorsa görsel indirilir.'**
  String get shareSheetHintWeb;

  /// No description provided for @shareSheetHintDevice.
  ///
  /// In tr, this message translates to:
  /// **'Görsel cihazında oluşturulur. Instagram, WhatsApp ve diğer uygulamalarla paylaşabilirsin.'**
  String get shareSheetHintDevice;

  /// No description provided for @shareSavePng.
  ///
  /// In tr, this message translates to:
  /// **'PNG Kaydet'**
  String get shareSavePng;

  /// No description provided for @shareDone.
  ///
  /// In tr, this message translates to:
  /// **'Paylaşıldı. Teşekkürler!'**
  String get shareDone;

  /// No description provided for @shareUnsupportedDownloaded.
  ///
  /// In tr, this message translates to:
  /// **'Paylaşım desteklenmiyor; görsel indirildi.'**
  String get shareUnsupportedDownloaded;

  /// No description provided for @shareImageFailed.
  ///
  /// In tr, this message translates to:
  /// **'Görsel hazırlanamadı.'**
  String get shareImageFailed;

  /// No description provided for @shareGalleryPermissionDenied.
  ///
  /// In tr, this message translates to:
  /// **'Galeriye kaydetme izni verilmedi. Ayarlardan izin verebilirsin.'**
  String get shareGalleryPermissionDenied;

  /// No description provided for @shareSavedToGallery.
  ///
  /// In tr, this message translates to:
  /// **'Görsel galerine kaydedildi.'**
  String get shareSavedToGallery;

  /// Paylaşım kartı galeriye kaydedilemediğinde (veya web'de indirilemediğinde). Teknik ayrıntı İÇERMEZ.
  ///
  /// In tr, this message translates to:
  /// **'Görsel kaydedilemedi. Lütfen tekrar deneyin.'**
  String get shareSaveFailed;

  /// No description provided for @sharePngDownloaded.
  ///
  /// In tr, this message translates to:
  /// **'PNG indirildi ({fileName}).'**
  String sharePngDownloaded(String fileName);

  /// Sunucu hata sebebi: unauthenticated
  ///
  /// In tr, this message translates to:
  /// **'Bu işlem için giriş yapmalısın.'**
  String get srvErrUnauthenticated;

  /// Sunucu hata sebebi: closedTestOnly (kapalı test; hesapta tester yetkisi yok)
  ///
  /// In tr, this message translates to:
  /// **'Eko Okur şu anda kapalı testte. Bu hesap test katılımcısı olarak tanımlanmamış.'**
  String get srvErrClosedTestOnly;

  /// Firebase Auth'ta herkese açık kayıt kapalıyken (admin-restricted-operation / operation-not-allowed)
  ///
  /// In tr, this message translates to:
  /// **'Yeni hesap kaydı şu anda kapalı. Eko Okur kapalı testte.'**
  String get authErrorSignupClosed;

  /// Sunucu hata sebebi: invalidRequest
  ///
  /// In tr, this message translates to:
  /// **'Geçersiz istek.'**
  String get srvErrInvalidRequest;

  /// Sunucu hata sebebi: invalidRequestId
  ///
  /// In tr, this message translates to:
  /// **'Geçersiz istek kimliği.'**
  String get srvErrInvalidRequestId;

  /// Sunucu hata sebebi: requestIdConflict
  ///
  /// In tr, this message translates to:
  /// **'Bu istek kimliği başka bir işlem için zaten kullanılmış. Lütfen tekrar deneyin.'**
  String get srvErrRequestIdConflict;

  /// Sunucu hata sebebi: fieldRequired
  ///
  /// In tr, this message translates to:
  /// **'{field} gerekli.'**
  String srvErrFieldRequired(String field);

  /// Sunucu hata sebebi: fieldTooShort
  ///
  /// In tr, this message translates to:
  /// **'{field} en az {min} karakter olmalı.'**
  String srvErrFieldTooShort(String field, int min);

  /// Sunucu hata sebebi: fieldTooLong
  ///
  /// In tr, this message translates to:
  /// **'{field} en fazla {max} karakter olabilir.'**
  String srvErrFieldTooLong(String field, int max);

  /// Sunucu hata sebebi: fieldNotInteger
  ///
  /// In tr, this message translates to:
  /// **'{field} tam sayı olmalı.'**
  String srvErrFieldNotInteger(String field);

  /// Sunucu hata sebebi: fieldNotNumber
  ///
  /// In tr, this message translates to:
  /// **'{field} sayı olmalı.'**
  String srvErrFieldNotNumber(String field);

  /// Sunucu hata sebebi: fieldOutOfRange
  ///
  /// In tr, this message translates to:
  /// **'{field} {min}–{max} arasında olmalı.'**
  String srvErrFieldOutOfRange(String field, int min, int max);

  /// Sunucu hata sebebi: fieldInvalid
  ///
  /// In tr, this message translates to:
  /// **'{field} geçersiz.'**
  String srvErrFieldInvalid(String field);

  /// Sunucu hata sebebi: usernameFormat
  ///
  /// In tr, this message translates to:
  /// **'Kullanıcı adı 3–20 karakter; yalnızca küçük harf, rakam ve _ içerebilir.'**
  String get srvErrUsernameFormat;

  /// Sunucu hata sebebi: invalidAvatar
  ///
  /// In tr, this message translates to:
  /// **'Geçersiz avatar.'**
  String get srvErrInvalidAvatar;

  /// Sunucu hata sebebi: consentRequired
  ///
  /// In tr, this message translates to:
  /// **'KVKK aydınlatma metnini okuduğunu onaylamalısın.'**
  String get srvErrConsentRequired;

  /// Sunucu hata sebebi: termsRequired
  ///
  /// In tr, this message translates to:
  /// **'Devam etmek için kullanım koşullarını kabul etmelisin.'**
  String get srvErrTermsRequired;

  /// Sunucu hata sebebi: legalVersionOutdated
  ///
  /// In tr, this message translates to:
  /// **'Hukuki metinler güncellendi. Lütfen uygulamayı yenileyip güncel metinleri okuyarak tekrar dene.'**
  String get srvErrLegalVersionOutdated;

  /// Sunucu hata sebebi: invalidUserRole
  ///
  /// In tr, this message translates to:
  /// **'Geçersiz kullanıcı rolü.'**
  String get srvErrInvalidUserRole;

  /// Sunucu hata sebebi: profileExists
  ///
  /// In tr, this message translates to:
  /// **'Profil zaten oluşturulmuş.'**
  String get srvErrProfileExists;

  /// Sunucu hata sebebi: usernameTaken
  ///
  /// In tr, this message translates to:
  /// **'Bu kullanıcı adı alınmış.'**
  String get srvErrUsernameTaken;

  /// Sunucu hata sebebi: profileNotFound
  ///
  /// In tr, this message translates to:
  /// **'Profil bulunamadı.'**
  String get srvErrProfileNotFound;

  /// Sunucu hata sebebi: profileIncomplete
  ///
  /// In tr, this message translates to:
  /// **'Profil bulunamadı. Lütfen kaydı tamamla.'**
  String get srvErrProfileIncomplete;

  /// Sunucu hata sebebi: reauthRequired
  ///
  /// In tr, this message translates to:
  /// **'Güvenlik için şifreni yeniden girip tekrar dene.'**
  String get srvErrReauthRequired;

  /// Sunucu hata sebebi: insufficientXp
  ///
  /// In tr, this message translates to:
  /// **'Yetersiz XP bakiyesi.'**
  String get srvErrInsufficientXp;

  /// Sunucu hata sebebi: dailyBookLimit
  ///
  /// In tr, this message translates to:
  /// **'Bir günde en fazla {limit} kitap ekleyebilirsin.'**
  String srvErrDailyBookLimit(int limit);

  /// Sunucu hata sebebi: invalidBookId
  ///
  /// In tr, this message translates to:
  /// **'Geçersiz kitap kimliği.'**
  String get srvErrInvalidBookId;

  /// Sunucu hata sebebi: bookNotFound
  ///
  /// In tr, this message translates to:
  /// **'Kitap bulunamadı.'**
  String get srvErrBookNotFound;

  /// Sunucu hata sebebi: ecoAlreadyLoggedToday
  ///
  /// In tr, this message translates to:
  /// **'Bu faaliyeti bugün zaten kaydettin. Yarın tekrar kaydedebilirsin.'**
  String get srvErrEcoAlreadyLoggedToday;

  /// Sunucu hata sebebi: friendUserNotFound
  ///
  /// In tr, this message translates to:
  /// **'Bu kullanıcı adıyla bir kullanıcı bulunamadı.'**
  String get srvErrFriendUserNotFound;

  /// Sunucu hata sebebi: friendSelf
  ///
  /// In tr, this message translates to:
  /// **'Kendine arkadaşlık isteği gönderemezsin.'**
  String get srvErrFriendSelf;

  /// Sunucu hata sebebi: friendAlready
  ///
  /// In tr, this message translates to:
  /// **'Zaten arkadaşsınız.'**
  String get srvErrFriendAlready;

  /// Sunucu hata sebebi: friendRequestAlreadySent
  ///
  /// In tr, this message translates to:
  /// **'Bu kullanıcıya zaten istek gönderdin.'**
  String get srvErrFriendRequestAlreadySent;

  /// Sunucu hata sebebi: friendTooManyPending
  ///
  /// In tr, this message translates to:
  /// **'Çok fazla bekleyen isteğin var.'**
  String get srvErrFriendTooManyPending;

  /// Sunucu hata sebebi: friendRequestNotFound
  ///
  /// In tr, this message translates to:
  /// **'İstek bulunamadı.'**
  String get srvErrFriendRequestNotFound;

  /// Sunucu hata sebebi: friendCannotRespond
  ///
  /// In tr, this message translates to:
  /// **'Bu isteği yanıtlayamazsın.'**
  String get srvErrFriendCannotRespond;

  /// Sunucu hata sebebi: friendRequestAnswered
  ///
  /// In tr, this message translates to:
  /// **'İstek zaten yanıtlanmış.'**
  String get srvErrFriendRequestAnswered;

  /// Sunucu hata sebebi: friendLimitReached
  ///
  /// In tr, this message translates to:
  /// **'Arkadaş sınırına ulaştın.'**
  String get srvErrFriendLimitReached;

  /// Sunucu hata sebebi: duelNotFound
  ///
  /// In tr, this message translates to:
  /// **'Düello bulunamadı.'**
  String get srvErrDuelNotFound;

  /// Sunucu hata sebebi: duelSelf
  ///
  /// In tr, this message translates to:
  /// **'Kendine düello gönderemezsin.'**
  String get srvErrDuelSelf;

  /// Sunucu hata sebebi: duelFriendsOnly
  ///
  /// In tr, this message translates to:
  /// **'Sadece arkadaşlarına düello gönderebilirsin.'**
  String get srvErrDuelFriendsOnly;

  /// Sunucu hata sebebi: duelNotEnoughQuestions
  ///
  /// In tr, this message translates to:
  /// **'Bu kategoride düello için henüz yeterli soru yok. Lütfen daha sonra tekrar dene.'**
  String get srvErrDuelNotEnoughQuestions;

  /// Sunucu hata sebebi: duelAlreadyOpen
  ///
  /// In tr, this message translates to:
  /// **'Bu arkadaşınla açık bir düellon zaten var.'**
  String get srvErrDuelAlreadyOpen;

  /// Sunucu hata sebebi: duelNotYours
  ///
  /// In tr, this message translates to:
  /// **'Bu düello sana ait değil.'**
  String get srvErrDuelNotYours;

  /// Sunucu hata sebebi: quizNotEnoughQuestions
  ///
  /// In tr, this message translates to:
  /// **'Bu kategoride henüz yeterli soru yok. Lütfen daha sonra tekrar dene.'**
  String get srvErrQuizNotEnoughQuestions;

  /// Sunucu hata sebebi: quizInvalidAnswers
  ///
  /// In tr, this message translates to:
  /// **'Cevap listesi geçersiz.'**
  String get srvErrQuizInvalidAnswers;

  /// Sunucu hata sebebi: quizSessionNotFound
  ///
  /// In tr, this message translates to:
  /// **'Yarışma oturumu bulunamadı.'**
  String get srvErrQuizSessionNotFound;

  /// Sunucu hata sebebi: quizSessionClosed
  ///
  /// In tr, this message translates to:
  /// **'Bu yarışma oturumu kapanmış.'**
  String get srvErrQuizSessionClosed;

  /// Sunucu hata sebebi: gameInvalidData
  ///
  /// In tr, this message translates to:
  /// **'Oyun verisi geçersiz.'**
  String get srvErrGameInvalidData;

  /// Sunucu hata sebebi: gameSessionNotFound
  ///
  /// In tr, this message translates to:
  /// **'Oyun oturumu bulunamadı.'**
  String get srvErrGameSessionNotFound;

  /// Sunucu hata sebebi: emailNotVerified
  ///
  /// In tr, this message translates to:
  /// **'Ödül talebi için önce e-posta adresini doğrulamalısın.'**
  String get srvErrEmailNotVerified;

  /// Sunucu hata sebebi: rewardUnavailable
  ///
  /// In tr, this message translates to:
  /// **'Bu ödül şu anda mevcut değil.'**
  String get srvErrRewardUnavailable;

  /// Sunucu hata sebebi: rewardInvalidPrice
  ///
  /// In tr, this message translates to:
  /// **'Ödül fiyatı geçersiz.'**
  String get srvErrRewardInvalidPrice;

  /// Sunucu hata sebebi: rewardOutOfStock
  ///
  /// In tr, this message translates to:
  /// **'Bu ödülün stoğu tükendi.'**
  String get srvErrRewardOutOfStock;

  /// Sunucu hata sebebi: accountTooNew
  ///
  /// In tr, this message translates to:
  /// **'Ödül talebi için hesabın en az {days} günlük olmalı.'**
  String srvErrAccountTooNew(int days);

  /// Sunucu hata sebebi: claimsPending
  ///
  /// In tr, this message translates to:
  /// **'Bekleyen talepler sonuçlanmadan yeni talep oluşturamazsın.'**
  String get srvErrClaimsPending;

  /// Sunucu hata sebebi: claimAlreadyPending
  ///
  /// In tr, this message translates to:
  /// **'Bu ödül için zaten bekleyen bir talebin var.'**
  String get srvErrClaimAlreadyPending;

  /// No description provided for @srvFieldConsent.
  ///
  /// In tr, this message translates to:
  /// **'Açık rıza'**
  String get srvFieldConsent;

  /// No description provided for @srvFieldFriend.
  ///
  /// In tr, this message translates to:
  /// **'Arkadaş'**
  String get srvFieldFriend;

  /// No description provided for @srvFieldNotification.
  ///
  /// In tr, this message translates to:
  /// **'Bildirim'**
  String get srvFieldNotification;

  /// No description provided for @srvFieldAnswer.
  ///
  /// In tr, this message translates to:
  /// **'Cevap'**
  String get srvFieldAnswer;

  /// No description provided for @srvFieldReview.
  ///
  /// In tr, this message translates to:
  /// **'Değerlendirme'**
  String get srvFieldReview;

  /// No description provided for @srvFieldStatus.
  ///
  /// In tr, this message translates to:
  /// **'Durum'**
  String get srvFieldStatus;

  /// No description provided for @srvFieldDuel.
  ///
  /// In tr, this message translates to:
  /// **'Düello'**
  String get srvFieldDuel;

  /// No description provided for @srvFieldAccessReason.
  ///
  /// In tr, this message translates to:
  /// **'Erişim gerekçesi'**
  String get srvFieldAccessReason;

  /// No description provided for @srvFieldActivityType.
  ///
  /// In tr, this message translates to:
  /// **'Faaliyet türü'**
  String get srvFieldActivityType;

  /// No description provided for @srvFieldDisplayName.
  ///
  /// In tr, this message translates to:
  /// **'Görünen ad'**
  String get srvFieldDisplayName;

  /// No description provided for @srvFieldProof.
  ///
  /// In tr, this message translates to:
  /// **'Kanıt'**
  String get srvFieldProof;

  /// No description provided for @srvFieldCategory.
  ///
  /// In tr, this message translates to:
  /// **'Kategori'**
  String get srvFieldCategory;

  /// No description provided for @srvFieldBookTitle.
  ///
  /// In tr, this message translates to:
  /// **'Kitap adı'**
  String get srvFieldBookTitle;

  /// No description provided for @srvFieldUser.
  ///
  /// In tr, this message translates to:
  /// **'Kullanıcı'**
  String get srvFieldUser;

  /// No description provided for @srvFieldUsername.
  ///
  /// In tr, this message translates to:
  /// **'Kullanıcı adı'**
  String get srvFieldUsername;

  /// No description provided for @srvFieldUserRole.
  ///
  /// In tr, this message translates to:
  /// **'Kullanıcı rolü'**
  String get srvFieldUserRole;

  /// No description provided for @srvFieldTextLanguage.
  ///
  /// In tr, this message translates to:
  /// **'Metin dili'**
  String get srvFieldTextLanguage;

  /// No description provided for @srvFieldDistanceKm.
  ///
  /// In tr, this message translates to:
  /// **'Mesafe (km)'**
  String get srvFieldDistanceKm;

  /// No description provided for @srvFieldNote.
  ///
  /// In tr, this message translates to:
  /// **'Not'**
  String get srvFieldNote;

  /// No description provided for @srvFieldRead.
  ///
  /// In tr, this message translates to:
  /// **'Okundu'**
  String get srvFieldRead;

  /// No description provided for @srvFieldSession.
  ///
  /// In tr, this message translates to:
  /// **'Oturum'**
  String get srvFieldSession;

  /// No description provided for @srvFieldPageSize.
  ///
  /// In tr, this message translates to:
  /// **'Sayfa boyutu'**
  String get srvFieldPageSize;

  /// No description provided for @srvFieldPageCount.
  ///
  /// In tr, this message translates to:
  /// **'Sayfa sayısı'**
  String get srvFieldPageCount;

  /// No description provided for @srvFieldQuestionIndex.
  ///
  /// In tr, this message translates to:
  /// **'Soru sırası'**
  String get srvFieldQuestionIndex;

  /// No description provided for @srvFieldClaim.
  ///
  /// In tr, this message translates to:
  /// **'Talep'**
  String get srvFieldClaim;

  /// No description provided for @srvFieldTransitMode.
  ///
  /// In tr, this message translates to:
  /// **'Toplu taşıma türü'**
  String get srvFieldTransitMode;

  /// No description provided for @srvFieldReply.
  ///
  /// In tr, this message translates to:
  /// **'Yanıt'**
  String get srvFieldReply;

  /// No description provided for @srvFieldAuthorName.
  ///
  /// In tr, this message translates to:
  /// **'Yazar adı'**
  String get srvFieldAuthorName;

  /// No description provided for @srvFieldPermission.
  ///
  /// In tr, this message translates to:
  /// **'Yetki'**
  String get srvFieldPermission;

  /// No description provided for @srvFieldReward.
  ///
  /// In tr, this message translates to:
  /// **'Ödül'**
  String get srvFieldReward;

  /// No description provided for @srvFieldRequest.
  ///
  /// In tr, this message translates to:
  /// **'İstek'**
  String get srvFieldRequest;

  /// Firestore/sunucu permission-denied (ham teknik metin yerine)
  ///
  /// In tr, this message translates to:
  /// **'Bu içerik veya işlem için yetkin yok.'**
  String get errorPermissionDenied;

  /// resource-exhausted (kota/oran sınırı)
  ///
  /// In tr, this message translates to:
  /// **'Şu anda çok fazla istek var. Biraz bekleyip tekrar dene.'**
  String get errorTooManyRequests;

  /// Liste/akış yüklenirken bilinmeyen hata (ErrorText genel mesajı)
  ///
  /// In tr, this message translates to:
  /// **'İçerik şu anda yüklenemedi. Lütfen daha sonra tekrar dene.'**
  String get errorLoadFailed;

  /// No description provided for @srvErrUsernameInappropriate.
  ///
  /// In tr, this message translates to:
  /// **'Bu kullanıcı adı uygun değil. Lütfen başka bir kullanıcı adı seç.'**
  String get srvErrUsernameInappropriate;

  /// No description provided for @srvErrDisplayNameInappropriate.
  ///
  /// In tr, this message translates to:
  /// **'Bu görünen ad uygun değil. Lütfen başka bir ad seç.'**
  String get srvErrDisplayNameInappropriate;

  /// No description provided for @srvErrSocialBlocked.
  ///
  /// In tr, this message translates to:
  /// **'Bu kullanıcıyla şu anda etkileşim kurulamıyor.'**
  String get srvErrSocialBlocked;

  /// No description provided for @srvErrBlockSelf.
  ///
  /// In tr, this message translates to:
  /// **'Kendini engelleyemezsin.'**
  String get srvErrBlockSelf;

  /// No description provided for @srvErrReportSelf.
  ///
  /// In tr, this message translates to:
  /// **'Kendini şikâyet edemezsin.'**
  String get srvErrReportSelf;

  /// No description provided for @srvErrReportLimit.
  ///
  /// In tr, this message translates to:
  /// **'Bugün çok fazla şikâyet gönderdin. Lütfen daha sonra tekrar dene.'**
  String get srvErrReportLimit;

  /// No description provided for @userActionsReport.
  ///
  /// In tr, this message translates to:
  /// **'Şikâyet et'**
  String get userActionsReport;

  /// No description provided for @userActionsBlock.
  ///
  /// In tr, this message translates to:
  /// **'Engelle'**
  String get userActionsBlock;

  /// No description provided for @userActionsUnblock.
  ///
  /// In tr, this message translates to:
  /// **'Engeli kaldır'**
  String get userActionsUnblock;

  /// No description provided for @reportTitle.
  ///
  /// In tr, this message translates to:
  /// **'Kullanıcıyı şikâyet et'**
  String get reportTitle;

  /// No description provided for @reportReasonInappropriateName.
  ///
  /// In tr, this message translates to:
  /// **'Uygunsuz kullanıcı adı veya görünen ad'**
  String get reportReasonInappropriateName;

  /// No description provided for @reportReasonHarassment.
  ///
  /// In tr, this message translates to:
  /// **'Rahatsız edici davranış'**
  String get reportReasonHarassment;

  /// No description provided for @reportReasonCheating.
  ///
  /// In tr, this message translates to:
  /// **'Hile veya kötüye kullanım'**
  String get reportReasonCheating;

  /// No description provided for @reportReasonOther.
  ///
  /// In tr, this message translates to:
  /// **'Diğer'**
  String get reportReasonOther;

  /// No description provided for @reportNoteLabel.
  ///
  /// In tr, this message translates to:
  /// **'Açıklama (isteğe bağlı)'**
  String get reportNoteLabel;

  /// No description provided for @reportPrivacyNote.
  ///
  /// In tr, this message translates to:
  /// **'Şikâyetin gizlidir; kimliğin şikâyet edilen kullanıcıyla paylaşılmaz.'**
  String get reportPrivacyNote;

  /// No description provided for @reportSend.
  ///
  /// In tr, this message translates to:
  /// **'Gönder'**
  String get reportSend;

  /// No description provided for @reportSent.
  ///
  /// In tr, this message translates to:
  /// **'Şikâyetin alındı. İnceleyeceğiz.'**
  String get reportSent;

  /// No description provided for @reportAlready.
  ///
  /// In tr, this message translates to:
  /// **'Bu kullanıcı için incelenmekte olan bir şikâyetin zaten var.'**
  String get reportAlready;

  /// No description provided for @blockConfirmTitle.
  ///
  /// In tr, this message translates to:
  /// **'{name} engellensin mi?'**
  String blockConfirmTitle(String name);

  /// No description provided for @blockConfirmBody.
  ///
  /// In tr, this message translates to:
  /// **'Arkadaşlığınız kaldırılır; bekleyen istekler ve başlamamış düello davetleri iptal edilir. Birbirinize arkadaşlık isteği veya düello daveti gönderemezsiniz. Başlamış düellolar normal şekilde sonuçlanır. Engeli Profil > Engellenen kullanıcılar bölümünden kaldırabilirsin.'**
  String get blockConfirmBody;

  /// No description provided for @blockDone.
  ///
  /// In tr, this message translates to:
  /// **'{name} engellendi.'**
  String blockDone(String name);

  /// No description provided for @unblockDone.
  ///
  /// In tr, this message translates to:
  /// **'Engel kaldırıldı.'**
  String get unblockDone;

  /// No description provided for @blockedUsersTitle.
  ///
  /// In tr, this message translates to:
  /// **'Engellenen kullanıcılar'**
  String get blockedUsersTitle;

  /// No description provided for @blockedUsersEmpty.
  ///
  /// In tr, this message translates to:
  /// **'Engellediğin kimse yok.'**
  String get blockedUsersEmpty;

  /// No description provided for @bookSubmitted.
  ///
  /// In tr, this message translates to:
  /// **'Kitabın yönetici onayına gönderildi. XP, onaylandıktan sonra kazanılır.'**
  String get bookSubmitted;

  /// No description provided for @bookSubmittedDuplicate.
  ///
  /// In tr, this message translates to:
  /// **'Kitabın onaya gönderildi. Bu kitabı daha önce eklediğin için onaylansa da XP kazandırmaz.'**
  String get bookSubmittedDuplicate;

  /// No description provided for @bookTextInvalid.
  ///
  /// In tr, this message translates to:
  /// **'{field} harf veya rakam içermeli.'**
  String bookTextInvalid(String field);

  /// No description provided for @booksStatusPending.
  ///
  /// In tr, this message translates to:
  /// **'Onay bekliyor'**
  String get booksStatusPending;

  /// No description provided for @booksStatusRejected.
  ///
  /// In tr, this message translates to:
  /// **'Reddedildi'**
  String get booksStatusRejected;

  /// No description provided for @booksStatusCancelled.
  ///
  /// In tr, this message translates to:
  /// **'İptal edildi'**
  String get booksStatusCancelled;

  /// No description provided for @booksPendingXp.
  ///
  /// In tr, this message translates to:
  /// **'XP onaydan sonra'**
  String get booksPendingXp;

  /// No description provided for @booksRejectReason.
  ///
  /// In tr, this message translates to:
  /// **'Ret gerekçesi: {reason}'**
  String booksRejectReason(String reason);

  /// No description provided for @booksCancelAction.
  ///
  /// In tr, this message translates to:
  /// **'Talebi iptal et'**
  String get booksCancelAction;

  /// No description provided for @booksCancelBody.
  ///
  /// In tr, this message translates to:
  /// **'\"{title}\" için onay talebin iptal edilecek. İstersen daha sonra yeniden gönderebilirsin.'**
  String booksCancelBody(String title);

  /// No description provided for @booksCancelled.
  ///
  /// In tr, this message translates to:
  /// **'Talep iptal edildi.'**
  String get booksCancelled;

  /// No description provided for @booksResubmitAction.
  ///
  /// In tr, this message translates to:
  /// **'Düzelt ve yeniden gönder'**
  String get booksResubmitAction;

  /// No description provided for @booksRemoveAction.
  ///
  /// In tr, this message translates to:
  /// **'Listeden kaldır'**
  String get booksRemoveAction;

  /// No description provided for @booksRemoved.
  ///
  /// In tr, this message translates to:
  /// **'Listeden kaldırıldı.'**
  String get booksRemoved;

  /// No description provided for @booksDeleteBodyXp.
  ///
  /// In tr, this message translates to:
  /// **'\"{title}\" listenden kaldırılacak ve bu kitaptan kazandığın {xp} XP geri alınacak (harcanabilir bakiyen: {balance} XP). Rozetlerin ve tamamlanmış görevlerin korunur. Bu kitabı yeniden eklersen tekrar XP kazanamazsın.'**
  String booksDeleteBodyXp(String title, int xp, int balance);

  /// No description provided for @booksDeleteBodyNoXp.
  ///
  /// In tr, this message translates to:
  /// **'\"{title}\" listenden kaldırılacak. Bu kitap XP kazandırmadığı için bakiyen değişmez.'**
  String booksDeleteBodyNoXp(String title);

  /// No description provided for @booksDeleteBlockedTitle.
  ///
  /// In tr, this message translates to:
  /// **'Kitap silinemiyor'**
  String get booksDeleteBlockedTitle;

  /// No description provided for @booksDeleteBlockedBody.
  ///
  /// In tr, this message translates to:
  /// **'Bu kitabı silmek için kitaptan kazandığın XP\'nin geri alınması gerekiyor, ancak harcanabilir bakiyen yetersiz.\nMevcut bakiye: {balance} XP\nGerekli XP: {required} XP\nEksik XP: {missing} XP'**
  String booksDeleteBlockedBody(int balance, int required, int missing);

  /// No description provided for @booksDeletedXp.
  ///
  /// In tr, this message translates to:
  /// **'Kitap silindi; {xp} XP geri alındı.'**
  String booksDeletedXp(int xp);

  /// No description provided for @booksDecisionsTitle.
  ///
  /// In tr, this message translates to:
  /// **'Kitap talebi sonuçları'**
  String get booksDecisionsTitle;

  /// No description provided for @booksDecisionApproved.
  ///
  /// In tr, this message translates to:
  /// **'\"{title}\" onaylandı · +{xp} XP'**
  String booksDecisionApproved(String title, int xp);

  /// No description provided for @booksDecisionRejected.
  ///
  /// In tr, this message translates to:
  /// **'\"{title}\" reddedildi: {reason}'**
  String booksDecisionRejected(String title, String reason);

  /// T-4 yönetici kitap silme bildirimi
  ///
  /// In tr, this message translates to:
  /// **'\"{title}\" bir yönetici tarafından {date} tarihinde silindi.'**
  String booksAdminDeleted(String title, String date);

  /// T-4 yönetici kitap silme bildirimi
  ///
  /// In tr, this message translates to:
  /// **'\"{title}\" bir yönetici tarafından silindi.'**
  String booksAdminDeletedNoDate(String title);

  /// T-4 yönetici kitap silme bildirimi
  ///
  /// In tr, this message translates to:
  /// **'Gerekçe: {reason}'**
  String booksAdminDeletedReason(String reason);

  /// T-4 yönetici kitap silme bildirimi
  ///
  /// In tr, this message translates to:
  /// **'Toplam XP\'nden {total} XP, harcanabilir XP\'nden {spendable} XP düşüldü.'**
  String booksAdminDeletedXp(int total, int spendable);

  /// T-4 yönetici kitap silme bildirimi
  ///
  /// In tr, this message translates to:
  /// **'XP\'n değişmedi.'**
  String get booksAdminDeletedNoXp;

  /// T-4 yönetici kitap silme bildirimi
  ///
  /// In tr, this message translates to:
  /// **'Bu işlemin hatalı olduğunu düşünüyorsan 30 gün içinde destek üzerinden itiraz edebilirsin.'**
  String get booksAdminDeletedAppeal;

  /// No description provided for @booksDecisionsDismiss.
  ///
  /// In tr, this message translates to:
  /// **'Anladım'**
  String get booksDecisionsDismiss;

  /// No description provided for @srvErrBookAlreadyPending.
  ///
  /// In tr, this message translates to:
  /// **'Bu kitap için zaten onay bekleyen bir talebin var.'**
  String get srvErrBookAlreadyPending;

  /// No description provided for @srvErrBookPendingReview.
  ///
  /// In tr, this message translates to:
  /// **'Bu kitap yönetici onayı bekliyor; bu işlem şimdilik yapılamaz.'**
  String get srvErrBookPendingReview;

  /// No description provided for @srvErrBookSubmissionClosed.
  ///
  /// In tr, this message translates to:
  /// **'Bu kitap talebi artık beklemede değil.'**
  String get srvErrBookSubmissionClosed;

  /// No description provided for @srvErrBookDeleteInsufficientXp.
  ///
  /// In tr, this message translates to:
  /// **'Bu kitabı silmek için yeterli XP bakiyen yok.'**
  String get srvErrBookDeleteInsufficientXp;

  /// No description provided for @srvErrTooManyStarts.
  ///
  /// In tr, this message translates to:
  /// **'Çok hızlı yeni oyun başlatıyorsun. Lütfen biraz bekleyip tekrar dene.'**
  String get srvErrTooManyStarts;

  /// No description provided for @srvErrBookAlreadyInList.
  ///
  /// In tr, this message translates to:
  /// **'Bu kitap zaten kitap listende bulunuyor.'**
  String get srvErrBookAlreadyInList;

  /// K4 zorunlu koşul kabulü (2026-12-03; etkin değil — koşullar yürürlüğe girince gösterilir)
  ///
  /// In tr, this message translates to:
  /// **'Kullanım koşulları güncellendi'**
  String get termsGateTitle;

  /// K4 zorunlu koşul kabulü (2026-12-03; etkin değil — koşullar yürürlüğe girince gösterilir)
  ///
  /// In tr, this message translates to:
  /// **'Uygulamayı kullanmaya devam etmek için yeni kullanım koşullarını okuyup kabul etmelisin. Kabul etmeden de hesabını silebilir, hukuki metinleri okuyabilir, destek ve itiraz için bize yazabilir ve açık rızanı geri çekebilirsin.'**
  String get termsGateBody;

  /// K4 zorunlu koşul kabulü (2026-12-03; etkin değil — koşullar yürürlüğe girince gösterilir)
  ///
  /// In tr, this message translates to:
  /// **'Şimdi değil'**
  String get termsGateNotNow;

  /// K4 zorunlu koşul kabulü (2026-12-03; etkin değil — koşullar yürürlüğe girince gösterilir)
  ///
  /// In tr, this message translates to:
  /// **'Temel haklar'**
  String get rightsTitle;

  /// K4 zorunlu koşul kabulü (2026-12-03; etkin değil — koşullar yürürlüğe girince gösterilir)
  ///
  /// In tr, this message translates to:
  /// **'Yeni kullanım koşullarını kabul etmeden uygulamanın normal özelliklerini kullanamazsın. Aşağıdaki işlemler her zaman açıktır.'**
  String get rightsIntro;

  /// K4 zorunlu koşul kabulü (2026-12-03; etkin değil — koşullar yürürlüğe girince gösterilir)
  ///
  /// In tr, this message translates to:
  /// **'Koşulları oku ve kabul et'**
  String get rightsAcceptTerms;

  /// K4 zorunlu koşul kabulü (2026-12-03; etkin değil — koşullar yürürlüğe girince gösterilir)
  ///
  /// In tr, this message translates to:
  /// **'Hukuki metinler, destek ve itiraz'**
  String get rightsLegalInfo;

  /// K4 zorunlu koşul kabulü (2026-12-03; etkin değil — koşullar yürürlüğe girince gösterilir)
  ///
  /// In tr, this message translates to:
  /// **'KVKK ve açık rıza (rızayı geri çek)'**
  String get rightsConsent;

  /// K4 zorunlu koşul kabulü (2026-12-03; etkin değil — koşullar yürürlüğe girince gösterilir)
  ///
  /// In tr, this message translates to:
  /// **'Kabulünün kaydedilmesi için internet bağlantısı gerekiyor. Metinleri çevrimdışı okuyabilirsin; bağlantın gelince tekrar dene.'**
  String get termsAcceptOffline;

  /// K4 zorunlu koşul kabulü (2026-12-03; etkin değil — koşullar yürürlüğe girince gösterilir)
  ///
  /// In tr, this message translates to:
  /// **'Uygulamanın bu sürümü güncel değil. Yeni koşulları kabul edebilmek için lütfen uygulamayı güncelle.'**
  String get termsAppOutdated;

  /// K4 zorunlu koşul kabulü (2026-12-03; etkin değil — koşullar yürürlüğe girince gösterilir)
  ///
  /// In tr, this message translates to:
  /// **'Kullanım koşullarının yeni sürümü ({version}) {date} tarihinde yürürlüğe girecek.'**
  String termsUpcomingNotice(String version, String date);

  /// Kitap reddi kategorisi (açıklama yoksa kullanıcıya gösterilir)
  ///
  /// In tr, this message translates to:
  /// **'Sahte veya gerçek olmayan kayıt'**
  String get bookRejectCodeFakeRecord;

  /// Kitap reddi kategorisi (açıklama yoksa kullanıcıya gösterilir)
  ///
  /// In tr, this message translates to:
  /// **'Yinelenen kayıt'**
  String get bookRejectCodeDuplicateRecord;

  /// Kitap reddi kategorisi (açıklama yoksa kullanıcıya gösterilir)
  ///
  /// In tr, this message translates to:
  /// **'Hatalı veya eksik kitap bilgisi'**
  String get bookRejectCodeInvalidInfo;

  /// Kitap reddi kategorisi (açıklama yoksa kullanıcıya gösterilir)
  ///
  /// In tr, this message translates to:
  /// **'Uygunsuz içerik'**
  String get bookRejectCodeInappropriateContent;

  /// Kitap reddi kategorisi (açıklama yoksa kullanıcıya gösterilir)
  ///
  /// In tr, this message translates to:
  /// **'Kurallara uygun bulunmadı'**
  String get bookRejectCodeOther;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'tr'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'tr':
      return AppLocalizationsTr();
  }

  throw FlutterError(
      'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}
