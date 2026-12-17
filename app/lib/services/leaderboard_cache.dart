import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

/// Sıralama satırı: herkese açık profil kimliği + alanları.
class LeaderEntry {
  final String uid;
  final Map<String, dynamic> data;
  const LeaderEntry(this.uid, this.data);
}

/// Sıralama önbelleği (D1, 2026-11-28) — gerçek zamanlı dinleyici YERİNE tek seferlik sorgu + bellek önbelleği.
///
/// Neden: `publicProfiles` üzerindeki gerçek zamanlı sıralama dinleyicisi, listedeki HERHANGİ bir kullanıcının XP'si
/// değiştiğinde o an dinleyen HER istemciye okuma ücreti doğurur (çevrimiçi kullanıcı × değişiklik). Burada:
/// - Ekran açılınca bir kez okunur; [ttl] (5 dk) içinde aynı sorgu tekrar okunmaz. 5 dk: sıralama sekmesinde birkaç
///   dakikalık gecikme kabul edilebilir; kullanıcı başına saatte en çok ~12 yenileme (5 veya 50 belge) ile sınırlanır —
///   gerçek zamanlı dinleyicinin aksine maliyet diğer kullanıcıların etkinliğiyle BÜYÜMEZ.
/// - Aynı anda gelen özdeş istekler tek sorguda birleştirilir; ilk 50 tazeyse ilk 5 ondan dilimlenir (ek okuma yok).
/// - KENDİ XP'niz değişince (kazanma/geri alma) yeniden OKUNMAZ: kendi satırınız oturumdaki güncel XP ile yerelde
///   güncellenip liste yeniden sıralanır ([mergeOwn]; sıfır ek okuma). (İlk tasarımdaki "kendi XP'si değişince yeniden oku"
///   kuralı ölçekte gerçek zamanlı dinleyiciden pahalı olabileceği için bırakıldı.) Diğer kullanıcılar en fazla [ttl] eski.
///   Haftalık anahtar `weekKey` içerir (hafta değişince yeni sorgu); kullanıcı değişince ve oturum kapanınca önbellek
///   temizlenir. Elle yenileme en az [minForceGap] aralıkla yapılır (ardışık çekmeler birleşir).
/// - Başarısız sorgu önbelleğe ALINMAZ; varsa son başarılı liste gösterilmeye devam eder.
///
/// Doğruluk düzeltmeleri (D1 doğrulaması, 2026-11-28 akşam):
/// - Haftalık listede kendi satırı TOPLAM XP farkıyla DEĞİL, kendi herkese açık profilinizdeki GERÇEK haftalık XP ile
///   güncellenir ([ownWeekly]: XP'niz değiştiğinde tek belge okuması). Geçmiş haftaya işlenen kitap onayı veya başka
///   haftanın kitabının XP geri alınması toplam XP'yi değiştirir ama bu haftanın XP'sini değiştirmez.
/// - XP'niz AZALDIYSA (geri alma; nadir) liste bir kez yeniden okunur: dolu bir listede (ilk 5/50) listenin dışına düşüp
///   düşmediğiniz önbellekten bilinemez. Yeniden okuma tamamlanana kadar belirsiz satır gösterilmez.
/// - Hesap değişiminden önce başlamış sorgu sonucu yeni hesabın önbelleğine YAZILMAZ (nesil sayacı).
/// - Sıra numarası eşit XP'de aynıdır ([competitionRanks]: 1, 2, 2, 4) — sunucunun eşitlik sırasına bağlı değildir.
/// - İlk 3 paylaşım kartı önbellekten değil, dokunulduğu anda hedefli bir sayım sorgusuyla ([verifyRank]) doğrulanan
///   sırayla oluşturulur; doğrulanamazsa veya sıra 3'ten büyükse kart oluşturulmaz.
class LeaderboardCache {
  LeaderboardCache._();

  static Duration ttl = const Duration(minutes: 5);
  static Duration minForceGap = const Duration(seconds: 15);
  @visibleForTesting
  static DateTime Function() now = DateTime.now;

  /// Test kancası: Firestore yerine kullanılacak sorgu. Uygulamada atanmaz.
  @visibleForTesting
  static Future<List<LeaderEntry>> Function(String? weekKey, int limit)? debugFetch;
  @visibleForTesting
  static int fetchCount = 0;

  static final Map<String, _Entry> _cache = {};
  static final Map<String, Future<List<LeaderEntry>>> _inflight = {};
  static String? _owner;

  /// clear() her çağrıldığında artar; eski nesilden dönen sorgu sonucu önbelleğe yazılmaz.
  static int _generation = 0;

  /// Test kancası: kendi herkese açık profiliniz (haftalık XP) için Firestore yerine. Uygulamada atanmaz.
  @visibleForTesting
  static Future<Map<String, dynamic>?> Function(String uid)? debugFetchOwn;

  /// Test kancası: sıra doğrulama sayımı (sizden YÜKSEK XP'li profil sayısı) için Firestore yerine.
  @visibleForTesting
  static Future<int> Function(String? weekKey, int xp)? debugCountAbove;
  @visibleForTesting
  static int ownFetchCount = 0;
  static final Map<String, Future<int>> _ownWeekly = {};

  static String _key(String? weekKey, int limit) => weekKey == null ? 'all:$limit' : 'w:$weekKey:$limit';

  /// Son başarılı liste (bayat olsa bile) — yükleme sırasında ekranın boş kalmaması için.
  static List<LeaderEntry>? peek({required String uid, String? weekKey, int limit = 50}) {
    if (_owner != uid) return null;
    return _cache[_key(weekKey, limit)]?.items ?? _sliceFrom50(weekKey, limit)?.items;
  }

  /// [weekKey] null → genel (toplam XP); değilse o haftanın sıralaması. [ownXp]: kullanıcının güncel toplam XP'si
  /// (değişmişse kayıt bayattır). [force]: elle yenileme.
  static Future<List<LeaderEntry>> load({
    required String uid,
    required int ownXp,
    String? weekKey,
    int limit = 50,
    bool force = false,
  }) {
    if (_owner != uid) clear(owner: uid);
    final k = _key(weekKey, limit);
    final t = now();
    var e = _cache[k];
    if (e == null) {
      e = _sliceFrom50(weekKey, limit);
      if (e != null) _cache[k] = e; // dilim kalıcı tutulur → aynı Future nesnesi (gereksiz yeniden çizim yok)
    }
    final slice = _sliceFrom50(weekKey, limit);
    if (e != null && slice != null && slice.at.isAfter(e.at)) {
      e = slice; // daha yeni ilk 50'den dilim (ek okuma yok)
      _cache[k] = e;
    }
    // XP'niz azaldıysa (geri alma) önbellek belirsizdir → bir kez yeniden oku (ownXp yeni kayda yazılır; döngü yok).
    final decreased = e != null && ownXp < e.ownXp;
    final fresh = e != null && t.difference(e.at) < ttl && !decreased;
    final forceAllowed = e == null || t.difference(e.at) >= minForceGap;
    if (fresh && !(force && forceAllowed)) return e.future;
    final running = _inflight[k];
    if (running != null) return running;
    final gen = _generation;
    final f = _fetch(weekKey, limit).then((items) {
      if (gen != _generation) return items; // hesap değişti / oturum kapandı: başkasının önbelleğine yazma
      _cache[k] = _Entry(items, now(), ownXp);
      if (weekKey != null) _cache.removeWhere((key, _) => key.startsWith('w:') && !key.startsWith('w:$weekKey:'));
      return items;
    }).whenComplete(() {
      _inflight.remove(k); // (dönüş değeri kullanılmaz: kaldırılan Future'ı beklemek kilitlenme yaratırdı)
    });
    _inflight[k] = f;
    return f;
  }

  static _Entry? _sliceFrom50(String? weekKey, int limit) {
    if (limit >= 50) return null;
    final big = _cache[_key(weekKey, 50)];
    if (big == null) return null;
    return _Entry(big.items.take(limit).toList(), big.at, big.ownXp);
  }

  static Future<List<LeaderEntry>> _fetch(String? weekKey, int limit) async {
    fetchCount++;
    final override = debugFetch;
    if (override != null) return override(weekKey, limit);
    Query<Map<String, dynamic>> q = FirebaseFirestore.instance.collection('publicProfiles');
    q = weekKey == null
        ? q.orderBy('totalXp', descending: true)
        : q.where('weekKey', isEqualTo: weekKey).orderBy('weeklyXp', descending: true);
    final snap = await q.limit(limit).get();
    return snap.docs.map((d) => LeaderEntry(d.id, d.data())).toList();
  }

  /// Son başarılı okumadaki kendi toplam XP'niz (yerel birleştirme için).
  static int? ownXpAtFetch({required String uid, String? weekKey, int limit = 50}) {
    if (_owner != uid) return null;
    return (_cache[_key(weekKey, limit)] ?? _sliceFrom50(weekKey, limit))?.ownXp;
  }

  /// Kendi satırını okumadan bu yana değişen XP'nizle yerelde günceller ve yeniden sıralar. Okuma YAPMAZ.
  /// - Genel: değer = [ownXpNow] (oturumdaki kesin toplam XP).
  /// - Haftalık: değer = [ownWeeklyNow] (kendi profilinizdeki kesin haftalık XP, [ownWeekly]); verilmezse satır
  ///   DEĞİŞTİRİLMEZ (tahmin yapılmaz).
  /// Listede değilseniz ve değeriniz listeye girmeye yetiyorsa eklenirsiniz. XP azalışında dolu listenin SON sırasına
  /// düştüyseniz satırınız çıkarılır: listenin dışındakilerin sizi geçip geçmediği önbellekten bilinemez (yanlış
  /// kesinlik gösterilmez; [load] bu durumda listeyi zaten yeniden okur).
  static List<LeaderEntry> mergeOwn(
    List<LeaderEntry> items, {
    required String uid,
    required int ownXpNow,
    required int? ownXpAtFetch,
    required bool weekly,
    required int limit,
    Map<String, dynamic> ownProfile = const {},
    int? ownWeeklyNow,
  }) {
    final delta = ownXpAtFetch == null ? 0 : ownXpNow - ownXpAtFetch;
    if (delta == 0) return items;
    if (weekly && ownWeeklyNow == null) return items;
    final field = weekly ? 'weeklyXp' : 'totalXp';
    final value = weekly ? ownWeeklyNow! : ownXpNow;
    int val(LeaderEntry e) => (e.data[field] as num?)?.toInt() ?? 0;
    final out = [...items];
    final i = out.indexWhere((e) => e.uid == uid);
    if (i >= 0) {
      if (val(out[i]) == value) return items;
      final decreased = value < val(out[i]);
      out[i] = LeaderEntry(uid, {...out[i].data, field: value});
      out.sort((a, b) => val(b).compareTo(val(a)));
      final j = out.indexWhere((e) => e.uid == uid);
      if (decreased && out.length >= limit && j == out.length - 1) out.removeAt(j);
    } else if (value > 0 && (out.length < limit || value > val(out.last))) {
      out.add(LeaderEntry(uid, {...ownProfile, field: value}));
      out.sort((a, b) => val(b).compareTo(val(a)));
    } else {
      return items;
    }
    return out.length > limit ? out.sublist(0, limit) : out;
  }

  /// Kendi herkese açık profilinizdeki GÜNCEL haftalık XP ([weekKey] haftasına ait değilse 0). Toplam XP'niz
  /// ([ownXpNow]) her değiştiğinde en çok BİR belge okuması (aynı değer için önbellekten); hata önbelleğe alınmaz.
  static Future<int> ownWeekly({required String uid, required String weekKey, required int ownXpNow}) {
    final k = '$uid|$weekKey|$ownXpNow';
    final hit = _ownWeekly[k];
    if (hit != null) return hit;
    _ownWeekly.removeWhere((key, _) => key.startsWith('$uid|'));
    final f = _fetchOwn(uid).then((p) {
      if (p == null || p['weekKey'] != weekKey) return 0;
      return (p['weeklyXp'] as num?)?.toInt() ?? 0;
    });
    _ownWeekly[k] = f;
    f.then((_) {}, onError: (Object _) {
      _ownWeekly.remove(k); // hata önbelleğe alınmaz
    });
    return f;
  }

  static Future<Map<String, dynamic>?> _fetchOwn(String uid) async {
    ownFetchCount++;
    final o = debugFetchOwn;
    if (o != null) return o(uid);
    final s = await FirebaseFirestore.instance.collection('publicProfiles').doc(uid).get();
    return s.data();
  }

  /// Paylaşım kartı için GÜNCEL sıra: sizden YÜKSEK XP'li profil sayısı + 1 (eşitler aynı sırayı paylaşır, bkz.
  /// [competitionRanks]). Tek sayım (aggregate) sorgusu — maliyeti eşleşen dizin girdisi başına (1.000'de 1 okuma);
  /// yalnızca paylaşım düğmesine dokununca çalışır. Haftalık: [weekKey] haftası ve haftalık XP (mevcut
  /// weekKey + weeklyXp bileşik dizini kullanılır).
  static Future<int> verifyRank({String? weekKey, required int xp}) async {
    final o = debugCountAbove;
    if (o != null) return (await o(weekKey, xp)) + 1;
    Query<Map<String, dynamic>> q = FirebaseFirestore.instance.collection('publicProfiles');
    q = weekKey == null
        ? q.where('totalXp', isGreaterThan: xp)
        : q.where('weekKey', isEqualTo: weekKey).where('weeklyXp', isGreaterThan: xp);
    final r = await q.count().get();
    return (r.count ?? 0) + 1;
  }

  /// Oturum kapanınca / kullanıcı değişince.
  static void clear({String? owner}) {
    _generation++;
    _cache.clear();
    _inflight.clear();
    _ownWeekly.clear();
    _owner = owner;
  }
}

/// Eşit XP'ye eşit sıra ("1, 2, 2, 4"): sıra = listede sizden YÜKSEK değer sayısı + 1 (liste azalan sıralı). Sunucunun
/// eşitlik sırasından (belge kimliği) bağımsızdır ve [LeaderboardCache.verifyRank] ile aynı tanımı kullanır.
List<int> competitionRanks(List<int> values) {
  final ranks = <int>[];
  for (var i = 0; i < values.length; i++) {
    ranks.add(i > 0 && values[i] == values[i - 1] ? ranks[i - 1] : i + 1);
  }
  return ranks;
}

class _Entry {
  final List<LeaderEntry> items;
  final DateTime at;
  final int ownXp;
  late final Future<List<LeaderEntry>> future = Future.value(items);
  _Entry(this.items, this.at, this.ownXp);
}

/// Önbellekli sıralama yükleyici: ekran açılınca bir kez okur, önbellek tazeyse okumaz; [refreshable] ise aşağı
/// çekerek elle yenileme. Başarısız yenilemede son başarılı liste gösterilir.
class LeaderboardLoader extends StatefulWidget {
  final String uid;
  final int ownXp;
  final String? weekKey;
  final int limit;
  final bool refreshable;
  /// Genel sıralamada yerel ekleme için kendi herkese açık alanlarınız (ad, kullanıcı adı, avatar).
  final Map<String, dynamic> ownProfile;
  final Widget Function(BuildContext context, List<LeaderEntry> items) builder;
  final Widget Function(BuildContext context, Object error) errorBuilder;
  final Widget loading;
  const LeaderboardLoader({
    super.key,
    required this.uid,
    required this.ownXp,
    required this.weekKey,
    required this.limit,
    required this.builder,
    required this.errorBuilder,
    required this.loading,
    this.refreshable = false,
    this.ownProfile = const {},
  });

  @override
  State<LeaderboardLoader> createState() => _LeaderboardLoaderState();
}

class _LeaderboardLoaderState extends State<LeaderboardLoader> {
  Future<List<LeaderEntry>> _load({bool force = false}) => LeaderboardCache.load(
      uid: widget.uid, ownXp: widget.ownXp, weekKey: widget.weekKey, limit: widget.limit, force: force);

  Future<void> _refresh() async {
    try {
      await _load(force: true);
    } catch (_) {
      // Hata FutureBuilder'da gösterilir; son başarılı liste korunur.
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final cached = LeaderboardCache.peek(uid: widget.uid, weekKey: widget.weekKey, limit: widget.limit);
    final body = FutureBuilder<List<LeaderEntry>>(
      future: _load(),
      initialData: cached,
      builder: (context, snap) {
        final items = snap.data ?? cached;
        if (items == null) return snap.hasError ? widget.errorBuilder(context, snap.error!) : widget.loading;
        final atFetch = LeaderboardCache.ownXpAtFetch(uid: widget.uid, weekKey: widget.weekKey, limit: widget.limit);
        List<LeaderEntry> merged(int? ownWeekly) => LeaderboardCache.mergeOwn(items,
            uid: widget.uid,
            ownXpNow: widget.ownXp,
            ownXpAtFetch: atFetch,
            weekly: widget.weekKey != null,
            limit: widget.limit,
            ownProfile: widget.ownProfile,
            ownWeeklyNow: ownWeekly);
        final wk = widget.weekKey;
        if (wk == null || atFetch == null || atFetch == widget.ownXp) return widget.builder(context, merged(null));
        // Haftalık + XP'niz değişti: kendi GERÇEK haftalık XP'niz (tek belge okuması); gelene kadar önceki liste.
        return FutureBuilder<int>(
          future: LeaderboardCache.ownWeekly(uid: widget.uid, weekKey: wk, ownXpNow: widget.ownXp),
          builder: (context, ow) => widget.builder(context, merged(ow.data)),
        );
      },
    );
    return widget.refreshable ? RefreshIndicator(onRefresh: _refresh, child: body) : body;
  }
}
