import 'l10n.dart';

/// Kimlik → yerelleştirilmiş etiket eşlemeleri.
///
/// Görev, çevre faaliyeti, rozet, rol, quiz kategorisi, toplu taşıma türü ve talep durumu
/// KİMLİKLERİ (`constants.dart`) değişmez; sunucu ve Firestore yalnızca bu kimlikleri bilir.
/// Arayüz her zaman buradaki seçili dildeki karşılığı gösterir. Bilinmeyen bir kimlik gelirse
/// (ör. ileride eklenen ama uygulamada henüz tanımlanmamış bir değer) kimliğin kendisi gösterilir.
extension EkoLabels on AppLocalizations {
  String questTitle(String scope, String id) => switch ((scope, id)) {
        ('daily', 'open') => questDailyOpen,
        ('daily', 'quiz') => questDailyQuiz,
        ('daily', 'eco') => questDailyEco,
        ('weekly', 'books') => questWeeklyBooks,
        ('weekly', 'activeDays') => questWeeklyActiveDays,
        ('weekly', 'eco') => questWeeklyEco,
        _ => id,
      };

  String ecoActivityTitle(String id) => switch (id) {
        'walk' => ecoWalk,
        'bike' => ecoBike,
        'transit' => ecoTransit,
        'recycle' => ecoRecycle,
        'water' => ecoWater,
        'electricity' => ecoElectricity,
        'noBag' => ecoNoBag,
        _ => id,
      };

  String transitModeLabel(String id) => switch (id) {
        'bus' => transitBus,
        'metro' => transitMetro,
        'tram' => transitTram,
        _ => id,
      };

  String quizCategoryLabel(String id) => switch (id) {
        'environment' => quizCategoryEnvironment,
        'literature' => quizCategoryLiterature,
        'general' => quizCategoryGeneral,
        _ => id,
      };

  String badgeTitle(String id) => switch (id) {
        'bookworm' => badgeBookwormTitle,
        'natureFriend' => badgeNatureFriendTitle,
        'quizMaster' => badgeQuizMasterTitle,
        'recycleHero' => badgeRecycleHeroTitle,
        'steadyReader' => badgeSteadyReaderTitle,
        _ => id,
      };

  String badgeDescription(String id) => switch (id) {
        'bookworm' => badgeBookwormDescription,
        'natureFriend' => badgeNatureFriendDescription,
        'quizMaster' => badgeQuizMasterDescription,
        'recycleHero' => badgeRecycleHeroDescription,
        'steadyReader' => badgeSteadyReaderDescription,
        _ => '',
      };

  String claimStatusLabel(String id) => switch (id) {
        'pending' => claimStatusPending,
        'completed' => claimStatusCompleted,
        'rejected' => claimStatusRejected,
        'cancelled' => claimStatusCancelled,
        _ => id,
      };

  String roleLabel(String id) => switch (id) {
        'bookworm' => roleBookworm,
        'student' => roleStudent,
        'nature' => roleNature,
        'general' => roleGeneral,
        _ => id,
      };

  /// Atık Avcısı atıkları (kimlik ve sıra sunucudaki WASTE_ITEMS ile aynı; yalnızca ad çevrilir).
  String wasteItemName(String id) => switch (id) {
        'pet_bottle' => wasteItemPetBottle,
        'can' => wasteItemCan,
        'yogurt_cup' => wasteItemYogurtCup,
        'detergent' => wasteItemDetergent,
        'newspaper' => wasteItemNewspaper,
        'cardboard' => wasteItemCardboard,
        'notebook' => wasteItemNotebook,
        'paper_bag' => wasteItemPaperBag,
        'glass_bottle' => wasteItemGlassBottle,
        'jar' => wasteItemJar,
        'perfume' => wasteItemPerfume,
        'apple' => wasteItemApple,
        'banana' => wasteItemBanana,
        'leaf' => wasteItemLeaf,
        'egg_shell' => wasteItemEggShell,
        'bread' => wasteItemBread,
        _ => id,
      };

  String binLabel(String id) => switch (id) {
        'plastic' => binPlastic,
        'paper' => binPaper,
        'glass' => binGlass,
        'organic' => binOrganic,
        _ => id,
      };
}
