/// U1–U7 uygulama içi metin revizyonları — ETKİN OLMAYAN TASLAK (2026-12-03).
///
/// Kaynak: docs/legal/UYGULAMA_ICI_METIN_REVIZYON_TASLAGI.md. Bu dosyayı HİÇBİR ekran içe aktarmaz (test denetler); ARB
/// dosyalarındaki mevcut değerler DEĞİŞMEDİ. Yeni hukuki sürüm hukukçu onayıyla yürürlüğe alınırken, aşağıdaki değerler aynı
/// anahtarlarla `app_tr.arb` / `app_en.arb`'ye taşınır (ARB yer tutucuları `{days}` / `{businessDays}` korunur).
/// Köşeli parantezli değer hukukçu kararı bekler (UYDURULMADI). U7 (zorunlu koşul kabulü) için yeni anahtarlar zaten
/// eklidir ve yalnızca koşullar yürürlüğe girince görünür: `termsGateTitle`, `termsGateBody`, `termsGateNotNow`, `rights*`.
library;

/// Taslak sürüm etiketi (sunucuya gönderilmez).
const appTextsNextDraftLabel = 'uygulama-metinleri-sonraki-surum TASLAK (etkin değil)';

const appTextsNextDraftTr = <String, String>{
  // U1 — itiraz süresi kararın öğrenildiği tarihten
  'legalInfoAppealBody':
      '• Bir yönetici işleminin (ör. kitap silme veya ödül talebinin reddi) hatalı olduğunu düşünüyorsan, kararı öğrendiğin tarihten itibaren {days} gün içinde destek e-postası üzerinden itiraz edebilirsin.\n• İtirazlara {businessDays} iş günü içinde yanıt vermeyi hedefleriz.\n• Bu süreler kanundan doğan diğer haklarını sınırlamaz.\n• Silinmiş bir hesap itiraz sonucunda da geri getirilemez; bu durum yasal haklarını ortadan kaldırmaz.',
  // U2 — kitap silme bildiriminde itiraz başlangıcı
  'booksAdminDeletedAppeal':
      'Bu işlemin hatalı olduğunu düşünüyorsan, bu bildirimi gördüğün tarihten itibaren 30 gün içinde destek e-postası üzerinden itiraz edebilirsin.',
  // U3 + U4 — doğru menü yolu ve saklanan sınırlı kayıtlar
  'legalInfoDeletionBody':
      '• Hesabını Profil > Gizlilik ve Güvenlik > Hesabımı sil adımıyla uygulama içinden ücretsiz ve kalıcı olarak silebilirsin.\n• Silme işlemi kalıcıdır ve geri alınamaz; silinen hesap, XP, kitaplar ve rozetler geri getirilemez.\n• Bekleyen ödül taleplerin iptal edilir; devam eden düelloların iptal edilir.\n• Bazı sınırlı kayıtlar belirli sürelerle ve kimliğinden arındırılarak saklanabilir; süreler hesap silme politikasında açıklanır.',
  // U3 — gizlilik alt bilgisi menü yolu
  'privacyFooter':
      'Eko Okur konum verini toplamaz ve sunucularımıza göndermez; “Yakınımdaki kütüphaneler” seçeneği Google Haritalar’ı harici olarak açar. Hesabını Profil > Gizlilik ve Güvenlik > Hesabımı sil adımıyla kalıcı olarak silebilirsin.',
  // U5 — silme onay penceresi
  'deleteAccountBody':
      'Bu işlem geri alınamaz. Profilin, kitapların, faaliyetlerin, XP\'lerin, görev ve rozetlerin ve arkadaşlıkların silinir. Bekleyen ödül taleplerin ve devam eden düelloların iptal edilir. Onaylamak için şifreni gir.',
  // U6 — aydınlatma kutusu ifadesi (hukukçu kararı)
  'consentKvkkCheckbox': '[hukukçu kararı — ör. "KVKK Aydınlatma Metni\'ni okudum ve bilgilendirildim (zorunlu)"]',
};

const appTextsNextDraftEn = <String, String>{
  'legalInfoAppealBody':
      '• If you think an administrator action (e.g. deleting a book or rejecting a reward request) was a mistake, you can appeal by support email within {days} days of the date you learned of the decision.\n• We aim to reply to appeals within {businessDays} business days.\n• These periods do not limit your other statutory rights.\n• A deleted account cannot be restored even as a result of an appeal; this does not remove your statutory rights.',
  'booksAdminDeletedAppeal':
      'If you think this action was a mistake, you can appeal by support email within 30 days of the date you saw this notice.',
  'legalInfoDeletionBody':
      '• You can delete your account permanently and free of charge in the app via Profile > Privacy and security > Delete my account.\n• Deletion is permanent and cannot be undone; a deleted account, its XP, books and badges cannot be restored.\n• Your pending reward requests are cancelled; your ongoing duels are cancelled.\n• Some limited records may be kept for set periods in de-identified form; the periods are explained in the account deletion policy.',
  'privacyFooter':
      'Eko Okur does not collect your location or send it to our servers; the “Libraries near me” option opens Google Maps externally. You can permanently delete your account via Profile > Privacy and security > Delete my account.',
  'deleteAccountBody':
      'This can\'t be undone. Your profile, books, activities, XP, quests and badges and friendships will be deleted, and any pending reward claims and ongoing duels will be cancelled. Enter your password to confirm.',
  'consentKvkkCheckbox': '[legal decision — e.g. "I have read the KVKK Privacy Notice and have been informed (required)"]',
};
