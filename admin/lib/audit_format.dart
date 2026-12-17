import 'access_reason.dart';

/// Denetim günlüğü satırı biçimlendirmesi (2026-12-03). Redakte edilmiş kayıtlar (hesap silindiğinde kişisel veriler
/// kaldırılmış, `redacted: true`) ve yapılandırılmış gerekçe kategorileri anlaşılır gösterilir. Redaksiyon kayıtları
/// (`adminAuditRedactions`) istemciye kapalıdır; burada yalnızca denetim kaydının kendi alanları kullanılır.
const auditActionLabels = <String, String>{
  'view_email': 'E-posta görüntüleme',
  'view_proof': 'Teslim kanıtı görüntüleme',
  'orphan_proof': 'Sahipsiz kanıt kaydı',
  'claim_completed': 'Ödül talebi tamamlandı',
  'claim_rejected': 'Ödül talebi reddedildi',
  'grant_admin': 'Yönetici yetkisi verildi',
  'revoke_admin': 'Yönetici yetkisi kaldırıldı',
  'bootstrap': 'İlk kurulum',
  'delete_book': 'Kitap silme',
  'approve_book': 'Kitap onayı',
  'reject_book': 'Kitap reddi',
  'delete_user': 'Hesap silme',
  'resolve_report': 'Şikâyet sonuçlandırma',
  'view_xp_breakdown': 'XP kaynakları görüntüleme',
};

class AuditEntryView {
  final String title;
  final String subtitle;
  final bool redacted;
  const AuditEntryView(this.title, this.subtitle, this.redacted);
}

AuditEntryView formatAuditEntry(Map<String, dynamic> d, String Function(dynamic) fmtTime) {
  final action = '${d['action'] ?? ''}';
  final label = auditActionLabels[action] ?? action;
  final redacted = d['redacted'] == true;
  final target = '${d['target'] ?? ''}';
  final shownTarget = redacted && target.startsWith('deleted_') ? 'silinmiş kullanıcı (takma kimlik)' : target;
  final code = d['reasonCode'] as String?;
  final parts = <String>[
    fmtTime(d['at']),
    'yönetici: ${d['adminUid'] ?? '-'}',
    if (code != null) 'kategori: ${reasonCodeLabel(action, code)}',
    if (code == null && redacted) 'kategori: kaydedilmemiş',
    if (d['reason'] != null) 'gerekçe: ${d['reason']}',
    if (d['note'] != null) 'not: ${d['note']}',
    if (redacted) 'Hesap silindi: kişisel bilgiler ve serbest açıklama kaldırıldı',
  ];
  return AuditEntryView('$label → $shownTarget', parts.join(' · '), redacted);
}
