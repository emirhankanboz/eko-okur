import 'package:cloud_firestore/cloud_firestore.dart';

/// Firestore okuma sorguları (yazmalar Cloud Functions üzerinden yapılır).
class Repo {
  static final _db = FirebaseFirestore.instance;

  static DocumentReference<Map<String, dynamic>> user(String uid) => _db.collection('users').doc(uid);

  static Stream<Map<String, dynamic>?> period(String uid, String key) =>
      user(uid).collection('periods').doc(key).snapshots().map((s) => s.data());

  /// Kitap listesi sorgu sınırı (silinmişler dahil).
  static const booksLimit = 300;

  static Stream<QuerySnapshot<Map<String, dynamic>>> books(String uid) =>
      user(uid).collection('books').orderBy('createdAt', descending: true).limit(booksLimit).snapshots();

  /// Kullanıcının henüz görmediği kitap onay/ret sonuçları (bildirim noktası; en fazla 1 belge okunur).
  static Stream<QuerySnapshot<Map<String, dynamic>>> unseenBookDecisions(String uid) =>
      user(uid).collection('books').where('decisionSeen', isEqualTo: false).limit(1).snapshots();

  static Stream<QuerySnapshot<Map<String, dynamic>>> activities(String uid) =>
      user(uid).collection('activities').orderBy('createdAt', descending: true).limit(100).snapshots();

  static Stream<QuerySnapshot<Map<String, dynamic>>> ledger(String uid) =>
      user(uid).collection('ledger').orderBy('createdAt', descending: true).limit(50).snapshots();

  static Stream<QuerySnapshot<Map<String, dynamic>>> friends(String uid) =>
      user(uid).collection('friends').orderBy('since', descending: true).snapshots();

  static Stream<QuerySnapshot<Map<String, dynamic>>> incomingRequests(String uid) => _db
      .collection('friendRequests')
      .where('to', isEqualTo: uid)
      .where('status', isEqualTo: 'pending')
      .snapshots();

  static Stream<QuerySnapshot<Map<String, dynamic>>> outgoingRequests(String uid) => _db
      .collection('friendRequests')
      .where('from', isEqualTo: uid)
      .where('status', isEqualTo: 'pending')
      .snapshots();

  static Future<List<Map<String, dynamic>>> searchUsers(String prefix) async {
    final p = prefix.trim().toLowerCase();
    if (p.length < 2) return [];
    final q = await _db
        .collection('publicProfiles')
        .where('usernameLower', isGreaterThanOrEqualTo: p)
        .where('usernameLower', isLessThan: '$p')
        .limit(10)
        .get();
    return q.docs.map((d) => {'uid': d.id, ...d.data()}).toList();
  }

  // Genel/haftalık sıralama: gerçek zamanlı akış YERİNE `LeaderboardCache` (D1, 2026-11-28).

  /// Arkadaş + kendi profillerini getirir (Firestore whereIn sınırı nedeniyle 30'luk parçalar).
  static Future<List<Map<String, dynamic>>> profilesByIds(List<String> ids) async {
    final out = <Map<String, dynamic>>[];
    for (var i = 0; i < ids.length; i += 30) {
      final chunk = ids.sublist(i, i + 30 > ids.length ? ids.length : i + 30);
      final q = await _db.collection('publicProfiles').where(FieldPath.documentId, whereIn: chunk).get();
      out.addAll(q.docs.map((d) => {'uid': d.id, ...d.data()}));
    }
    return out;
  }

  static Stream<QuerySnapshot<Map<String, dynamic>>> rewards() =>
      _db.collection('rewards').where('active', isEqualTo: true).snapshots();

  /// Tüm ödüller (pasifler dahil) — yalnızca "Siparişlerim"de ödül adının seçili dildeki karşılığı için.
  static Stream<QuerySnapshot<Map<String, dynamic>>> allRewards() => _db.collection('rewards').snapshots();

  static Stream<QuerySnapshot<Map<String, dynamic>>> myClaims(String uid) => _db
      .collection('rewardClaims')
      .where('uid', isEqualTo: uid)
      .orderBy('createdAt', descending: true)
      .limit(50)
      .snapshots();

  static Future<Map<String, dynamic>?> emissionFactors() async =>
      (await _db.collection('config').doc('emissionFactors').get()).data();

  /// Kullanıcının düello kartları (en yeniden eskiye). Tek alanlı sıralama olduğundan ek
  /// composite index gerekmez; aktif/tamamlanan/iptal/süresi dolan filtresi ve
  /// galibiyet/mağlubiyet/beraberlik istatistiği istemci tarafında bu tek akıştan türetilir.
  static const duelsLimit = 200;

  static Stream<QuerySnapshot<Map<String, dynamic>>> myDuels(String uid) => user(uid)
      .collection('duels')
      .orderBy('createdAtMs', descending: true)
      .limit(duelsLimit)
      .snapshots();

  static Stream<DocumentSnapshot<Map<String, dynamic>>> duelCard(String uid, String duelId) =>
      user(uid).collection('duels').doc(duelId).snapshots();
}

DateTime? tsToDate(dynamic v) => v is Timestamp ? v.toDate() : null;
