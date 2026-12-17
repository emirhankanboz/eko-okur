import 'l10n.dart';

/// L-Aşama 4: sunucudan/Firestore'dan gelen iki dilli içeriğin (soru, ödül) seçili dile göre gösterimi.
///
/// Türkçe alanlar (`text`, `options`, `name`, `description`) her zaman kaynaktır. İngilizce arayüzde
/// geriye uyumlu `*_en` alanları yalnızca EKSİKSİZSE kullanılır; aksi hâlde Türkçe gösterilir.
/// Seçeneklerin SIRASI iki dilde aynıdır → cevap indeksi dil bağımsızdır (sunucuya giden değer değişmez).

bool isEnglishUi(AppLocalizations l) => l.localeName.startsWith('en');

/// Soru metni + seçenekleri (seçili dilde; İngilizce eksik/bozuksa Türkçe).
({String text, List<String> options}) localizedQuestion(Map<String, dynamic> q, AppLocalizations l) {
  final text = q['text'] as String? ?? '';
  final options = [for (final o in (q['options'] as List? ?? const [])) '$o'];
  if (isEnglishUi(l)) {
    final t = q['text_en'];
    final o = q['options_en'];
    if (t is String &&
        t.trim().isNotEmpty &&
        o is List &&
        o.length == options.length &&
        o.every((x) => x is String && x.trim().isNotEmpty)) {
      return (text: t, options: List<String>.from(o));
    }
  }
  return (text: text, options: options);
}

/// Belgedeki `field` alanının seçili dildeki değeri (`field_en` yalnızca İngilizcede ve doluysa).
String? localizedField(Map<String, dynamic>? data, String field, AppLocalizations l) {
  if (data == null) return null;
  if (isEnglishUi(l)) {
    final en = data['${field}_en'];
    if (en is String && en.trim().isNotEmpty) return en;
  }
  final tr = data[field];
  return tr is String ? tr : null;
}
