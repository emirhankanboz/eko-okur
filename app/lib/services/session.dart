import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'leaderboard_cache.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../core/api.dart';
import '../core/periods.dart';
import '../core/remember_me.dart';

/// Oturum durumu: giriş yapan kullanıcı, profil belgesi ve dönem anahtarları.
/// Kullanıcının güncel kitap istatistiği (aktif = silinmemiş).
class BookStatsView {
  final int active;
  final int activeEligible;
  const BookStatsView({required this.active, required this.activeEligible});

  /// Liste belgelerinden hesaplama (sunucu değeri yoksa veya liste ile doğrulama için).
  static BookStatsView fromBooks(Iterable<Map<String, dynamic>> books, {int minPages = 30}) {
    var active = 0;
    var eligible = 0;
    for (final b in books) {
      if (b['deleted'] == true) continue;
      // Kitap onay sistemi (2026-11-28): yalnızca onaylı kitaplar sayılır; alanı olmayan eski kitaplar onaylıdır.
      final st = b['status'];
      if (st != null && st != 'approved') continue;
      active++;
      final p = b['pages'];
      if (p is num && p >= minPages) eligible++;
    }
    return BookStatsView(active: active, activeEligible: eligible);
  }

  @override
  bool operator ==(Object other) =>
      other is BookStatsView && other.active == active && other.activeEligible == activeEligible;
  @override
  int get hashCode => Object.hash(active, activeEligible);
  @override
  String toString() => 'BookStatsView(active: $active, activeEligible: $activeEligible)';
}

class AppSession extends ChangeNotifier {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  StreamSubscription<User?>? _authSub;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _profileSub;

  User? user;
  Map<String, dynamic>? profile;
  bool authResolved = false;
  bool profileResolved = false;
  String dayKey = Periods.dayKey();
  String weekKey = Periods.weekKey();
  int streak = 0;
  String? _checkedInDay;
  bool _checkingIn = false;

  AppSession() {
    _authSub = _auth.userChanges().listen(_onUser);
  }

  String? get uid => user?.uid;
  bool get hasProfile => profile != null;
  bool get emailVerified => user?.emailVerified ?? false;
  int get spendableXp => (profile?['spendableXp'] as num?)?.toInt() ?? 0;
  int get totalXp => (profile?['totalXp'] as num?)?.toInt() ?? 0;
  String get username => profile?['username'] as String? ?? '';
  String get displayName => profile?['displayName'] as String? ?? '';
  Map<String, dynamic> get counters => Map<String, dynamic>.from(profile?['counters'] as Map? ?? {});
  List<String> get badges => List<String>.from(profile?['badges'] as List? ?? const []);
  int get bestStreak => ((profile?['streak'] as Map?)?['best'] as num?)?.toInt() ?? 0;
  String get userRole => profile?['userRole'] as String? ?? 'general';
  /// Seçili avatar kimliği (ör. `avatar_07`); hiç seçilmediyse veya eski hesapsa null.
  String? get avatarId => profile?['avatarId'] as String?;
  double get co2eKgTotal => (profile?['co2eKgTotal'] as num?)?.toDouble() ?? 0;

  /// Tüm zamanların düello galibiyet/mağlubiyet/beraberlik sayıları (functions/src/callable/duels.ts
  /// içinde her düello TAMAMLANDIĞINDA tam olarak bir kez artırılır; iptal/süresi dolan düellolar
  /// hiç etkilemez). Kullanıcı profiliyle birlikte zaten akan veriden okunur — EK bir Firestore
  /// sorgusu gerektirmez ve düello geçmişinin boyutundan bağımsız olarak doğrudur.
  int get duelWins => ((profile?['duelStats'] as Map?)?['wins'] as num?)?.toInt() ?? 0;
  int get duelLosses => ((profile?['duelStats'] as Map?)?['losses'] as num?)?.toInt() ?? 0;
  int get duelDraws => ((profile?['duelStats'] as Map?)?['draws'] as num?)?.toInt() ?? 0;

  /// GÜNCEL kitaplık (silinmemiş kitaplar). Alan yoksa (eski hesap) null döner.
  BookStatsView? get bookStats {
    final m = profile?['bookStats'];
    if (m is! Map) return null;
    return BookStatsView(
      active: (m['active'] as num?)?.toInt() ?? 0,
      activeEligible: (m['activeEligible'] as num?)?.toInt() ?? 0,
    );
  }

  /// Rozetin kazanıldığı tarih (bu özellik eklenmeden önce kazanılanlarda bilinmez).
  DateTime? badgeEarnedAt(String id) {
    final v = (profile?['badgeEarnedAt'] as Map?)?[id];
    return v is Timestamp ? v.toDate() : null;
  }

  DocumentReference<Map<String, dynamic>> get userRef => _db.collection('users').doc(uid);

  void _onUser(User? u) {
    final changed = u?.uid != user?.uid;
    if (changed) LeaderboardCache.clear(owner: u?.uid); // hesap değişimi/oturum kapanışı: sıralama önbelleği
    user = u;
    authResolved = true;
    if (changed) {
      _profileSub?.cancel();
      profile = null;
      profileResolved = false;
      _checkedInDay = null;
      if (u != null) {
        _profileSub = _db.collection('users').doc(u.uid).snapshots().listen((s) {
          profile = s.data();
          profileResolved = true;
          notifyListeners();
          if (profile != null) checkIn();
        }, onError: (Object e) {
          profileResolved = true;
          notifyListeners();
        });
      }
    }
    notifyListeners();
  }

  /// Günün ilk açılışını sunucuya bildirir (görev, seri). Gün içinde bir kez çağrılır.
  Future<Map<String, dynamic>?> checkIn() async {
    final today = Periods.dayKey();
    if (_checkingIn || _checkedInDay == today) return null;
    _checkingIn = true;
    try {
      final r = await Api.call('dailyCheckIn');
      dayKey = r['dayKey'] as String? ?? dayKey;
      weekKey = r['weekKey'] as String? ?? weekKey;
      streak = (r['streak'] as num?)?.toInt() ?? 0;
      _checkedInDay = today;
      notifyListeners();
      return r;
    } catch (e) {
      debugPrint('checkIn hatası: $e');
      return null;
    } finally {
      _checkingIn = false;
    }
  }

  /// Uygulama ön plana döndüğünde gün değişmişse yeniden giriş kaydı.
  void onResume() {
    if (user != null && profile != null && _checkedInDay != Periods.dayKey()) checkIn();
  }

  Future<void> reloadUser() async {
    await _auth.currentUser?.reload();
    await _auth.currentUser?.getIdToken(true);
    user = _auth.currentUser;
    notifyListeners();
  }

  /// Çıkış yaparken "Beni Hatırla" tercihi de sıfırlanır; aksi hâlde (teorik olarak) başka
  /// bir hesapla sonraki soğuk başlangıçta yanlış bir "hatırlanmış" varsayım kalabilirdi.
  Future<void> signOut() async {
    LeaderboardCache.clear();
    await _auth.signOut();
    await RememberMe.set(false);
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _profileSub?.cancel();
    super.dispose();
  }
}
