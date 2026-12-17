/// Resmî destek e-postası (kullanıcı kararı, 2026-12-03) — TEK KAYNAK. Dart taslakları bu sabiti kullanır; web sayfası
/// üreticileri (`scripts/build_legal_pages.py`, `scripts/build_terms_dart.py`) değeri bu satırdan okur; düz metin/Markdown
/// kaynaklarındaki adresin bununla birebir aynı olduğu `app/test/support_email_consistency_test.dart` ile denetlenir.
const kSupportEmail = 'support@eko-okur.invalid';

/// T-8 / T-9 (2026-11-30): MERKEZİ hukuki yayın yapılandırması — tek doğru kaynak.
///
/// Hiçbir değer UYDURULMAZ: henüz belirlenmemiş her bilgi `null`. Uygulama eksik bilgiyi çalışan bir iletişim kanalı gibi
/// GÖSTERMEZ ve yayımlanmamış sayfaya bağlantı OLUŞTURMAZ (ilgili satır "henüz yayımlanmadı" olarak pasif görünür).
/// Üretim dağıtımından önce `scripts/legal-release-check.js` (T-9) bu dosyayı okur: alanlardan biri eksikse, sayfalar
/// yayımlanmadı olarak işaretliyse veya yetkili yayın onayı kaydedilmemişse dağıtım ENGELLENİR.
///
/// Doldurma (yayınlama türü kararı + hukukçu onayı sonrası, ayrı onayla): değerleri yazın, `legalPagesPublished`'ı yalnızca
/// sayfalar gerçek Hosting'de TASLAK uyarısı olmadan yayındaysa `true` yapın.
class LegalConfig {
  final String? dataControllerName;
  final String? dataControllerAddress;
  final String? supportEmail;

  /// Hosting kök adresi (yalnızca `https://`), ör. gerçek proje Hosting alanı. Yayına alınmadan null.
  final String? hostingBaseUrl;

  /// `/gizlilik`, `/kullanim-kosullari`, `/hesap-silme` sayfaları gerçek Hosting'de yürürlükteki metinle yayında mı?
  final bool legalPagesPublished;

  const LegalConfig({
    this.dataControllerName,
    this.dataControllerAddress,
    this.supportEmail,
    this.hostingBaseUrl,
    this.legalPagesPublished = false,
  });

  /// Bugünkü (gerçek) yapılandırma: yalnızca destek e-postası belirlendi (2026-12-03); diğerleri kullanıcı sağlayınca.
  static const current = LegalConfig(
    dataControllerName: null,
    dataControllerAddress: null,
    supportEmail: kSupportEmail,
    hostingBaseUrl: null,
    legalPagesPublished: false,
  );

  /// İtiraz süresi ve yanıt hedefi (kullanıcı kararı, 2026-11-30). Yasal hakları sınırlamaz.
  static const appealWindowDays = 30;
  static const appealResponseBusinessDays = 7;

  static final _email = RegExp(r'^[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)*\.[A-Za-z]{2,}$');

  /// Geçerli, yer tutucu olmayan destek e-postası için `mailto:`; aksi hâlde null (kanal gösterilmez).
  Uri? supportMailUri() {
    final e = supportEmail?.trim();
    if (e == null || e.isEmpty || !_email.hasMatch(e) || _looksPlaceholder(e)) return null;
    return Uri(scheme: 'mailto', path: e);
  }

  /// Yayımlanmış hukuki sayfanın güvenli adresi (yalnızca https, yalnızca yapılandırılmış alan, sabit yol); aksi hâlde null.
  Uri? pageUri(String path) {
    if (!legalPagesPublished) return null;
    final base = Uri.tryParse(hostingBaseUrl?.trim() ?? '');
    if (base == null || base.scheme != 'https' || base.host.isEmpty || _looksPlaceholder(base.host)) return null;
    if (!const {'/gizlilik', '/kullanim-kosullari', '/hesap-silme'}.contains(path)) return null;
    return base.replace(path: path, query: null, fragment: null);
  }

  static bool _looksPlaceholder(String v) =>
      v.contains('[') || v.contains(']') || RegExp(r'ornek|example|localhost|127\.0\.0\.1|demo-', caseSensitive: false).hasMatch(v);
}
