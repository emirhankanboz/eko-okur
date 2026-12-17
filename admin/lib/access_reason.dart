import 'package:flutter/material.dart';

/// Yönetici e-posta erişimi gerekçesi (2026-11-27). Gerekçe `adminAudit` denetim kaydına AYNEN yazılır ve kayıt
/// değiştirilemez; bu yüzden kişisel/hassas veri yazılmaması için uyarı gösterilir. Sınırlar sunucudaki
/// `adminGetUserEmail` doğrulamasıyla (str(reason, 3, 200)) AYNIDIR.
const accessReasonMin = 3;
const accessReasonMax = 200;

const accessReasonWarning =
    'Gerekçeye kişisel veya hassas bilgi (ad-soyad, adres, telefon, sağlık vb.) yazmayın; yalnızca erişim amacını '
    'kısaca belirtin (ör. "Ödül teslimatı"). Bu metin denetim kaydında saklanır; ilgili hesap silinirse açıklama '
    'kaldırılır, seçilen kategori korunur.';

/// K10 (2026-12-03): yapılandırılmış gerekçe KATEGORİLERİ — sunucudaki `ADMIN_REASON_CODES` ile AYNI kodlar
/// (`functions/src/lib/auditRedaction.ts`; tutarlılık testi `admin/test/reason_codes_test.dart`). Kategori hesap silmede
/// korunur; kişisel veri içerebilen serbest açıklama kaldırılır. Seçilmezse kategori KAYDEDİLMEZ (uydurulmaz).
const adminReasonCodes = <String, List<(String, String)>>{
  'delete_user': [
    ('userRequest', 'Kullanıcının talebi'),
    ('inappropriateName', 'Uygunsuz ad'),
    ('harassment', 'Taciz / rahatsız etme'),
    ('cheating', 'Hile'),
    ('repeatedViolations', 'Tekrarlanan ihlal'),
    ('other', 'Diğer'),
  ],
  'delete_book': [
    ('fakeRecord', 'Sahte kayıt'),
    ('duplicateRecord', 'Yinelenen kayıt'),
    ('invalidInfo', 'Hatalı bilgi'),
    ('inappropriateContent', 'Uygunsuz içerik'),
    ('other', 'Diğer'),
  ],
  'reject_book': [
    ('fakeRecord', 'Sahte kayıt'),
    ('duplicateRecord', 'Yinelenen kayıt'),
    ('invalidInfo', 'Hatalı bilgi'),
    ('inappropriateContent', 'Uygunsuz içerik'),
    ('other', 'Diğer'),
  ],
  'view_email': [
    ('rewardDelivery', 'Ödül teslimatı'),
    ('accountDeletionNotice', 'Hesap silme bildirimi'),
    ('bookDeletionNotice', 'Kitap silme bildirimi'),
    ('supportRequest', 'Destek talebi'),
    ('legalRequest', 'Hukuki / KVKK başvurusu'),
    ('other', 'Diğer'),
  ],
};

/// Kategori kodunun Türkçe etiketi (bilinmiyorsa kodun kendisi; null → null).
String? reasonCodeLabel(String action, String? code) {
  if (code == null) return null;
  for (final (c, label) in adminReasonCodes[action] ?? const <(String, String)>[]) {
    if (c == code) return label;
  }
  for (final list in adminReasonCodes.values) {
    for (final (c, label) in list) {
      if (c == code) return label;
    }
  }
  return code;
}

/// Kategori + açıklama doğrulaması (sunucudaki `freeTextRequired` ile aynı kural): kategori yoksa veya "Diğer" ise açıklama
/// ZORUNLU; kategori yeterliyse açıklama isteğe bağlı (yazılırsa yine 3–200 karakter).
String? reasonWithCodeError(String raw, String? code) {
  if (code == null || code == 'other') return accessReasonError(raw);
  if (raw.trim().isEmpty) return null;
  return accessReasonError(raw);
}

/// Kategori seçimi (isteğe bağlı; boş bırakılırsa kategori kaydedilmez).
class ReasonCodeField extends StatelessWidget {
  final String action;
  final String? value;
  final ValueChanged<String?> onChanged;
  const ReasonCodeField({super.key, required this.action, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final codes = adminReasonCodes[action] ?? const <(String, String)>[];
    return DropdownButtonFormField<String?>(
      key: Key('reason-code-$action'),
      initialValue: value,
      isExpanded: true,
      decoration: const InputDecoration(labelText: 'Gerekçe kategorisi'),
      items: [
        const DropdownMenuItem<String?>(value: null, child: Text('Seçilmedi')),
        for (final (code, label) in codes) DropdownMenuItem<String?>(value: code, child: Text(label)),
      ],
      onChanged: onChanged,
    );
  }
}

/// T-4 (2026-11-30): kitap silme gerekçesi KULLANICIYA da gösterilir (uygulama içi bildirim). Sunucu kullanıcı kopyasında
/// e-posta, web adresi ve 7+ haneli numaraları gizler; yine de kişisel bilgi yazılmamalıdır.
const bookDeleteReasonWarning =
    'Bu gerekçe kullanıcıya uygulama içi bildirimde GÖSTERİLİR. Kişisel veya hassas bilgi yazmayın; kuralı kısaca '
    'belirtin (ör. "Aynı kitap iki kez eklenmiş"). Denetim kaydında değiştirilemez biçimde saklanır.';

/// Geçersizse Türkçe hata metni, geçerliyse null. Boşluklar kırpılarak denetlenir (sunucuya da kırpılmış gönderilir).
String? accessReasonError(String raw) {
  final s = raw.trim();
  if (s.length < accessReasonMin) return 'Gerekçe en az $accessReasonMin karakter olmalı.';
  if (s.length > accessReasonMax) return 'Gerekçe en fazla $accessReasonMax karakter olabilir.';
  return null;
}
