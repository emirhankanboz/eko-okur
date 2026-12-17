/// Moderasyon için saf (Firebase'siz, testli) yardımcılar — 2026-11-28. Panel Türkçe kalır.
library;

/// Kitap durumu etiketi. Uygulama yalnızca BİTİRİLMİŞ kitapları kaydeder (ayrı "okunan sayfa"/ilerleme alanı yoktur);
/// bu yüzden durum: Okundu (aktif) / Silindi (kullanıcı) / Silindi (yönetici).
String bookStatusLabel(Map<String, dynamic> book) {
  // Kitap onay sistemi (2026-11-28): bekleyen / reddedilen / iptal edilen talepler okunmuş kitap değildir.
  final st = book['status'];
  if (st == 'pending' || st == 'rejected' || st == 'cancelled') {
    final l = bookReviewStatusLabel(st as String);
    return book['deleted'] == true ? '$l (listeden kaldırıldı)' : l;
  }
  if (book['deleted'] != true) return 'Okundu';
  if (book['deletedBy'] != 'admin') return 'Silindi (kullanıcı)';
  return book['xpRevoked'] == true ? 'Silindi (yönetici, XP geri alındı)' : 'Silindi (yönetici)';
}

/// XP bilgisi: kazanılan XP; yinelenen kitapsa belirtilir.
String bookXpLabel(Map<String, dynamic> book) {
  final xp = (book['xpAwarded'] as num?)?.toInt() ?? 0;
  if (book['duplicate'] == true) return '$xp XP (yinelenen kitap)';
  return '$xp XP';
}

/// Hesap silme onayı: yazılan kullanıcı adı hesabın kullanıcı adıyla BİREBİR (büyük/küçük harf duyarsız) eşleşmeli,
/// gerekçe 3–200 karakter olmalı ve "geri alınamaz" kutusu işaretlenmeli. Geçerliyse null, değilse Türkçe hata.
String? deleteUserConfirmError({
  required String typedUsername,
  required String username,
  required String reason,
  required bool acknowledged,
}) {
  if (typedUsername.trim().toLowerCase() != username.trim().toLowerCase() || username.trim().isEmpty) {
    return 'Onay için kullanıcı adını (@ olmadan) aynen yazın.';
  }
  final r = reason.trim();
  if (r.length < 3) return 'Gerekçe en az 3 karakter olmalı.';
  if (r.length > 200) return 'Gerekçe en fazla 200 karakter olabilir.';
  if (!acknowledged) return 'İşlemin geri alınamayacağını onaylayın.';
  return null;
}

const reportReasonLabels = <String, String>{
  'inappropriateName': 'Uygunsuz kullanıcı adı / görünen ad',
  'harassment': 'Rahatsız edici davranış',
  'cheating': 'Hile veya kötüye kullanım',
  'other': 'Diğer',
};

const reportResolutionLabels = <String, String>{
  'dismissed': 'Reddedildi (işlem gerekmedi)',
  'actionTaken': 'İşlem yapıldı',
  'accountDeleted': 'Hesap silindi',
};

String reportReasonLabel(String? r) => reportReasonLabels[r] ?? 'Diğer';
String reportResolutionLabel(String? r) => reportResolutionLabels[r] ?? '—';

/// Yönetici kitap silmesinde XP geri alma önizlemesinin (sunucu `adminBookXpPreview`) özeti — 2026-11-28.
/// Miktarlar SUNUCUDAN gelir; panel hesap yapmaz.
String xpRevokePreviewText(Map<String, dynamic> p) {
  final earned = (p['earned'] as num?)?.toInt() ?? 0;
  final rec = (p['recoverable'] as num?)?.toInt() ?? 0;
  final unrec = (p['unrecoverable'] as num?)?.toInt() ?? 0;
  if (earned <= 0) return 'Bu kitap XP kazandırmamış; geri alınacak XP yok.';
  final lines = [
    'Bu kitaptan kazanılan XP: $earned (toplam XP ve sıralamadan düşülür).',
    'Harcanabilir bakiyeden geri alınacak: $rec XP.',
    if (unrec > 0) 'Harcandığı için geri alınamayacak: $unrec XP (bakiye eksiye düşmez; denetim kaydına yazılır).',
  ];
  return lines.join('\n');
}

/// Bekleyen ödül talebi uyarısı (talepler otomatik iptal/iade EDİLMEZ). Talep yoksa null.
String? pendingClaimsWarning(Map<String, dynamic> p) {
  final n = (p['pendingClaims'] as num?)?.toInt() ?? 0;
  if (n <= 0) return null;
  return 'Kullanıcının $n bekleyen ödül talebi var. Talepler otomatik iptal veya iade EDİLMEZ; '
      '"Ödül talepleri" bölümünden ayrıca değerlendirin.';
}

/// Silme sonucu mesajı. [xpRevoke] sunucu yanıtındaki `xpRevoke` (geri alma istenmediyse null).
String bookDeleteResultMessage(Map<String, dynamic>? xpRevoke, {bool alreadyDeleted = false}) {
  if (alreadyDeleted) return 'Kitap zaten silinmişti; hiçbir değişiklik yapılmadı.';
  if (xpRevoke == null) return 'Kitap silindi';
  final rec = (xpRevoke['recovered'] as num?)?.toInt() ?? 0;
  final total = (xpRevoke['revokedTotal'] as num?)?.toInt() ?? 0;
  final unrec = (xpRevoke['unrecovered'] as num?)?.toInt() ?? 0;
  if (total <= 0 && unrec <= 0) return 'Kitap silindi; bu kitap XP kazandırmamıştı.';
  final parts = ['Kitap silindi. Toplam XP\'den $total XP düşüldü; harcanabilir bakiyeden $rec XP geri alındı.'];
  if (unrec > 0) parts.add('$unrec XP harcandığı için geri alınamadı (denetim kaydına yazıldı).');
  return parts.join(' ');
}

// ---------------- Kitap Onayları (2026-11-28) ----------------

/// Yazar adı (eski kayıtlarda bulunmayabilir; uydurulmaz).
String authorLabel(Object? a) {
  final s = '${a ?? ''}'.trim();
  return s.isEmpty ? '— (belirtilmemiş)' : s;
}

String bookReviewStatusLabel(String? s) => switch (s) {
      'pending' => 'Onay bekliyor',
      'approved' => 'Onaylandı',
      'rejected' => 'Reddedildi',
      'cancelled' => 'Kullanıcı iptal etti',
      _ => 'Onaylandı',
    };

/// İnceleme uyarıları: yinelenen kitap (onayda XP vermez) ve yazarsız eski kayıtla belirsiz eşleşme.
List<String> bookReviewWarnings(Map<String, dynamic> b) => [
      if (b['duplicate'] == true)
        'Kullanıcı bu kitabı daha önce eklemiş: onaylanırsa XP verilmez (mevcut kural).',
      if (b['possibleDuplicate'] == true)
        'Olası tekrar: kullanıcının yazar bilgisi olmayan eski bir kaydında aynı başlık var. Otomatik birleştirilmedi; '
            'aynı kitapsa reddedin.',
    ];

/// Onay penceresi metni. XP ve sınır SUNUCUDA hesaplanır; burada yalnızca formül tahmini gösterilir.
String bookApproveConfirmText(Map<String, dynamic> b) {
  final base = (b['baseXp'] as num?)?.toInt() ?? 0;
  return '"${b['title']}" onaylanınca okuma kaydı olur ve mevcut kurallar uygulanır: tahmini taban XP $base '
      '(günlük kitap XP sınırı kullanıcının GÖNDERİM gününe göre uygulanır; gerçek miktar sunucuda belirlenir). '
      'İşlem denetim kaydına yazılır.';
}

String bookReviewResultMessage(String decision, Map<String, dynamic> r) {
  if (r['alreadyDecided'] == true) return 'Bu talep zaten sonuçlanmış; değişiklik yapılmadı.';
  if (decision == 'reject') return 'Kitap reddedildi.';
  final xp = (r['xpAwarded'] as num?)?.toInt() ?? 0;
  return 'Kitap onaylandı: $xp XP verildi.';
}
