/// Basit uygunsuz ad filtresi — sunucudaki `functions/src/lib/nameFilter.ts`'in BİREBİR kopyası (2026-11-28).
///
/// Asıl doğrulama SUNUCUDADIR (kayıt, kullanıcı adı kontrolü, profil güncelleme); bu kopya yalnızca formda anında
/// anlaşılır hata göstermek içindir. Listeler ve normalleştirme sunucuyla aynı tutulur (`name_filter_test.dart`
/// TS dosyasını okuyarak karşılaştırır). Mevcut hesaplara otomatik işlem YAPILMAZ.
library;

const List<String> nameFilterSubstringTerms = [
  // Türkçe
  'orospu', 'orosbu', 'siktir', 'sikerim', 'sikeyim', 'yarrak', 'amcik', 'pezevenk', 'kahpe',
  'kaltak', 'yavsak', 'serefsiz', 'fahise', 'dalyarak', 'gavat', 'tasak', 'ananisik', 'ananiskm',
  // İngilizce
  'fuck', 'bitch', 'asshole', 'bastard', 'pussy', 'nigger', 'nigga', 'whore', 'porn', 'hitler', 'motherf',
];

const List<String> nameFilterTokenTerms = [
  // Türkçe
  'sik', 'sikis', 'sikik', 'amk', 'aq', 'pic', 'ibne', 'pust', 'yarak', 'gerizekali', 'salak', 'aptal',
  // İngilizce
  'shit', 'cunt', 'dick', 'cock', 'slut', 'rape', 'sex', 'nazi', 'fag', 'tits',
];

const _trMap = {'ı': 'i', 'İ': 'i', 'ş': 's', 'ğ': 'g', 'ü': 'u', 'ö': 'o', 'ç': 'c', 'â': 'a', 'î': 'i', 'û': 'u'};
const _leet = {'0': 'o', '1': 'i', '3': 'e', '4': 'a', '5': 's', '7': 't', '8': 'b', '@': 'a', r'$': 's', '!': 'i'};

String normalizeName(String input) {
  final lower = input.replaceAll('I', 'ı').replaceAll('İ', 'i').toLowerCase();
  final b = StringBuffer();
  for (final ch in lower.split('')) {
    b.write(_trMap[ch] ?? _leet[ch] ?? ch);
  }
  return b.toString();
}

String _collapse(String s) => s.replaceAllMapped(RegExp(r'(.)\1+'), (m) => m[1]!);

/// Ad uygunsuz bir ifade içeriyor mu?
bool isInappropriateName(String input) {
  final tokens = normalizeName(input).split(RegExp(r'[^a-z]+')).where((t) => t.isNotEmpty).toList();
  final joined = tokens.join();
  for (final v in {joined, _collapse(joined)}) {
    if (nameFilterSubstringTerms.any(v.contains)) return true;
  }
  final tokenSet = {...tokens, ...tokens.map(_collapse), joined, _collapse(joined)};
  return nameFilterTokenTerms.any(tokenSet.contains);
}
