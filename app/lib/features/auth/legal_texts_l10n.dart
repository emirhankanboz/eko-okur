import '../../core/content_l10n.dart';
import '../../core/l10n.dart';
import 'legal_texts.dart';
import 'legal_texts_en.dart';

/// Seçili dile göre hukuki metin (L-Aşama 5). Türkçe kaynak metinler (`legal_texts.dart`) DEĞİŞMEDİ;
/// İngilizce yalnızca çeviri taslağıdır. Onay sürümleri (`kvkkNoticeVersion`, sunucuda
/// KVKK_NOTICE_VERSION / EXPLICIT_CONSENT_VERSION) dilden bağımsızdır ve değişmedi.
/// Metinler uygulamaya gömülüdür → internet bağlantısı olmadan da gösterilir.
String kvkkNoticeFor(AppLocalizations l) => isEnglishUi(l) ? kvkkNoticeTextEn : kvkkNoticeText;

String explicitConsentFor(AppLocalizations l) => isEnglishUi(l) ? explicitConsentTextEn : explicitConsentText;

/// Onay kaydına yazılan metin dili ('tr' | 'en'): o anda kullanıcıya gösterilen hukuki metnin dili
/// (`kvkkNoticeFor` / `explicitConsentFor` ile AYNI seçim kuralı). Sunucuda `consents.kvkkNoticeLanguage` ve
/// `consents.explicitConsentLanguage` olarak saklanır; yalnızca kullanıcı bir onay EYLEMİ yaptığında
/// (kutu işaretleme / anahtar değiştirme) yakalanır — sonradan dil değişse de değişmez.
String legalTextLanguage(AppLocalizations l) => isEnglishUi(l) ? 'en' : 'tr';
