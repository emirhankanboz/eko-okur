// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Turkish (`tr`).
class AppLocalizationsTr extends AppLocalizations {
  AppLocalizationsTr([String locale = 'tr']) : super(locale);

  @override
  String get languagePickerTooltip => 'Dil seçimi';

  @override
  String languagePickerSemantics(String language) {
    return 'Dil: $language. Değiştirmek için dokun.';
  }

  @override
  String homeGreeting(String name) {
    return 'Hoş geldin, $name';
  }

  @override
  String get homeGreetingAnonymous => 'Hoş geldin';

  @override
  String get homeProfileSemantics => 'Profil';

  @override
  String get themeSwitchToLight => 'Açık temaya geç';

  @override
  String get themeSwitchToDark => 'Koyu temaya geç';

  @override
  String get authLoginSubtitle => 'Oku, doğayı koru, XP kazan.';

  @override
  String get authEmailLabel => 'E-posta';

  @override
  String get authPasswordLabel => 'Şifre';

  @override
  String get authPasswordRequired => 'Şifre gerekli';

  @override
  String get authRememberMe => 'Beni Hatırla';

  @override
  String get authForgotPassword => 'Şifremi unuttum';

  @override
  String get authLoginButton => 'Giriş Yap';

  @override
  String get authGoToRegister => 'Hesabın yok mu? Kayıt ol';

  @override
  String get registerTitle => 'Kayıt Ol';

  @override
  String get registerSubtitle =>
      'Kitap oku, doğa için adım at, ödülleri topla.';

  @override
  String get commonConfirm => 'Onayla';

  @override
  String get commonCancel => 'Vazgeç';

  @override
  String get commonSave => 'Kaydet';

  @override
  String get commonClose => 'Kapat';

  @override
  String commonXp(String xp) {
    return '$xp XP';
  }

  @override
  String rewardQuestCompleted(String xp) {
    return 'Görev tamamlandı: +$xp XP';
  }

  @override
  String rewardNewBadge(String title) {
    return 'Yeni rozet: $title 🏅';
  }

  @override
  String get errorNetwork =>
      'Bağlantı hatası. İnternet bağlantını kontrol edip tekrar dene.';

  @override
  String get errorServerUnreachable =>
      'Sunucuya ulaşılamadı. Lütfen tekrar dene.';

  @override
  String get errorSessionExpired =>
      'Oturumun sona ermiş. Lütfen yeniden giriş yap.';

  @override
  String get errorUnexpected => 'Beklenmeyen bir hata oluştu.';

  @override
  String get authErrorInvalidEmail => 'Geçersiz e-posta adresi.';

  @override
  String get authErrorUserDisabled => 'Bu hesap devre dışı bırakılmış.';

  @override
  String get authErrorWrongCredentials => 'E-posta veya şifre hatalı.';

  @override
  String get authErrorEmailInUse => 'Bu e-posta adresiyle zaten bir hesap var.';

  @override
  String get authErrorWeakPassword =>
      'Şifre çok zayıf. En az 8 karakter kullan; harf ve rakam içersin.';

  @override
  String get authErrorTooManyRequests =>
      'Çok fazla deneme yapıldı. Biraz bekleyip tekrar dene.';

  @override
  String get authErrorNoInternet => 'İnternet bağlantısı yok.';

  @override
  String get authErrorRecentLogin =>
      'Güvenlik için şifreni yeniden girmelisin.';

  @override
  String get authErrorGeneric => 'Kimlik doğrulama hatası.';

  @override
  String get validationEmailRequired => 'E-posta gerekli';

  @override
  String get validationEmailInvalid => 'Geçerli bir e-posta gir';

  @override
  String get validationPasswordTooShort => 'Şifre en az 8 karakter olmalı';

  @override
  String get validationPasswordLettersDigits => 'Şifre harf ve rakam içermeli';

  @override
  String get validationUsernameFormat =>
      '3–20 karakter; küçük harf, rakam ve _';

  @override
  String validationRequired(String label) {
    return '$label gerekli';
  }

  @override
  String validationMinLength(String label, int min) {
    return '$label en az $min karakter olmalı';
  }

  @override
  String validationMaxLength(String label, int max) {
    return '$label en fazla $max karakter olabilir';
  }

  @override
  String validationNotNumber(String label) {
    return '$label sayı olmalı';
  }

  @override
  String validationRange(String label, int min, int max) {
    return '$label $min–$max arasında olmalı';
  }

  @override
  String get questDailyOpen => 'Günün ilk açılışı';

  @override
  String get questDailyQuiz => 'Bir bilgi yarışması tamamla';

  @override
  String get questDailyEco => 'Bir çevre faaliyeti kaydet';

  @override
  String get questWeeklyBooks => 'İki uygun kitap bitir';

  @override
  String get questWeeklyActiveDays => 'Beş farklı gün uygulamayı kullan';

  @override
  String get questWeeklyEco => 'Üç çevre faaliyeti tamamla';

  @override
  String get ecoWalk => 'Araba yerine yürüyüş';

  @override
  String get ecoBike => 'Araba yerine bisiklet';

  @override
  String get ecoTransit => 'Araba yerine toplu taşıma';

  @override
  String get ecoRecycle => 'Geri dönüşüm';

  @override
  String get ecoWater => 'Su tasarrufu';

  @override
  String get ecoElectricity => 'Elektrik tasarrufu';

  @override
  String get ecoNoBag => 'Tek kullanımlık poşet kullanmama';

  @override
  String get transitBus => 'Otobüs';

  @override
  String get transitMetro => 'Metro';

  @override
  String get transitTram => 'Tramvay';

  @override
  String get quizCategoryEnvironment => 'Çevre ve Sürdürülebilirlik';

  @override
  String get quizCategoryLiterature => 'Kitaplar ve Edebiyat';

  @override
  String get quizCategoryGeneral => 'Genel Kültür';

  @override
  String get badgeBookwormTitle => 'Kitap Kurdu';

  @override
  String get badgeBookwormDescription => '10 uygun kitap bitir';

  @override
  String get badgeNatureFriendTitle => 'Doğa Dostu';

  @override
  String get badgeNatureFriendDescription => '20 çevre faaliyeti kaydet';

  @override
  String get badgeQuizMasterTitle => 'Bilgi Ustası';

  @override
  String get badgeQuizMasterDescription => '100 doğru cevap ver';

  @override
  String get badgeRecycleHeroTitle => 'Geri Dönüşüm Kahramanı';

  @override
  String get badgeRecycleHeroDescription => 'Atık Avcısı\'nda toplam 500 puan';

  @override
  String get badgeSteadyReaderTitle => 'İstikrarlı Okur';

  @override
  String get badgeSteadyReaderDescription => '7 günlük giriş serisi';

  @override
  String get claimStatusPending => 'Bekliyor';

  @override
  String get claimStatusCompleted => 'Tamamlandı';

  @override
  String get claimStatusRejected => 'Reddedildi';

  @override
  String get claimStatusCancelled => 'İptal edildi';

  @override
  String get roleBookworm => 'Kitap Kurdu';

  @override
  String get roleStudent => 'Öğrenci';

  @override
  String get roleNature => 'Doğa Dostu';

  @override
  String get roleGeneral => 'Genel Kullanıcı';

  @override
  String get profileUsernameLabel => 'Kullanıcı adı';

  @override
  String get profileUsernameHelper => 'Arkadaşların seni bu adla bulur';

  @override
  String get profileDisplayNameLabel => 'Görünen ad';

  @override
  String get consentKvkkCheckbox =>
      'KVKK Aydınlatma Metni\'ni okudum (zorunlu)';

  @override
  String get consentTermsCheckbox =>
      'Kullanım koşullarını okudum ve kabul ediyorum (zorunlu)';

  @override
  String get legalTermsTitle => 'Kullanım Koşulları';

  @override
  String get registerTermsRequired =>
      'Devam etmek için kullanım koşullarını kabul etmelisin.';

  @override
  String get consentReadText => 'Metni oku';

  @override
  String get legalNoticeTitle => 'Aydınlatma Metni';

  @override
  String get consentExplicitCheckbox =>
      'Bilgilendirme e-postaları için açık rıza veriyorum (isteğe bağlı)';

  @override
  String get legalConsentTitle => 'Açık Rıza Metni';

  @override
  String get avatarChoiceTitle => 'Avatarını Seç';

  @override
  String get avatarChoiceOptional => 'İsteğe bağlı · dokunup bir avatar seç';

  @override
  String get avatarChoiceTapToChange => 'Değiştirmek için dokun';

  @override
  String get avatarPickerSubtitle =>
      'Seni temsil edecek bir avatar seç. İstersen bu adımı atlayabilirsin.';

  @override
  String get registerKvkkRequired =>
      'Devam etmek için aydınlatma metnini okuduğunu onaylamalısın.';

  @override
  String get registerPasswordRepeat => 'Şifre (tekrar)';

  @override
  String get registerPasswordMismatch => 'Şifreler eşleşmiyor';

  @override
  String get authShowPassword => 'Şifreyi göster';

  @override
  String get authHidePassword => 'Şifreyi gizle';

  @override
  String get profileRoleLabel => 'Kullanıcı rolü';

  @override
  String get profileRoleHelper => 'Bu seçim yönetici yetkisi vermez.';

  @override
  String get registerCreateAccount => 'Hesap Oluştur';

  @override
  String get completeProfileKvkkRequired =>
      'Aydınlatma metnini okuduğunu onaylamalısın.';

  @override
  String get completeProfileTitle => 'Profilini Tamamla';

  @override
  String get commonSignOutShort => 'Çıkış';

  @override
  String get completeProfileIntro =>
      'Eko Okur\'u kullanmaya başlamak için bir kullanıcı adı seç.';

  @override
  String get completeProfileStart => 'Başla';

  @override
  String get forgotPasswordSent =>
      'Bu adrese kayıtlı bir hesap varsa şifre sıfırlama bağlantısı gönderildi.';

  @override
  String get forgotPasswordTitle => 'Şifre Sıfırlama';

  @override
  String get forgotPasswordIntro =>
      'Hesabına kayıtlı e-posta adresini gir. Sana şifreni sıfırlaman için bir bağlantı göndereceğiz.';

  @override
  String get forgotPasswordSend => 'Bağlantı Gönder';

  @override
  String get navHome => 'Ana Sayfa';

  @override
  String get navBooks => 'Kitaplar';

  @override
  String get navGame => 'Oyun';

  @override
  String get navMarket => 'Market';

  @override
  String get profileTitle => 'Profil';

  @override
  String get profileEditTooltip => 'Profili düzenle';

  @override
  String get profileTotalXp => 'Toplam XP';

  @override
  String get profileBestStreak => 'En iyi seri';

  @override
  String commonDaysCount(int count) {
    return '$count gün';
  }

  @override
  String get profileBooksStat => 'Kitap';

  @override
  String get profileSectionAccount => 'Hesabım';

  @override
  String get badgesTitle => 'Rozetler';

  @override
  String profileBadgesSubtitle(int earned, int total) {
    return '$earned/$total kazanıldı · paylaş';
  }

  @override
  String get friendsTitle => 'Arkadaşlar';

  @override
  String get profilePendingRequest => 'Bekleyen istek var';

  @override
  String get ledgerTitle => 'XP Hareketleri';

  @override
  String get profileSectionAppearance => 'Görünüm';

  @override
  String get profileSectionPrivacy => 'Gizlilik ve Güvenlik';

  @override
  String get privacyTitle => 'KVKK ve Açık Rıza';

  @override
  String get profileChangePassword => 'Şifre değiştir';

  @override
  String profilePasswordLinkSent(String email) {
    return 'Şifre değiştirme bağlantısı $email adresine gönderildi.';
  }

  @override
  String get profileSignOut => 'Çıkış yap';

  @override
  String get profileSignOutConfirm => 'Hesabından çıkış yapılsın mı?';

  @override
  String get profileDeleteAccount => 'Hesabımı sil';

  @override
  String get deleteAccountTitle => 'Hesabı sil';

  @override
  String get deleteAccountBody =>
      'Bu işlem geri alınamaz. Profilin, kitapların, faaliyetlerin, XP\'lerin ve arkadaşlıkların silinir. Bekleyen ödül taleplerin iptal edilir. Onaylamak için şifreni gir.';

  @override
  String get deleteAccountConfirm => 'Kalıcı olarak sil';

  @override
  String get deleteAccountDone =>
      'Hesabın silindi. Eko Okur\'u kullandığın için teşekkürler 🌱';

  @override
  String get verifyEmailTitle => 'E-posta adresin doğrulanmadı';

  @override
  String get verifyEmailBody =>
      'Market ödüllerini talep edebilmek için e-postandaki doğrulama bağlantısına tıkla.';

  @override
  String get verifyEmailSent => 'Doğrulama e-postası gönderildi.';

  @override
  String get verifyEmailResend => 'Tekrar gönder';

  @override
  String get verifyEmailNotYet => 'Henüz doğrulanmamış görünüyor.';

  @override
  String get verifyEmailDone => 'Doğruladım';

  @override
  String get ledgerCategoryBook => 'Kitap';

  @override
  String get ledgerCategoryEco => 'Çevre faaliyeti';

  @override
  String get ledgerCategoryQuiz => 'Bilgi yarışması';

  @override
  String get gameWasteHunterName => 'Atık Avcısı';

  @override
  String get ledgerCategoryQuest => 'Görev ödülü';

  @override
  String get ledgerRefund => 'Ödül iadesi';

  @override
  String get ledgerBookRevoked => 'Kitap XP\'si geri alındı';

  @override
  String get ledgerEmpty => 'Henüz XP hareketi yok';

  @override
  String get legalInfoTitle => 'Hukuki bilgiler ve destek';

  @override
  String get legalInfoNotice => 'KVKK Aydınlatma Metni';

  @override
  String get legalInfoPrivacyPolicy => 'Gizlilik politikası';

  @override
  String get legalInfoTerms => 'Kullanım koşulları';

  @override
  String get legalInfoDeletion => 'Hesap silme';

  @override
  String get legalInfoSupport => 'Destek ve iletişim';

  @override
  String get legalInfoAppeal => 'İtiraz başvurusu';

  @override
  String get legalInfoOfflineHint =>
      'Uygulama içinde, internet olmadan okunabilir';

  @override
  String get legalInfoNotPublished => 'Henüz yayımlanmadı';

  @override
  String get legalInfoTermsNotActive => 'Henüz yürürlükte değil';

  @override
  String get legalInfoSupportMissing =>
      'Destek iletişim bilgisi henüz yayımlanmadı';

  @override
  String get legalInfoOpensExternally => 'Tarayıcıda açılır';

  @override
  String get legalInfoLinkFailed =>
      'Bağlantı açılamadı. Lütfen daha sonra tekrar dene.';

  @override
  String get legalInfoDeletionBody =>
      '• Hesabını Profil > Hesabımı sil adımıyla uygulama içinden kalıcı olarak silebilirsin.\n• Silme işlemi kalıcıdır ve geri alınamaz; silinen hesap, XP, kitaplar ve rozetler geri getirilemez.\n• Bekleyen ödül taleplerin iptal edilir.\n• Bazı sınırlı kayıtlar yasal yükümlülükler nedeniyle kişisel bilgilerinden arındırılarak saklanabilir; ayrıntılar gizlilik politikasında açıklanır.';

  @override
  String legalInfoAppealBody(int days, int businessDays) {
    return '• Bir yönetici işleminin (ör. kitap silme veya ödül talebinin reddi) hatalı olduğunu düşünüyorsan, işlemden itibaren $days gün içinde destek kanalı üzerinden itiraz edebilirsin.\n• İtirazlara $businessDays iş günü içinde yanıt vermeyi hedefleriz.\n• Bu süreler kanundan doğan diğer haklarını sınırlamaz.\n• Silinmiş bir hesap itiraz sonucunda da geri getirilemez.';
  }

  @override
  String get legalInfoAppealSupportPending =>
      '• Destek iletişim bilgisi yayımlandığında bu ekranda yer alacak.';

  @override
  String get legalUpdateTitle => 'Hukuki metinler güncellendi';

  @override
  String get legalUpdateIntro =>
      'Aşağıdaki metinlerin yeni sürümü yürürlüğe girdi. Yalnızca değişen metinler gösterilir; her biri ayrı bir işlemdir.';

  @override
  String legalUpdateNoticeBody(String version) {
    return 'Kişisel verilerinin işlenmesine ilişkin aydınlatma metni güncellendi (sürüm $version). Bu bir onay değil, bilgilendirmedir.';
  }

  @override
  String get legalUpdateNoticeCheckbox =>
      'Güncellenen aydınlatma metnini okudum';

  @override
  String legalUpdateTermsBody(String version) {
    return 'Kullanım koşulları güncellendi (sürüm $version).';
  }

  @override
  String legalUpdateConsentBody(String version) {
    return 'Açık rıza metni güncellendi (sürüm $version). Daha önce verdiğin rıza yeni metni kapsamaz; yeniden vermek isteğe bağlıdır.';
  }

  @override
  String get legalUpdateConsentOptional =>
      'İsteğe bağlı — vermesen de uygulamayı kullanmaya devam edebilirsin.';

  @override
  String get legalUpdateContinue => 'Devam et';

  @override
  String get legalUpdateLater => 'Daha sonra';

  @override
  String get legalUpdateFailed => 'Kaydedilemedi, lütfen tekrar dene.';

  @override
  String get legalUpdateRights =>
      'Açık rızanı her zaman Profil > Gizlilik ve Güvenlik bölümünden geri çekebilir, hesabını aynı bölümden silebilirsin.';

  @override
  String legalInfoAppealSupportContact(String email) {
    return '• Destek ve itiraz adresi: $email';
  }

  @override
  String get privacyReadNotice => 'KVKK Aydınlatma Metni\'ni oku';

  @override
  String get privacyConsentToggle => 'Bilgilendirme e-postaları için açık rıza';

  @override
  String get privacyFooter =>
      'Eko Okur konum verini toplamaz ve sunucularımıza göndermez; “Yakınımdaki kütüphaneler” seçeneği Google Haritalar’ı harici olarak açar. Hesabını Profil > Hesabımı sil adımıyla kalıcı olarak silebilirsin.';

  @override
  String get themeSystem => 'Sistem';

  @override
  String get themeLight => 'Açık';

  @override
  String get themeDark => 'Koyu';

  @override
  String get avatarUpdated => 'Avatarın güncellendi';

  @override
  String get profileUpdated => 'Profil güncellendi';

  @override
  String get editProfileTitle => 'Profili Düzenle';

  @override
  String get questsTitle => 'Görevler';

  @override
  String get librariesTitle => 'Kütüphaneler';

  @override
  String get leaderboardTitle => 'Sıralama';

  @override
  String get homeTodayQuests => 'Bugünün görevleri';

  @override
  String get commonSeeAll => 'Tümü';

  @override
  String get homeWeeklyLeaders => 'Bu haftanın liderleri';

  @override
  String get homeXpBalance => 'XP bakiyen';

  @override
  String homeStreakDays(int count) {
    return '$count gün seri';
  }

  @override
  String get homeStartStreak => 'Seri başlat';

  @override
  String homeTotalEarned(String xp) {
    return 'Toplam kazanılan $xp XP · Günün ilk girişi +5 XP';
  }

  @override
  String get homeExploreRewards => 'Ödülleri keşfet';

  @override
  String get homeWeeklyEmptyTitle => 'Bu hafta henüz kimse XP kazanmadı';

  @override
  String get homeWeeklyEmptySubtitle => 'İlk sen ol!';

  @override
  String get booksTitle => 'Kitaplarım';

  @override
  String get booksFinishedBook => 'Bitirdiğim Kitap';

  @override
  String booksXpInfo(int minPages) {
    return '30–99 sayfa 20 XP · 100–199 sayfa 40 XP · 200+ sayfa 60 XP. Günlük kitap XP sınırı 100. $minPages sayfadan kısa kitaplar görev ve rozetlere sayılmaz.';
  }

  @override
  String get booksLibrarySection => 'Kütüphanem';

  @override
  String booksCount(int count) {
    return '$count kitap';
  }

  @override
  String get booksEmptyTitle => 'Henüz kitap eklemedin';

  @override
  String get booksEmptySubtitle =>
      'Bitirdiğin bir kitabı ekleyerek XP kazanmaya başla.';

  @override
  String get booksAddFirst => 'İlk kitabını ekle';

  @override
  String get booksStatTotal => 'Toplam kitap';

  @override
  String get booksStatEligible => 'Uygun kitap';

  @override
  String get booksDeleteTitle => 'Kitabı sil';

  @override
  String get commonDelete => 'Sil';

  @override
  String get booksDeleted => 'Kitap silindi.';

  @override
  String booksAuthorPages(String author, int pages) {
    return '$author · $pages sayfa';
  }

  @override
  String get commonEdit => 'Düzenle';

  @override
  String get booksDuplicatePill => 'Daha önce eklenmiş · XP yok';

  @override
  String get booksActionsTooltip => 'Kitap işlemleri';

  @override
  String get bookUpdated => 'Kitap güncellendi. XP durumun değişmedi.';

  @override
  String get bookEditTitle => 'Kitabı Düzenle';

  @override
  String get bookEditNote =>
      'Düzenleme XP kazandırmaz; daha önce kazandığın XP korunur.';

  @override
  String get bookAddNote =>
      'Yalnızca bitirdiğin kitapları ekle. Kitabın yönetici onayından sonra listene işlenir ve XP kazandırır.';

  @override
  String get bookTitleLabel => 'Kitap adı';

  @override
  String get bookAuthorLabel => 'Yazar adı';

  @override
  String get bookPagesLabel => 'Toplam sayfa sayısı';

  @override
  String get bookPagesEditHelper =>
      'Sayfa sayısını değiştirmek XP\'yi etkilemez';

  @override
  String bookPagesXpHelper(int xp) {
    return 'Onaylanırsa en fazla $xp XP kazandırır';
  }

  @override
  String get bookPagesValidationLabel => 'Sayfa sayısı';

  @override
  String get bookReviewLabel => 'Değerlendirmen';

  @override
  String bookReviewMinHelper(int min, int left) {
    return 'En az $min karakter ($left kaldı)';
  }

  @override
  String get bookReviewGreat => 'Harika!';

  @override
  String get bookReviewValidationLabel => 'Değerlendirme';

  @override
  String get bookSaveChanges => 'Değişiklikleri Kaydet';

  @override
  String get bookAddButton => 'Kitabı Ekle';

  @override
  String get ecoScreenTitle => 'Çevre Etkim';

  @override
  String get ecoTabToday => 'Bugün';

  @override
  String get ecoTabHistory => 'Geçmiş';

  @override
  String get ecoLogSection => 'Faaliyet kaydet';

  @override
  String ecoLogSubtitle(int done, int total) {
    return 'Her türden günde bir kez · bugün $done/$total tamamlandı';
  }

  @override
  String get ecoDailyCapNote =>
      'Günlük çevre XP sınırı 100. Kaydettiğin faaliyetleri gerçekten yapmış olman beklenir.';

  @override
  String get ecoEstimatedContribution => 'Tahmini katkın';

  @override
  String get ecoCo2Saved => 'CO₂e tasarruf';

  @override
  String get ecoActivitiesMetric => 'çevre faaliyeti';

  @override
  String get ecoHowCalculated => 'Nasıl hesaplanıyor?';

  @override
  String get ecoMethodTitle => 'Hesaplama yöntemi';

  @override
  String ecoMethodBody(
      String car, String bus, String metro, String tram, String source) {
    return 'Tasarruf = (ortalama araba emisyonu − seçilen ulaşımın emisyonu) × mesafe.\n\nKullanılan katsayılar (kg CO₂e / km): araba $car, otobüs $bus, metro $metro, tramvay $tram, yürüyüş/bisiklet 0.\n\nKaynak: $source\n\nBu değerler gerçek ölçüm değil, ortalama katsayılara dayalı TAHMİNLERDİR. Geri dönüşüm, su ve elektrik tasarrufu için güvenilir bir kişisel tahmin üretilemediğinden karbon değeri gösterilmez.';
  }

  @override
  String get commonOk => 'Tamam';

  @override
  String get ecoDoneToday => 'Bugün yapıldı';

  @override
  String ecoLogResultWithCo2(int xp, String co2) {
    return '+$xp XP · tahmini $co2 kg CO₂e tasarruf';
  }

  @override
  String get ecoDistance => 'Mesafe';

  @override
  String get ecoTransitType => 'Toplu taşıma türü';

  @override
  String get ecoConfirmQuestion =>
      'Bu faaliyeti bugün gerçekten yaptığını onaylıyor musun?';

  @override
  String ecoSaveWithXp(int xp) {
    return 'Kaydet · +$xp XP';
  }

  @override
  String get ecoHistoryEmptyTitle => 'Henüz faaliyet kaydetmedin';

  @override
  String get ecoHistoryEmptySubtitle =>
      'Bugün sekmesinden ilk çevre faaliyetini kaydedebilirsin.';

  @override
  String get questsIntro =>
      'Görevler otomatik takip edilir. Günlük görevler gece yarısı, haftalık görevler pazartesi gece yarısı (Türkiye saati) yenilenir. Görev XP\'leri günlük kategori sınırlarından bağımsızdır.';

  @override
  String get questsDaily => 'Günlük';

  @override
  String get questsWeekly => 'Haftalık';

  @override
  String get questsDailyCaps => 'Bugünkü XP Sınırların';

  @override
  String get capEco => 'Çevre';

  @override
  String get capQuiz => 'Yarışma';

  @override
  String get capGame => 'Oyun';

  @override
  String get badgesCollection => 'Rozet koleksiyonun';

  @override
  String get badgesIntro =>
      'Rozetler XP vermez; geçerli etkinliklerin, günlük XP sınırın dolsa bile ilerlemeye sayılır. Kazandığın rozeti paylaşım kartıyla paylaşabilirsin.';

  @override
  String get badgeEarned => 'Kazanıldı';

  @override
  String get commonShare => 'Paylaş';

  @override
  String get badgeProgressLabel => 'İlerleme';

  @override
  String get badgeLockedHint =>
      'Bu rozeti kazandığında burada paylaşım kartın hazırlanacak.';

  @override
  String get badgeShareCardTitle => 'Paylaşım kartın';

  @override
  String get shareOrSavePng => 'Paylaş veya PNG kaydet';

  @override
  String get badgeNoDateNote =>
      'Bu rozet, kazanılma tarihi kaydı eklenmeden önce kazanıldığı için kartta tarih gösterilmez.';

  @override
  String get libraryMapsQuery => 'kütüphaneler yakınımda';

  @override
  String get libraryMapsOpenError => 'Google Maps açılamadı.';

  @override
  String get libraryNearbyTitle => 'Yakınımdaki kütüphaneler';

  @override
  String get libraryNearbySubtitle =>
      'Bulunduğun bölgedeki kütüphaneleri Google Maps üzerinden keşfet.';

  @override
  String get libraryFindButton => 'Google Maps\'te Kütüphaneleri Bul';

  @override
  String get libraryInfo =>
      'Google Maps açıldığında, yüklüyse harita uygulamasında, değilse tarayıcında yakındaki kütüphaneleri görürsün. Adresleri, çalışma saatlerini ve yol tarifini doğrudan Google Maps üzerinden inceleyebilirsin. Eko Okur bu arama için konum izni istemez ve hiçbir konum bilgisi kaydetmez.';

  @override
  String get marketTabRewards => 'Ödüller';

  @override
  String get marketTabOrders => 'Siparişlerim';

  @override
  String get marketVerifyEmailBanner =>
      'Ödül talep edebilmek için e-posta adresini doğrulamalısın (Profil sekmesi).';

  @override
  String get marketRewardsSubtitle =>
      'Talep anında XP düşer; reddedilirse otomatik iade edilir.';

  @override
  String get marketNoRewards => 'Şu anda aktif ödül yok';

  @override
  String get marketSpendableBalance => 'Harcanabilir bakiye';

  @override
  String marketTotalEarned(String xp) {
    return 'Toplam kazanılan: $xp XP · Harcamalar sıralamanı etkilemez';
  }

  @override
  String get marketRewardFallbackName => 'Ödül';

  @override
  String marketRedeemConfirm(String xp) {
    return '$xp XP bakiyenden hemen düşülecek ve siparişin \"Beklemede\" olarak oluşturulacak. Talep reddedilirse XP otomatik iade edilir.';
  }

  @override
  String get marketBagDeliveryNote =>
      'Teslimat için hesabındaki e-posta adresinden seninle iletişime geçilecek.';

  @override
  String get marketClaimButton => 'Talep Et';

  @override
  String get marketOrderReceived => 'Siparişin alındı!';

  @override
  String marketRemainingBalance(String xp) {
    return 'Kalan bakiye: $xp XP.';
  }

  @override
  String get marketTrackOrders =>
      'Durumunu \"Siparişlerim\"den takip edebilirsin.';

  @override
  String get marketClaimSuccessTitle => 'Talebin başarıyla alındı!';

  @override
  String get marketClaimSuccessBody =>
      '1-3 iş günü içerisinde e-posta yoluyla seninle iletişime geçeceğiz. Lütfen bu süre içerisinde e-posta kutunu ve spam klasörünü kontrol et.';

  @override
  String get marketVerifyEmailFirst => 'Önce e-postanı doğrula';

  @override
  String get marketOutOfStock => 'Stokta yok';

  @override
  String marketStock(String count) {
    return 'Stok: $count';
  }

  @override
  String marketXpNeeded(String xp) {
    return '$xp XP daha kazanman gerekiyor';
  }

  @override
  String get marketNotEnoughXp => 'Yetersiz XP';

  @override
  String get marketNoOrdersTitle => 'Henüz siparişin yok';

  @override
  String get marketNoOrdersSubtitle =>
      'Ödüller sekmesinden XP\'lerinle bir ödül talep edebilirsin.';

  @override
  String get claimStatusAwaiting => 'Beklemede';

  @override
  String get claimRefunded => 'XP bakiyene iade edildi.';

  @override
  String get claimRejectedNote => 'Talep reddedildi.';

  @override
  String get claimUnderReview => 'Talebin yönetici tarafından inceleniyor.';

  @override
  String claimAdminNote(String note) {
    return 'Yönetici notu: $note';
  }

  @override
  String get claimShareMine => 'Talebimi paylaş';

  @override
  String get claimShareContribution => 'Katkımı paylaş';

  @override
  String get gameArenaTitle => 'Oyun Alanı';

  @override
  String get quizTitle => 'Bilgi Yarışması';

  @override
  String get gameWasteIntro =>
      '60 saniye boyunca düşen atıkları doğru geri dönüşüm kutusuna sürükle. Her doğru atık +5 puan. Puanların XP\'ye dönüşür (oyun başına en fazla 40 XP, günlük oyun XP sınırı 100).';

  @override
  String get gameStart => 'Oyunu Başlat';

  @override
  String get quizIntro =>
      'Her yarışma 10 soru. Doğru cevap +5 XP. Günlük yarışma XP sınırı 100. Bir yarışma tamamlamak günlük görevi de tamamlar (+10 XP).';

  @override
  String get gameTooFast => 'Çok hızlı! ✋';

  @override
  String gameWrongBin(String item) {
    return '$item → yanlış kutu ❌';
  }

  @override
  String get gameLeaveTitle => 'Oyundan çık?';

  @override
  String get gameLeaveBody => 'Oyun yarıda kalırsa puan ve XP kaydedilmez.';

  @override
  String get gameLeaveConfirm => 'Çık';

  @override
  String get commonPleaseWait => 'Lütfen bekle...';

  @override
  String get gameEnded => 'Oyun sonlandırıldı.';

  @override
  String get commonGoBack => 'Geri Dön';

  @override
  String unitSeconds(String value) {
    return '$value sn';
  }

  @override
  String gameScore(int points) {
    return 'Puan: $points';
  }

  @override
  String get gameDragHint => 'Atıkları doğru kutuya sürükle!';

  @override
  String get gameNotVerifiedTitle => 'Oyun doğrulanamadı';

  @override
  String get gameOverTitle => 'Oyun bitti!';

  @override
  String get gameRejectedBody =>
      'Oyun verisi sunucu doğrulamasından geçemedi (süre veya hareket uyumsuzluğu). Bu oyundan XP verilmedi.';

  @override
  String get gameCorrectWaste => 'Doğru atık';

  @override
  String get gameWrongWaste => 'Yanlış atık';

  @override
  String get gameScoreLabel => 'Oyun puanı';

  @override
  String get gameXpEarned => 'Kazanılan XP';

  @override
  String get gameCapReached =>
      'Günlük oyun XP sınırına ulaştın; puanların rozet ilerlemene yine de sayıldı.';

  @override
  String get gamePlayAgain => 'Tekrar Oyna';

  @override
  String get gameBackToArena => 'Oyun Alanına Dön';

  @override
  String get wasteItemPetBottle => 'Pet şişe';

  @override
  String get wasteItemCan => 'Metal kutu';

  @override
  String get wasteItemYogurtCup => 'Yoğurt kabı';

  @override
  String get wasteItemDetergent => 'Deterjan şişesi';

  @override
  String get wasteItemNewspaper => 'Gazete';

  @override
  String get wasteItemCardboard => 'Karton kutu';

  @override
  String get wasteItemNotebook => 'Defter';

  @override
  String get wasteItemPaperBag => 'Kâğıt torba';

  @override
  String get wasteItemGlassBottle => 'Cam şişe';

  @override
  String get wasteItemJar => 'Kavanoz';

  @override
  String get wasteItemPerfume => 'Parfüm şişesi';

  @override
  String get wasteItemApple => 'Elma kabuğu';

  @override
  String get wasteItemBanana => 'Muz kabuğu';

  @override
  String get wasteItemLeaf => 'Kuru yaprak';

  @override
  String get wasteItemEggShell => 'Yumurta kabuğu';

  @override
  String get wasteItemBread => 'Bayat ekmek';

  @override
  String get binPlastic => 'Plastik\nMetal';

  @override
  String get binPaper => 'Kâğıt';

  @override
  String get binGlass => 'Cam';

  @override
  String get binOrganic => 'Organik';

  @override
  String get quizExpired =>
      'Yarışma süresi (30 dk) doldu. Lütfen yeni bir yarışma başlat.';

  @override
  String get quizStartFailed => 'Yarışma başlatılamadı';

  @override
  String quizQuestionProgress(int current, int total) {
    return 'Soru $current/$total';
  }

  @override
  String get quizXpPerCorrect => '+5 XP / doğru';

  @override
  String get commonBack => 'Geri';

  @override
  String get quizSubmitting => 'Gönderiliyor...';

  @override
  String get quizFinish => 'Bitir';

  @override
  String get quizNext => 'Sonraki';

  @override
  String quizCorrectCount(String correct, String total) {
    return '$correct/$total doğru';
  }

  @override
  String get quizCapReached => 'Günlük yarışma XP sınırına ulaştın.';

  @override
  String get quizAnswerKey => 'Cevap Anahtarı';

  @override
  String quizCorrectAnswer(String answer) {
    return 'Doğru cevap: $answer';
  }

  @override
  String quizYourAnswer(String answer) {
    return 'Senin cevabın: $answer';
  }

  @override
  String get quizNew => 'Yeni Yarışma';

  @override
  String get friendsTabMine => 'Arkadaşlarım';

  @override
  String get friendsTabRequests => 'İstekler';

  @override
  String friendsTabRequestsCount(int count) {
    return 'İstekler ($count)';
  }

  @override
  String get friendsTabSearch => 'Ara';

  @override
  String get friendsTabDuels => 'Düellolar';

  @override
  String get friendsEmptyTitle => 'Henüz arkadaşın yok';

  @override
  String get friendsEmptySubtitle =>
      '\"Ara\" sekmesinden kullanıcı adıyla arkadaş ekle.';

  @override
  String get friendRemoveTitle => 'Arkadaşlıktan çıkar';

  @override
  String friendRemoveBody(String username) {
    return '@$username arkadaş listenden çıkarılsın mı?';
  }

  @override
  String get friendRemoveConfirm => 'Çıkar';

  @override
  String get friendRemoved => 'Arkadaşlıktan çıkarıldı';

  @override
  String get friendsIncoming => 'Gelen istekler';

  @override
  String get friendsNoPending => 'Bekleyen istek yok.';

  @override
  String get friendReject => 'Reddet';

  @override
  String get friendAccept => 'Kabul et';

  @override
  String get friendRequestRejected => 'İstek reddedildi';

  @override
  String get friendNowFriends => 'Artık arkadaşsınız! 🎉';

  @override
  String get friendsOutgoing => 'Gönderdiğim istekler';

  @override
  String friendOutgoingPending(String username) {
    return '@$username · bekliyor';
  }

  @override
  String get friendRequestWithdrawn => 'İstek geri çekildi';

  @override
  String get friendWithdraw => 'Geri çek';

  @override
  String get friendSearchLabel => 'Kullanıcı adı ara';

  @override
  String get friendRequestSent => 'İstek gönderildi';

  @override
  String get friendAdd => 'Ekle';

  @override
  String get friendNotFound => 'Kullanıcı bulunamadı';

  @override
  String get leaderboardScreenTitle => 'Liderlik Tablosu';

  @override
  String leaderYouSuffix(String name) {
    return '$name (sen)';
  }

  @override
  String get leaderShareTooltip => 'Dereceni paylaş';

  @override
  String leaderShareNotTop3(int rank) {
    return 'Sıralama güncellendi: şu an $rank. sıradasın. Paylaşım kartı yalnızca ilk 3 için oluşturulur.';
  }

  @override
  String get leaderShareVerifyFailed =>
      'Güncel sıran şu an doğrulanamadı. Lütfen biraz sonra tekrar dene.';

  @override
  String get leaderScopeEveryone => 'Genel';

  @override
  String get leaderAllTime => 'Tüm Zamanlar';

  @override
  String leaderWeeklyNote(String week) {
    return 'Bu hafta ($week) kazanılan XP. Pazartesi gece yarısı sıfırlanır.';
  }

  @override
  String get leaderAllTimeNote =>
      'Toplam kazanılan XP. Market harcamaları sıralamayı etkilemez.';

  @override
  String get leaderEmpty => 'Henüz sıralama yok';

  @override
  String get leaderFriendsEmptySubtitle =>
      'Arkadaşlar ekranından kullanıcı adıyla arkadaş ekleyebilirsin.';

  @override
  String get duelFilterActive => 'Aktif';

  @override
  String get duelFilterCompleted => 'Tamamlanan';

  @override
  String get duelFilterCancelled => 'İptal Edilen';

  @override
  String get duelFilterExpired => 'Süresi Dolan';

  @override
  String get duelStatWins => 'Galibiyet';

  @override
  String get duelStatLosses => 'Mağlubiyet';

  @override
  String get duelStatDraws => 'Beraberlik';

  @override
  String get duelStartNew => 'Yeni Düello Başlat';

  @override
  String get duelEmptyActiveTitle => 'Henüz aktif düellon yok';

  @override
  String get duelEmptyActiveSubtitle =>
      'Bir arkadaşını bilgi yarışmasına davet et.';

  @override
  String get duelEmptyCompleted => 'Tamamlanan düello yok';

  @override
  String get duelEmptyCancelled => 'İptal Edilen düello yok';

  @override
  String get duelEmptyExpired => 'Süresi Dolan düello yok';

  @override
  String get duelYouWon => 'Kazandın';

  @override
  String get duelYouLost => 'Kaybettin';

  @override
  String get duelDraw => 'Berabere';

  @override
  String get duelExpired => 'Süresi doldu';

  @override
  String get duelWaitingOpponent => 'Rakip bekleniyor';

  @override
  String get duelInProgress => 'Devam ediyor';

  @override
  String get duelAwaitingReply => 'Yanıt bekleniyor';

  @override
  String get duelYourTurn => 'Seni bekliyor';

  @override
  String get duelCancelAction => 'İptal et';

  @override
  String get duelCancelTitle => 'Düelloyu iptal et';

  @override
  String get duelCancelBody => 'Bu düello daveti geri çekilsin mi?';

  @override
  String get duelCancelled => 'Düello iptal edildi';

  @override
  String get duelCannotCancel => 'Rakip artık başladığı için iptal edilemiyor';

  @override
  String get duelSyncing => 'İlerleme senkronize ediliyor...';

  @override
  String get duelTitle => 'Düello';

  @override
  String get duelOpenFailed => 'Düello açılamadı';

  @override
  String duelLateJoinWarning(int seconds) {
    return 'Düellonun 24 saatlik süresi dolmak üzere: normal 150 sn yerine sadece $seconds sn\'n var.';
  }

  @override
  String get duelRetry => 'Tekrar Dene';

  @override
  String get duelOpponentFallback => 'Rakip';

  @override
  String get deletedUserName => 'Silinmiş kullanıcı';

  @override
  String get duelExpiredTitle => 'Düellonun 24 saatlik süresi doldu';

  @override
  String get duelExpiredSubtitle =>
      'Bu düello sonuçlanmadı; istatistiklerine eklenmedi.';

  @override
  String duelMyScoreCorrect(int score) {
    return '$score/10 doğru';
  }

  @override
  String duelWaitingResult(String name) {
    return '$name tamamlayınca sonuç burada görünecek.';
  }

  @override
  String get duelContinueTitle => 'Düelloya devam et';

  @override
  String get duelStartTitle => 'Düelloyu başlat';

  @override
  String get duelContinueButton => 'Devam Et';

  @override
  String get duelResultWin => 'Kazandın! 🎉';

  @override
  String get duelYouLabel => 'Sen';

  @override
  String get duelNewTitle => 'Yeni Düello';

  @override
  String get duelPickFriend => 'Arkadaş seç';

  @override
  String get duelNoFriendsTitle =>
      'Düello göndermek için önce bir arkadaşın olmalı';

  @override
  String get duelNoFriendsSubtitle =>
      'Arkadaşlarım sekmesinden kullanıcı adıyla arkadaş ekle.';

  @override
  String get duelPickCategory => 'Kategori seç';

  @override
  String get duelPickCategorySubtitle =>
      'İkiniz de aynı 10 soruyu çözeceksiniz.';

  @override
  String get duelSend => 'Düello Gönder';

  @override
  String duelSendTo(String name) {
    return '$name\'e Düello Gönder';
  }

  @override
  String get shareEyebrowNewBadge => 'YENİ ROZET';

  @override
  String shareBadgeHeadline(String badge) {
    return '$badge rozetini kazandım!';
  }

  @override
  String get shareBadgeMsgBookworm =>
      'On uygun kitabı bitirdim. Her sayfa yeni bir dünya, her kitap yeni bir adım.';

  @override
  String get shareBadgeMsgNatureFriend =>
      'Yirmi çevre faaliyetiyle doğa için küçük ama gerçek adımlar attım.';

  @override
  String get shareBadgeMsgQuizMaster =>
      'Bilgi yarışmalarında yüz doğru cevaba ulaştım.';

  @override
  String get shareBadgeMsgRecycleHero =>
      'Atık Avcısı\'nda 500 puana ulaşıp atıkları doğru ayrıştırdım.';

  @override
  String get shareBadgeMsgSteadyReader =>
      'Yedi gün üst üste okuma alışkanlığımı sürdürdüm.';

  @override
  String shareBadgeText(String badge, String emoji) {
    return 'Eko Okur\'da \"$badge\" rozetini kazandım! $emoji #EkoOkur';
  }

  @override
  String get shareRewardStatusPending => 'Ödül talebimi oluşturdum';

  @override
  String get shareRewardPendingTree =>
      'Doğaya bir fidan kazandırmak için ilk adımı attım!';

  @override
  String get shareRewardPendingBag =>
      'Plastiğe hayır demek için ilk adımı attım!';

  @override
  String get shareRewardPendingPet => 'Sokak dostlarımız için ilk adımı attım!';

  @override
  String get shareRewardPendingOther => 'Çevre için ilk adımı attım!';

  @override
  String shareRewardMessagePending(String reward) {
    return 'Okuyarak ve çevre faaliyetleriyle kazandığım XP ile \"$reward\" ödülü için talep oluşturdum. Talebim değerlendiriliyor.';
  }

  @override
  String get shareRewardStatusCompleted => 'Ödüle katkı sağladım';

  @override
  String get shareRewardCompletedTree =>
      'Bir fidanın toprakla buluşmasına katkı sağladım!';

  @override
  String get shareRewardCompletedBag => 'Plastik yerine bez çantayı seçtim!';

  @override
  String get shareRewardCompletedPet =>
      'Sokak dostlarımızın mamasına katkı sağladım!';

  @override
  String get shareRewardCompletedOther => 'Bir iyilik ödülüne katkı sağladım!';

  @override
  String shareRewardMessageCompleted(String reward) {
    return 'Eko Okur\'da kazandığım XP ile \"$reward\" ödülüne katkı sağladım. Okumak doğaya da iyi geliyor.';
  }

  @override
  String get shareEyebrowRewardClaim => 'ÖDÜL TALEBİ';

  @override
  String get shareEyebrowContribution => 'KATKI';

  @override
  String shareRewardTextPending(String headline, String reward) {
    return '$headline \"$reward\" için ödül talebimi oluşturdum. #EkoOkur';
  }

  @override
  String get shareLeaderHeadline1 => 'Liderlik tablosunda zirvedeyim!';

  @override
  String get shareLeaderHeadline2 => 'Liderlik tablosunda 2. sıradayım!';

  @override
  String get shareLeaderHeadline3 => 'Liderlik tablosunda 3. sıradayım!';

  @override
  String shareLeaderMessage(String period, String scope, String xp, int rank) {
    return 'Eko Okur\'da $period $scope sıralamasında $xp XP ile $rank. sıradayım. Okumak ve doğaya iyi gelmek bir arada!';
  }

  @override
  String shareLeaderStatus(int rank) {
    return '$rank. SIRA';
  }

  @override
  String shareLeaderText(
      String headline, String period, String scope, int rank) {
    return '$headline Eko Okur $period $scope sıralamasında $rank. sıradayım! #EkoOkur';
  }

  @override
  String get shareSheetTitle => 'Paylaşım kartı';

  @override
  String get shareSheetHintWeb =>
      'Tarayıcın destekliyorsa paylaşım menüsü açılır; desteklemiyorsa görsel indirilir.';

  @override
  String get shareSheetHintDevice =>
      'Görsel cihazında oluşturulur. Instagram, WhatsApp ve diğer uygulamalarla paylaşabilirsin.';

  @override
  String get shareSavePng => 'PNG Kaydet';

  @override
  String get shareDone => 'Paylaşıldı. Teşekkürler!';

  @override
  String get shareUnsupportedDownloaded =>
      'Paylaşım desteklenmiyor; görsel indirildi.';

  @override
  String get shareImageFailed => 'Görsel hazırlanamadı.';

  @override
  String get shareGalleryPermissionDenied =>
      'Galeriye kaydetme izni verilmedi. Ayarlardan izin verebilirsin.';

  @override
  String get shareSavedToGallery => 'Görsel galerine kaydedildi.';

  @override
  String get shareSaveFailed => 'Görsel kaydedilemedi. Lütfen tekrar deneyin.';

  @override
  String sharePngDownloaded(String fileName) {
    return 'PNG indirildi ($fileName).';
  }

  @override
  String get srvErrUnauthenticated => 'Bu işlem için giriş yapmalısın.';

  @override
  String get srvErrClosedTestOnly =>
      'Eko Okur şu anda kapalı testte. Bu hesap test katılımcısı olarak tanımlanmamış.';

  @override
  String get authErrorSignupClosed =>
      'Yeni hesap kaydı şu anda kapalı. Eko Okur kapalı testte.';

  @override
  String get srvErrInvalidRequest => 'Geçersiz istek.';

  @override
  String get srvErrInvalidRequestId => 'Geçersiz istek kimliği.';

  @override
  String get srvErrRequestIdConflict =>
      'Bu istek kimliği başka bir işlem için zaten kullanılmış. Lütfen tekrar deneyin.';

  @override
  String srvErrFieldRequired(String field) {
    return '$field gerekli.';
  }

  @override
  String srvErrFieldTooShort(String field, int min) {
    return '$field en az $min karakter olmalı.';
  }

  @override
  String srvErrFieldTooLong(String field, int max) {
    return '$field en fazla $max karakter olabilir.';
  }

  @override
  String srvErrFieldNotInteger(String field) {
    return '$field tam sayı olmalı.';
  }

  @override
  String srvErrFieldNotNumber(String field) {
    return '$field sayı olmalı.';
  }

  @override
  String srvErrFieldOutOfRange(String field, int min, int max) {
    return '$field $min–$max arasında olmalı.';
  }

  @override
  String srvErrFieldInvalid(String field) {
    return '$field geçersiz.';
  }

  @override
  String get srvErrUsernameFormat =>
      'Kullanıcı adı 3–20 karakter; yalnızca küçük harf, rakam ve _ içerebilir.';

  @override
  String get srvErrInvalidAvatar => 'Geçersiz avatar.';

  @override
  String get srvErrConsentRequired =>
      'KVKK aydınlatma metnini okuduğunu onaylamalısın.';

  @override
  String get srvErrTermsRequired =>
      'Devam etmek için kullanım koşullarını kabul etmelisin.';

  @override
  String get srvErrLegalVersionOutdated =>
      'Hukuki metinler güncellendi. Lütfen uygulamayı yenileyip güncel metinleri okuyarak tekrar dene.';

  @override
  String get srvErrInvalidUserRole => 'Geçersiz kullanıcı rolü.';

  @override
  String get srvErrProfileExists => 'Profil zaten oluşturulmuş.';

  @override
  String get srvErrUsernameTaken => 'Bu kullanıcı adı alınmış.';

  @override
  String get srvErrProfileNotFound => 'Profil bulunamadı.';

  @override
  String get srvErrProfileIncomplete =>
      'Profil bulunamadı. Lütfen kaydı tamamla.';

  @override
  String get srvErrReauthRequired =>
      'Güvenlik için şifreni yeniden girip tekrar dene.';

  @override
  String get srvErrInsufficientXp => 'Yetersiz XP bakiyesi.';

  @override
  String srvErrDailyBookLimit(int limit) {
    return 'Bir günde en fazla $limit kitap ekleyebilirsin.';
  }

  @override
  String get srvErrInvalidBookId => 'Geçersiz kitap kimliği.';

  @override
  String get srvErrBookNotFound => 'Kitap bulunamadı.';

  @override
  String get srvErrEcoAlreadyLoggedToday =>
      'Bu faaliyeti bugün zaten kaydettin. Yarın tekrar kaydedebilirsin.';

  @override
  String get srvErrFriendUserNotFound =>
      'Bu kullanıcı adıyla bir kullanıcı bulunamadı.';

  @override
  String get srvErrFriendSelf => 'Kendine arkadaşlık isteği gönderemezsin.';

  @override
  String get srvErrFriendAlready => 'Zaten arkadaşsınız.';

  @override
  String get srvErrFriendRequestAlreadySent =>
      'Bu kullanıcıya zaten istek gönderdin.';

  @override
  String get srvErrFriendTooManyPending => 'Çok fazla bekleyen isteğin var.';

  @override
  String get srvErrFriendRequestNotFound => 'İstek bulunamadı.';

  @override
  String get srvErrFriendCannotRespond => 'Bu isteği yanıtlayamazsın.';

  @override
  String get srvErrFriendRequestAnswered => 'İstek zaten yanıtlanmış.';

  @override
  String get srvErrFriendLimitReached => 'Arkadaş sınırına ulaştın.';

  @override
  String get srvErrDuelNotFound => 'Düello bulunamadı.';

  @override
  String get srvErrDuelSelf => 'Kendine düello gönderemezsin.';

  @override
  String get srvErrDuelFriendsOnly =>
      'Sadece arkadaşlarına düello gönderebilirsin.';

  @override
  String get srvErrDuelNotEnoughQuestions =>
      'Bu kategoride düello için henüz yeterli soru yok. Lütfen daha sonra tekrar dene.';

  @override
  String get srvErrDuelAlreadyOpen =>
      'Bu arkadaşınla açık bir düellon zaten var.';

  @override
  String get srvErrDuelNotYours => 'Bu düello sana ait değil.';

  @override
  String get srvErrQuizNotEnoughQuestions =>
      'Bu kategoride henüz yeterli soru yok. Lütfen daha sonra tekrar dene.';

  @override
  String get srvErrQuizInvalidAnswers => 'Cevap listesi geçersiz.';

  @override
  String get srvErrQuizSessionNotFound => 'Yarışma oturumu bulunamadı.';

  @override
  String get srvErrQuizSessionClosed => 'Bu yarışma oturumu kapanmış.';

  @override
  String get srvErrGameInvalidData => 'Oyun verisi geçersiz.';

  @override
  String get srvErrGameSessionNotFound => 'Oyun oturumu bulunamadı.';

  @override
  String get srvErrEmailNotVerified =>
      'Ödül talebi için önce e-posta adresini doğrulamalısın.';

  @override
  String get srvErrRewardUnavailable => 'Bu ödül şu anda mevcut değil.';

  @override
  String get srvErrRewardInvalidPrice => 'Ödül fiyatı geçersiz.';

  @override
  String get srvErrRewardOutOfStock => 'Bu ödülün stoğu tükendi.';

  @override
  String srvErrAccountTooNew(int days) {
    return 'Ödül talebi için hesabın en az $days günlük olmalı.';
  }

  @override
  String get srvErrClaimsPending =>
      'Bekleyen talepler sonuçlanmadan yeni talep oluşturamazsın.';

  @override
  String get srvErrClaimAlreadyPending =>
      'Bu ödül için zaten bekleyen bir talebin var.';

  @override
  String get srvFieldConsent => 'Açık rıza';

  @override
  String get srvFieldFriend => 'Arkadaş';

  @override
  String get srvFieldNotification => 'Bildirim';

  @override
  String get srvFieldAnswer => 'Cevap';

  @override
  String get srvFieldReview => 'Değerlendirme';

  @override
  String get srvFieldStatus => 'Durum';

  @override
  String get srvFieldDuel => 'Düello';

  @override
  String get srvFieldAccessReason => 'Erişim gerekçesi';

  @override
  String get srvFieldActivityType => 'Faaliyet türü';

  @override
  String get srvFieldDisplayName => 'Görünen ad';

  @override
  String get srvFieldProof => 'Kanıt';

  @override
  String get srvFieldCategory => 'Kategori';

  @override
  String get srvFieldBookTitle => 'Kitap adı';

  @override
  String get srvFieldUser => 'Kullanıcı';

  @override
  String get srvFieldUsername => 'Kullanıcı adı';

  @override
  String get srvFieldUserRole => 'Kullanıcı rolü';

  @override
  String get srvFieldTextLanguage => 'Metin dili';

  @override
  String get srvFieldDistanceKm => 'Mesafe (km)';

  @override
  String get srvFieldNote => 'Not';

  @override
  String get srvFieldRead => 'Okundu';

  @override
  String get srvFieldSession => 'Oturum';

  @override
  String get srvFieldPageSize => 'Sayfa boyutu';

  @override
  String get srvFieldPageCount => 'Sayfa sayısı';

  @override
  String get srvFieldQuestionIndex => 'Soru sırası';

  @override
  String get srvFieldClaim => 'Talep';

  @override
  String get srvFieldTransitMode => 'Toplu taşıma türü';

  @override
  String get srvFieldReply => 'Yanıt';

  @override
  String get srvFieldAuthorName => 'Yazar adı';

  @override
  String get srvFieldPermission => 'Yetki';

  @override
  String get srvFieldReward => 'Ödül';

  @override
  String get srvFieldRequest => 'İstek';

  @override
  String get errorPermissionDenied => 'Bu içerik veya işlem için yetkin yok.';

  @override
  String get errorTooManyRequests =>
      'Şu anda çok fazla istek var. Biraz bekleyip tekrar dene.';

  @override
  String get errorLoadFailed =>
      'İçerik şu anda yüklenemedi. Lütfen daha sonra tekrar dene.';

  @override
  String get srvErrUsernameInappropriate =>
      'Bu kullanıcı adı uygun değil. Lütfen başka bir kullanıcı adı seç.';

  @override
  String get srvErrDisplayNameInappropriate =>
      'Bu görünen ad uygun değil. Lütfen başka bir ad seç.';

  @override
  String get srvErrSocialBlocked =>
      'Bu kullanıcıyla şu anda etkileşim kurulamıyor.';

  @override
  String get srvErrBlockSelf => 'Kendini engelleyemezsin.';

  @override
  String get srvErrReportSelf => 'Kendini şikâyet edemezsin.';

  @override
  String get srvErrReportLimit =>
      'Bugün çok fazla şikâyet gönderdin. Lütfen daha sonra tekrar dene.';

  @override
  String get userActionsReport => 'Şikâyet et';

  @override
  String get userActionsBlock => 'Engelle';

  @override
  String get userActionsUnblock => 'Engeli kaldır';

  @override
  String get reportTitle => 'Kullanıcıyı şikâyet et';

  @override
  String get reportReasonInappropriateName =>
      'Uygunsuz kullanıcı adı veya görünen ad';

  @override
  String get reportReasonHarassment => 'Rahatsız edici davranış';

  @override
  String get reportReasonCheating => 'Hile veya kötüye kullanım';

  @override
  String get reportReasonOther => 'Diğer';

  @override
  String get reportNoteLabel => 'Açıklama (isteğe bağlı)';

  @override
  String get reportPrivacyNote =>
      'Şikâyetin gizlidir; kimliğin şikâyet edilen kullanıcıyla paylaşılmaz.';

  @override
  String get reportSend => 'Gönder';

  @override
  String get reportSent => 'Şikâyetin alındı. İnceleyeceğiz.';

  @override
  String get reportAlready =>
      'Bu kullanıcı için incelenmekte olan bir şikâyetin zaten var.';

  @override
  String blockConfirmTitle(String name) {
    return '$name engellensin mi?';
  }

  @override
  String get blockConfirmBody =>
      'Arkadaşlığınız kaldırılır; bekleyen istekler ve başlamamış düello davetleri iptal edilir. Birbirinize arkadaşlık isteği veya düello daveti gönderemezsiniz. Başlamış düellolar normal şekilde sonuçlanır. Engeli Profil > Engellenen kullanıcılar bölümünden kaldırabilirsin.';

  @override
  String blockDone(String name) {
    return '$name engellendi.';
  }

  @override
  String get unblockDone => 'Engel kaldırıldı.';

  @override
  String get blockedUsersTitle => 'Engellenen kullanıcılar';

  @override
  String get blockedUsersEmpty => 'Engellediğin kimse yok.';

  @override
  String get bookSubmitted =>
      'Kitabın yönetici onayına gönderildi. XP, onaylandıktan sonra kazanılır.';

  @override
  String get bookSubmittedDuplicate =>
      'Kitabın onaya gönderildi. Bu kitabı daha önce eklediğin için onaylansa da XP kazandırmaz.';

  @override
  String bookTextInvalid(String field) {
    return '$field harf veya rakam içermeli.';
  }

  @override
  String get booksStatusPending => 'Onay bekliyor';

  @override
  String get booksStatusRejected => 'Reddedildi';

  @override
  String get booksStatusCancelled => 'İptal edildi';

  @override
  String get booksPendingXp => 'XP onaydan sonra';

  @override
  String booksRejectReason(String reason) {
    return 'Ret gerekçesi: $reason';
  }

  @override
  String get booksCancelAction => 'Talebi iptal et';

  @override
  String booksCancelBody(String title) {
    return '\"$title\" için onay talebin iptal edilecek. İstersen daha sonra yeniden gönderebilirsin.';
  }

  @override
  String get booksCancelled => 'Talep iptal edildi.';

  @override
  String get booksResubmitAction => 'Düzelt ve yeniden gönder';

  @override
  String get booksRemoveAction => 'Listeden kaldır';

  @override
  String get booksRemoved => 'Listeden kaldırıldı.';

  @override
  String booksDeleteBodyXp(String title, int xp, int balance) {
    return '\"$title\" listenden kaldırılacak ve bu kitaptan kazandığın $xp XP geri alınacak (harcanabilir bakiyen: $balance XP). Rozetlerin ve tamamlanmış görevlerin korunur. Bu kitabı yeniden eklersen tekrar XP kazanamazsın.';
  }

  @override
  String booksDeleteBodyNoXp(String title) {
    return '\"$title\" listenden kaldırılacak. Bu kitap XP kazandırmadığı için bakiyen değişmez.';
  }

  @override
  String get booksDeleteBlockedTitle => 'Kitap silinemiyor';

  @override
  String booksDeleteBlockedBody(int balance, int required, int missing) {
    return 'Bu kitabı silmek için kitaptan kazandığın XP\'nin geri alınması gerekiyor, ancak harcanabilir bakiyen yetersiz.\nMevcut bakiye: $balance XP\nGerekli XP: $required XP\nEksik XP: $missing XP';
  }

  @override
  String booksDeletedXp(int xp) {
    return 'Kitap silindi; $xp XP geri alındı.';
  }

  @override
  String get booksDecisionsTitle => 'Kitap talebi sonuçları';

  @override
  String booksDecisionApproved(String title, int xp) {
    return '\"$title\" onaylandı · +$xp XP';
  }

  @override
  String booksDecisionRejected(String title, String reason) {
    return '\"$title\" reddedildi: $reason';
  }

  @override
  String booksAdminDeleted(String title, String date) {
    return '\"$title\" bir yönetici tarafından $date tarihinde silindi.';
  }

  @override
  String booksAdminDeletedNoDate(String title) {
    return '\"$title\" bir yönetici tarafından silindi.';
  }

  @override
  String booksAdminDeletedReason(String reason) {
    return 'Gerekçe: $reason';
  }

  @override
  String booksAdminDeletedXp(int total, int spendable) {
    return 'Toplam XP\'nden $total XP, harcanabilir XP\'nden $spendable XP düşüldü.';
  }

  @override
  String get booksAdminDeletedNoXp => 'XP\'n değişmedi.';

  @override
  String get booksAdminDeletedAppeal =>
      'Bu işlemin hatalı olduğunu düşünüyorsan 30 gün içinde destek üzerinden itiraz edebilirsin.';

  @override
  String get booksDecisionsDismiss => 'Anladım';

  @override
  String get srvErrBookAlreadyPending =>
      'Bu kitap için zaten onay bekleyen bir talebin var.';

  @override
  String get srvErrBookPendingReview =>
      'Bu kitap yönetici onayı bekliyor; bu işlem şimdilik yapılamaz.';

  @override
  String get srvErrBookSubmissionClosed =>
      'Bu kitap talebi artık beklemede değil.';

  @override
  String get srvErrBookDeleteInsufficientXp =>
      'Bu kitabı silmek için yeterli XP bakiyen yok.';

  @override
  String get srvErrTooManyStarts =>
      'Çok hızlı yeni oyun başlatıyorsun. Lütfen biraz bekleyip tekrar dene.';

  @override
  String get srvErrBookAlreadyInList =>
      'Bu kitap zaten kitap listende bulunuyor.';

  @override
  String get termsGateTitle => 'Kullanım koşulları güncellendi';

  @override
  String get termsGateBody =>
      'Uygulamayı kullanmaya devam etmek için yeni kullanım koşullarını okuyup kabul etmelisin. Kabul etmeden de hesabını silebilir, hukuki metinleri okuyabilir, destek ve itiraz için bize yazabilir ve açık rızanı geri çekebilirsin.';

  @override
  String get termsGateNotNow => 'Şimdi değil';

  @override
  String get rightsTitle => 'Temel haklar';

  @override
  String get rightsIntro =>
      'Yeni kullanım koşullarını kabul etmeden uygulamanın normal özelliklerini kullanamazsın. Aşağıdaki işlemler her zaman açıktır.';

  @override
  String get rightsAcceptTerms => 'Koşulları oku ve kabul et';

  @override
  String get rightsLegalInfo => 'Hukuki metinler, destek ve itiraz';

  @override
  String get rightsConsent => 'KVKK ve açık rıza (rızayı geri çek)';

  @override
  String get termsAcceptOffline =>
      'Kabulünün kaydedilmesi için internet bağlantısı gerekiyor. Metinleri çevrimdışı okuyabilirsin; bağlantın gelince tekrar dene.';

  @override
  String get termsAppOutdated =>
      'Uygulamanın bu sürümü güncel değil. Yeni koşulları kabul edebilmek için lütfen uygulamayı güncelle.';

  @override
  String termsUpcomingNotice(String version, String date) {
    return 'Kullanım koşullarının yeni sürümü ($version) $date tarihinde yürürlüğe girecek.';
  }

  @override
  String get bookRejectCodeFakeRecord => 'Sahte veya gerçek olmayan kayıt';

  @override
  String get bookRejectCodeDuplicateRecord => 'Yinelenen kayıt';

  @override
  String get bookRejectCodeInvalidInfo => 'Hatalı veya eksik kitap bilgisi';

  @override
  String get bookRejectCodeInappropriateContent => 'Uygunsuz içerik';

  @override
  String get bookRejectCodeOther => 'Kurallara uygun bulunmadı';
}
