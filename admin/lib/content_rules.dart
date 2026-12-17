/// İki dilli içerik (yarışma soruları + market ödülleri) için SAF kurallar: doğrulama, Türkçe değişince
/// İngilizce çevirinin güncelliği, Firestore'a yazılacak alanlar ve eş zamanlı stok güvenliği.
///
/// Firebase'e bağımlı değildir (widget/birim testleri doğrudan kullanır). Yazma mimarisi değişmedi:
/// panel Firestore'a doğrudan yazar, `firestore.rules` yalnızca yöneticiye izin verir. Buradaki sınırlar
/// (metin 5–500, seçenek ≤200, ad ≤80, açıklama ≤500, soru açıklaması ≤1000) Firestore kurallarındaki
/// iki dilli içerik doğrulamasıyla AYNIDIR (PROJECT_HANDOFF.md §0.3.5).
library;

/// Mobil uygulamayla aynı kategori kimlikleri (functions/src/config.ts QUIZ_CATEGORIES).
const quizCategories = {
  'environment': 'Çevre ve Sürdürülebilirlik',
  'literature': 'Kitaplar ve Edebiyat',
  'general': 'Genel Kültür',
};

/// Mobil uygulamadaki `rewardIcons` anahtarları (boş = varsayılan hediye ikonu).
const rewardIconOptions = {
  'bag': 'Çanta',
  'tree': 'Fidan',
  'pet': 'Patili dostlar',
};

const _optionLetters = ['A', 'B', 'C', 'D'];
String optionLetter(int i) => _optionLetters[i];

String _t(Object? v) => v is String ? v.trim() : '';
List<String> _list4(Object? v) {
  final l = v is List ? v : const [];
  return [for (var i = 0; i < 4; i++) i < l.length && l[i] is String ? (l[i] as String).trim() : ''];
}

// ============================================================================
// Yarışma soruları
// ============================================================================

class QuestionDraft {
  String category;
  String text;
  List<String> options;
  String textEn;
  List<String> optionsEn;
  int correctIndex;
  String explanation;
  bool published;

  QuestionDraft({
    required this.category,
    required this.text,
    required this.options,
    required this.textEn,
    required this.optionsEn,
    required this.correctIndex,
    required this.explanation,
    required this.published,
  });

  factory QuestionDraft.empty({String category = 'environment'}) => QuestionDraft(
        category: category,
        text: '',
        options: List.filled(4, ''),
        textEn: '',
        optionsEn: List.filled(4, ''),
        correctIndex: 0,
        explanation: '',
        published: false,
      );

  /// Mevcut belgeden (İngilizcesi eksik eski belgeler dahil) form taslağı.
  factory QuestionDraft.fromDoc(Map<String, dynamic> d, {String fallbackCategory = 'environment'}) {
    final cat = d['category'];
    final ci = d['correctIndex'];
    return QuestionDraft(
      category: cat is String && quizCategories.containsKey(cat) ? cat : fallbackCategory,
      text: _t(d['text']),
      options: _list4(d['options']),
      textEn: _t(d['text_en']),
      optionsEn: _list4(d['options_en']),
      correctIndex: ci is num && ci >= 0 && ci <= 3 ? ci.toInt() : 0,
      explanation: _t(d['explanation']),
      published: d['published'] == true,
    );
  }

  QuestionDraft copy() => QuestionDraft(
        category: category,
        text: text,
        options: [...options],
        textEn: textEn,
        optionsEn: [...optionsEn],
        correctIndex: correctIndex,
        explanation: explanation,
        published: published,
      );
}

/// Belgede geçerli (eksiksiz) İngilizce içerik var mı? Liste rozetleri ve mobil uygulamanın geri dönüş
/// kararıyla aynı ölçüt: metin + Türkçe ile aynı sayıda dolu seçenek.
bool questionHasEnglish(Map<String, dynamic> d) {
  final t = d['text_en'];
  final o = d['options_en'];
  final tr = d['options'];
  return t is String &&
      t.trim().isNotEmpty &&
      o is List &&
      tr is List &&
      o.length == tr.length &&
      o.every((x) => x is String && x.trim().isNotEmpty);
}

/// Alan bazlı doğrulama hatası (Türkçe mesaj). Anahtarlar: `text`, `option0..3`, `textEn`,
/// `optionEn0..3`, `category`, `correct`, `staleConfirm`.
typedef FieldErrors = Map<String, String>;

FieldErrors validateQuestion(QuestionDraft q, {QuestionDraft? original, bool staleConfirmed = false}) {
  final e = <String, String>{};
  void text(String key, String v, String label) {
    if (v.trim().isEmpty) {
      e[key] = '$label zorunludur.';
    } else if (v.trim().length < 5) {
      e[key] = '$label en az 5 karakter olmalıdır.';
    } else if (v.trim().length > 500) {
      e[key] = '$label en fazla 500 karakter olabilir.';
    }
  }

  void options(String prefix, List<String> opts, String lang) {
    final seen = <String, int>{};
    for (var i = 0; i < 4; i++) {
      final v = i < opts.length ? opts[i].trim() : '';
      if (v.isEmpty) {
        e['$prefix$i'] = '$lang ${optionLetter(i)} seçeneği zorunludur.';
      } else if (v.length > 200) {
        e['$prefix$i'] = '$lang ${optionLetter(i)} seçeneği en fazla 200 karakter olabilir.';
      } else {
        final k = v.toLowerCase();
        if (seen.containsKey(k)) {
          e['$prefix$i'] = '$lang ${optionLetter(i)} seçeneği ${optionLetter(seen[k]!)} seçeneğiyle aynı olamaz.';
        } else {
          seen[k] = i;
        }
      }
    }
  }

  if (!quizCategories.containsKey(q.category)) e['category'] = 'Geçerli bir kategori seçin.';
  if (q.explanation.trim().length > 1000) e['explanation'] = 'Açıklama en fazla 1000 karakter olabilir.';
  if (q.correctIndex < 0 || q.correctIndex > 3) e['correct'] = 'Doğru cevabı seçin.';
  text('text', q.text, 'Türkçe soru metni');
  options('option', q.options, 'Türkçe');
  text('textEn', q.textEn, 'İngilizce soru metni');
  options('optionEn', q.optionsEn, 'İngilizce');
  if (original != null && staleQuestionFields(original, q).isNotEmpty && !staleConfirmed) {
    e['staleConfirm'] = 'Türkçe içerik değişti; İngilizce karşılığını kontrol edip onaylayın.';
  }
  return e;
}

/// Türkçesi değiştiği hâlde İngilizce karşılığı DEĞİŞMEYEN alanlar (ör. `Soru metni`, `B seçeneği`).
/// Yalnızca orijinalde İngilizce varsa anlamlıdır (eski belgede İngilizce zaten yeni girilir).
List<String> staleQuestionFields(QuestionDraft original, QuestionDraft current) {
  final hadEnglish = original.textEn.trim().isNotEmpty || original.optionsEn.any((o) => o.trim().isNotEmpty);
  if (!hadEnglish) return const [];
  final out = <String>[];
  if (original.text.trim() != current.text.trim() && original.textEn.trim() == current.textEn.trim()) {
    out.add('Soru metni');
  }
  for (var i = 0; i < 4; i++) {
    if (original.options[i].trim() != current.options[i].trim() &&
        original.optionsEn[i].trim() == current.optionsEn[i].trim()) {
      out.add('${optionLetter(i)} seçeneği');
    }
  }
  return out;
}

/// Firestore'a yazılacak alanlar (`createdAt`/`updatedAt` sayfada eklenir). Türkçe yapı aynen korunur;
/// İngilizce mevcut `text_en`/`options_en` alanlarına yazılır; seçenek sırası iki dilde aynıdır.
Map<String, dynamic> questionPayload(QuestionDraft q) => {
      'category': q.category,
      'text': q.text.trim(),
      'options': [for (final o in q.options) o.trim()],
      'text_en': q.textEn.trim(),
      'options_en': [for (final o in q.optionsEn) o.trim()],
      'correctIndex': q.correctIndex,
      'explanation': q.explanation.trim().isEmpty ? null : q.explanation.trim(),
      'published': q.published,
    };

// ============================================================================
// Market ödülleri
// ============================================================================

class RewardDraft {
  String name;
  String description;
  String nameEn;
  String descriptionEn;
  String priceXp; // form metni
  String stock; // form metni; boş = sınırsız
  String icon; // '' = varsayılan
  bool active;

  RewardDraft({
    required this.name,
    required this.description,
    required this.nameEn,
    required this.descriptionEn,
    required this.priceXp,
    required this.stock,
    required this.icon,
    required this.active,
  });

  factory RewardDraft.empty() => RewardDraft(
      name: '', description: '', nameEn: '', descriptionEn: '', priceXp: '', stock: '', icon: '', active: false);

  factory RewardDraft.fromDoc(Map<String, dynamic> d) => RewardDraft(
        name: _t(d['name']),
        description: _t(d['description']),
        nameEn: _t(d['name_en']),
        descriptionEn: _t(d['description_en']),
        priceXp: d['priceXp'] is num ? '${(d['priceXp'] as num).toInt()}' : '',
        stock: d['stock'] is num ? '${(d['stock'] as num).toInt()}' : '',
        icon: d['icon'] is String && rewardIconOptions.containsKey(d['icon']) ? d['icon'] as String : '',
        active: d['active'] == true,
      );

  RewardDraft copy() => RewardDraft(
        name: name,
        description: description,
        nameEn: nameEn,
        descriptionEn: descriptionEn,
        priceXp: priceXp,
        stock: stock,
        icon: icon,
        active: active,
      );

  int? get priceValue => int.tryParse(priceXp.trim());

  /// null = sınırsız.
  int? get stockValue => stock.trim().isEmpty ? null : int.tryParse(stock.trim());
}

bool rewardHasEnglish(Map<String, dynamic> d) {
  final n = d['name_en'];
  final s = d['description_en'];
  return n is String && n.trim().isNotEmpty && s is String && s.trim().isNotEmpty;
}

FieldErrors validateReward(RewardDraft r, {RewardDraft? original, bool staleConfirmed = false}) {
  final e = <String, String>{};
  void req(String key, String v, String label, int max) {
    if (v.trim().isEmpty) {
      e[key] = '$label zorunludur.';
    } else if (v.trim().length > max) {
      e[key] = '$label en fazla $max karakter olabilir.';
    }
  }

  req('name', r.name, 'Türkçe ödül adı', 80);
  req('description', r.description, 'Türkçe açıklama', 500);
  req('nameEn', r.nameEn, 'İngilizce ödül adı', 80);
  req('descriptionEn', r.descriptionEn, 'İngilizce açıklama', 500);
  final p = r.priceValue;
  if (p == null || p <= 0 || p > 1000000) e['priceXp'] = 'XP maliyeti 1–1.000.000 arası tam sayı olmalıdır.';
  if (r.stock.trim().isNotEmpty) {
    final s = int.tryParse(r.stock.trim());
    if (s == null || s < 0) e['stock'] = 'Stok 0 veya daha büyük tam sayı olmalıdır (boş = sınırsız).';
  }
  if (original != null && staleRewardFields(original, r).isNotEmpty && !staleConfirmed) {
    e['staleConfirm'] = 'Türkçe içerik değişti; İngilizce karşılığını kontrol edip onaylayın.';
  }
  return e;
}

List<String> staleRewardFields(RewardDraft original, RewardDraft current) {
  final hadEnglish = original.nameEn.trim().isNotEmpty || original.descriptionEn.trim().isNotEmpty;
  if (!hadEnglish) return const [];
  final out = <String>[];
  if (original.name.trim() != current.name.trim() && original.nameEn.trim() == current.nameEn.trim()) {
    out.add('Ödül adı');
  }
  if (original.description.trim() != current.description.trim() &&
      original.descriptionEn.trim() == current.descriptionEn.trim()) {
    out.add('Açıklama');
  }
  return out;
}

/// Yeni ödül belgesi (`createdAt`/`updatedAt` sayfada eklenir).
Map<String, dynamic> rewardCreatePayload(RewardDraft r, {required int order}) => {
      'name': r.name.trim(),
      'description': r.description.trim(),
      'name_en': r.nameEn.trim(),
      'description_en': r.descriptionEn.trim(),
      'priceXp': r.priceValue,
      'stock': r.stockValue,
      'icon': r.icon.isEmpty ? null : r.icon,
      'active': r.active,
      'order': order,
    };

/// Eş zamanlı stok değişikliğine karşı güncelleme planı.
class RewardUpdatePlan {
  /// Yazılacak alanlar (`updatedAt` sayfada eklenir). [conflict] doluysa yazılmaz.
  final Map<String, dynamic> patch;

  /// Yönetici stoku değiştirmek istediği sırada stok başka bir işlemle (ör. talep) değiştiyse dolu.
  final String? conflict;

  const RewardUpdatePlan(this.patch, this.conflict);
}

/// [loadedStock]: form açıldığında belgedeki stok; [currentStock]: transaction içinde okunan güncel stok.
/// Yönetici stok alanını DEĞİŞTİRMEDİYSE patch'e `stock` HİÇ girmez → bu sırada gerçekleşen talep
/// düşüşleri korunur. Değiştirdiyse ve stok bu arada değiştiyse yazılmaz (çakışma mesajı döner).
RewardUpdatePlan planRewardUpdate({
  required RewardDraft form,
  required int? loadedStock,
  required int? currentStock,
}) {
  final patch = <String, dynamic>{
    'name': form.name.trim(),
    'description': form.description.trim(),
    'name_en': form.nameEn.trim(),
    'description_en': form.descriptionEn.trim(),
    'priceXp': form.priceValue,
    'icon': form.icon.isEmpty ? null : form.icon,
    'active': form.active,
  };
  final wanted = form.stockValue;
  if (wanted != loadedStock) {
    if (currentStock != loadedStock) {
      return RewardUpdatePlan(
        const {},
        'Stok siz düzenlerken değişti (açtığınızda: ${loadedStock ?? 'sınırsız'}, şimdi: '
        '${currentStock ?? 'sınırsız'}). Yeni değeri kontrol edip tekrar kaydedin.',
      );
    }
    patch['stock'] = wanted;
  }
  return RewardUpdatePlan(patch, null);
}

/// Firestore/ağ hatası → Türkçe, teknik ayrıntısız mesaj (panel Türkçe kalır).
String adminSaveErrorMessage(Object e) {
  final s = '$e';
  if (s.contains('permission-denied') || s.contains('PERMISSION_DENIED')) {
    return 'Kaydedilemedi: bu işlem için yönetici yetkisi gerekli.';
  }
  if (s.contains('unavailable') || s.contains('network') || s.contains('deadline-exceeded')) {
    return 'Kaydedilemedi: sunucuya ulaşılamadı. Bağlantınızı kontrol edip tekrar deneyin.';
  }
  return 'Kaydedilemedi. Bilgileriniz formda korunuyor; lütfen tekrar deneyin.';
}
