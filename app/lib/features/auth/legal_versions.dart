import '../../core/content_l10n.dart';
import '../../core/l10n.dart';
import 'legal_texts.dart';
import 'terms_texts_draft.dart';

/// T-1 / T-2 (2026-11-30): istemcideki hukuki sürüm aynası. Sunucudaki tek doğru kaynak
/// `functions/src/lib/legalVersions.ts` (`ACTIVE_LEGAL`); iki taraf `legal_versions_test.dart` ile karşılaştırılır.
///
/// Kullanım koşulları HUKUKÇU ONAYI ALMADIĞI için YÜRÜRLÜKTE DEĞİL → `activeTermsVersion = null`: kayıt ekranında
/// koşul kutusu GÖSTERİLMEZ, sunucu koşul kabulü İSTEMEZ ve KAYDETMEZ. Etkinleştirme ayrı onayla ve iki tarafta birlikte.
const String? activeTermsVersion = null;

/// K4 (2026-12-03): koşul sürüm modeli (sunucu `ACTIVE_LEGAL.terms.seq` / `requiredSeq` aynası). Sürüm kimlikleri ALFABETİK
/// karşılaştırılmaz; yalnızca tam sayı sıra numarası kullanılır. `requiredTermsSeq` = son ESASLI sürümün sıra numarası;
/// esaslı olmayan (yazım/biçim) sürümde artmaz → yeniden kabul istenmez. null = koşullar yürürlükte değil (bugün).
const int? activeTermsSeq = null;
const int? requiredTermsSeq = null;

/// Esaslı değişikliğin önceden bildirimi (yürürlüğe girecek sürüm; yalnızca bilgi). Bildirim süresi hukuken belirlenmediği
/// için kodda süre yoktur. Sunucu aynası `TERMS_UPCOMING`. Bugün YOK.
class UpcomingTerms {
  final String version;
  final int seq;
  final String effectiveDate;
  final bool material;
  const UpcomingTerms({required this.version, required this.seq, required this.effectiveDate, required this.material});
}

const UpcomingTerms? upcomingTerms = null;

/// Kullanıcı son esaslı koşul sürümünü kabul etmiş mi? Yalnızca SUNUCUNUN yazdığı `consents.termsSeq` kullanılır (istemci
/// bu alanı yazamaz — güvenlik kuralı); eşik null ise (koşullar yürürlükte değil) daima true.
bool termsAcceptedFor(Map<String, dynamic>? consents, int? requiredSeq) {
  if (requiredSeq == null) return true;
  final v = consents?['termsSeq'];
  return v is int && v >= requiredSeq;
}

/// Taslak koşulların sürüm kimliği (yalnızca testlerde; yürürlükte değil).
const termsDraftVersion = '2026-12-draft';

/// Yürürlükteki aydınlatma ve açık rıza sürümü (sunucuda `KVKK_NOTICE_VERSION` / `EXPLICIT_CONSENT_VERSION`).
const activeKvkkNoticeVersion = kvkkNoticeVersion;
const activeExplicitConsentVersion = '2026-11-v1';

/// Seçili dile göre koşul metni (taslak; çevrimdışı).
String termsTextFor(AppLocalizations l) => isEnglishUi(l) ? termsDraftTextEn : termsDraftTextTr;

/// Kullanıcının güncel `consents` kaydına göre bekleyen hukuki işlemler (sunucudaki `legalStatus` ile AYNI kural).
/// Aydınlatma ve koşullar ZORUNLU yeniden bilgilendirme; açık rıza yalnızca daha önce rıza verilmişse ve İSTEĞE BAĞLI.
class LegalPending {
  final bool noticeUpdate;
  final bool termsUpdate;
  final bool consentReview;
  const LegalPending({this.noticeUpdate = false, this.termsUpdate = false, this.consentReview = false});
  bool get hasRequired => noticeUpdate || termsUpdate;
  bool get isEmpty => !hasRequired && !consentReview;
}

LegalPending legalPendingFor(
  Map<String, dynamic>? consents, {
  String noticeVersion = activeKvkkNoticeVersion,
  String consentVersion = activeExplicitConsentVersion,
  String? termsVersion = activeTermsVersion,
  int? requiredSeq = requiredTermsSeq,
}) {
  final c = consents ?? const <String, dynamic>{};
  return LegalPending(
    noticeUpdate: c['kvkkNoticeVersion'] != noticeVersion,
    // Esaslı olmayan sürümde (eşik değişmedi) yeniden kabul İSTENMEZ.
    termsUpdate: termsVersion != null &&
        (requiredSeq != null ? !termsAcceptedFor(c, requiredSeq) : c['termsVersion'] != termsVersion),
    consentReview: c['explicitConsent'] == true && c['explicitConsentVersion'] != consentVersion,
  );
}
