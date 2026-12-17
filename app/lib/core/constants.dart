import 'package:flutter/material.dart';

/// GÖSTERİM AMAÇLI sabitler. Gerçek XP hesaplaması sunucudadır
/// (functions/src/config.ts). Değer değişirse iki dosya birlikte güncellenmelidir.
class XpRules {
  static const dailyCap = 100;
  static const minReviewLength = 50;
  static const eligibleMinPages = 30;

  static int bookXp(int pages) {
    if (pages >= 200) return 60;
    if (pages >= 100) return 40;
    if (pages >= 30) return 20;
    return 0;
  }
}

class QuestDef {
  final String id;
  final String title;
  final int xp;
  final int target;
  final IconData icon;
  const QuestDef(this.id, this.title, this.xp, this.target, this.icon);
}

const dailyQuests = [
  QuestDef('open', 'Günün ilk açılışı', 5, 1, Icons.wb_sunny_outlined),
  QuestDef('quiz', 'Bir bilgi yarışması tamamla', 10, 1, Icons.psychology_outlined),
  QuestDef('eco', 'Bir çevre faaliyeti kaydet', 10, 1, Icons.eco_outlined),
];

const weeklyQuests = [
  QuestDef('books', 'İki uygun kitap bitir', 30, 2, Icons.menu_book_outlined),
  QuestDef('activeDays', 'Beş farklı gün uygulamayı kullan', 20, 5, Icons.calendar_month_outlined),
  QuestDef('eco', 'Üç çevre faaliyeti tamamla', 25, 3, Icons.park_outlined),
];

class EcoDef {
  final String id;
  final String title;
  final int xp;
  final bool transport;
  final IconData icon;
  const EcoDef(this.id, this.title, this.xp, this.transport, this.icon);
}

const ecoActivities = [
  EcoDef('walk', 'Araba yerine yürüyüş', 10, true, Icons.directions_walk),
  EcoDef('bike', 'Araba yerine bisiklet', 10, true, Icons.pedal_bike),
  EcoDef('transit', 'Araba yerine toplu taşıma', 10, true, Icons.directions_bus),
  EcoDef('recycle', 'Geri dönüşüm', 10, false, Icons.recycling),
  EcoDef('water', 'Su tasarrufu', 5, false, Icons.water_drop_outlined),
  EcoDef('electricity', 'Elektrik tasarrufu', 5, false, Icons.bolt_outlined),
  EcoDef('noBag', 'Tek kullanımlık poşet kullanmama', 5, false, Icons.shopping_bag_outlined),
];

EcoDef? ecoById(String id) {
  for (final e in ecoActivities) {
    if (e.id == id) return e;
  }
  return null;
}

const transitModes = {'bus': 'Otobüs', 'metro': 'Metro', 'tram': 'Tramvay'};

const quizCategories = {
  'environment': ('Çevre ve Sürdürülebilirlik', Icons.eco),
  'literature': ('Kitaplar ve Edebiyat', Icons.auto_stories),
  'general': ('Genel Kültür', Icons.public),
};

class BadgeDef {
  final String id;
  final String title;
  final String description;
  final int target;
  final String emoji;
  final String counter; // users.counters alanı veya 'streakBest'
  const BadgeDef(this.id, this.title, this.description, this.target, this.emoji, this.counter);
}

const badgeDefs = [
  BadgeDef('bookworm', 'Kitap Kurdu', '10 uygun kitap bitir', 10, '📚', 'eligibleBooks'),
  BadgeDef('natureFriend', 'Doğa Dostu', '20 çevre faaliyeti kaydet', 20, '🌿', 'ecoActivities'),
  BadgeDef('quizMaster', 'Bilgi Ustası', '100 doğru cevap ver', 100, '🧠', 'correctAnswers'),
  BadgeDef('recycleHero', 'Geri Dönüşüm Kahramanı', 'Atık Avcısı\'nda toplam 500 puan', 500, '♻️', 'gamePoints'),
  BadgeDef('steadyReader', 'İstikrarlı Okur', '7 günlük giriş serisi', 7, '🔥', 'streakBest'),
];

const rewardIcons = {
  'bag': Icons.shopping_bag,
  'tree': Icons.park,
  'pet': Icons.pets,
};

const claimStatusLabels = {
  'pending': 'Bekliyor',
  'completed': 'Tamamlandı',
  'rejected': 'Reddedildi',
  'cancelled': 'İptal edildi',
};

/// Kullanıcının kendi seçtiği profil rolü (yetki vermez; users.userRole).
class RoleDef {
  final String id;
  final String label;
  final String emoji;
  final IconData icon;
  const RoleDef(this.id, this.label, this.emoji, this.icon);
}

const roleDefs = [
  RoleDef('bookworm', 'Kitap Kurdu', '📚', Icons.auto_stories_rounded),
  RoleDef('student', 'Öğrenci', '🎓', Icons.school_rounded),
  RoleDef('nature', 'Doğa Dostu', '🌱', Icons.eco_rounded),
  RoleDef('general', 'Genel Kullanıcı', '👤', Icons.person_rounded),
];

RoleDef roleById(String? id) => roleDefs.firstWhere((r) => r.id == id, orElse: () => roleDefs.last);

// ---------------- Avatarlar ----------------
/// `assets/avatars/avatar_01.png` … `avatar_25.png` (21–25: 2026-11-21'de eklendi; mevcut
/// 01–20 değiştirilmedi, sıra ve kimlikler sabittir). Görsel dosyaları yerel asset'tir;
/// Firestore'da yalnızca bu kimliklerden biri (`avatarId`) saklanır (Firebase Storage
/// kullanılmaz — bkz. DECISIONS.md D-31). Sunucudaki izin verilen liste ile birebir aynı
/// olmalı (`functions/src/config.ts` → `AVATAR_IDS`).
final List<String> kAvatarIds = List.unmodifiable([
  for (var i = 1; i <= 25; i++) 'avatar_${i.toString().padLeft(2, '0')}',
]);

bool isValidAvatarId(String? id) => id != null && kAvatarIds.contains(id);

String avatarAssetPath(String id) => 'assets/avatars/$id.png';
