import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/constants.dart';
import 'share_card.dart';
import '../../core/l10n.dart';
import '../../core/l10n_labels.dart';

/// Paylaşım kartı içerikleri. Saf fonksiyonlardır; birim testleriyle doğrulanır.
class ShareContent {
  ShareContent._();

  /// Kartlar seçili dilde üretilir; [l10n] verilmezse şablon dil (Türkçe). Kullanıcı adı, rozet
  /// emojisi, puan ve sıra DEĞİŞMEZ; PNG dosya adları sistem tanımlayıcısıdır (çevrilmez).
  static String _intl(AppLocalizations l) => l.localeName.startsWith('en') ? 'en_GB' : 'tr_TR';

  static String _date(DateTime d, AppLocalizations l) {
    try {
      return DateFormat('d MMMM y', _intl(l)).format(d);
    } catch (_) {
      return '${d.day}.${d.month}.${d.year}';
    }
  }

  static String _badgeMessage(String id, AppLocalizations l) => switch (id) {
        'bookworm' => l.shareBadgeMsgBookworm,
        'natureFriend' => l.shareBadgeMsgNatureFriend,
        'quizMaster' => l.shareBadgeMsgQuizMaster,
        'recycleHero' => l.shareBadgeMsgRecycleHero,
        'steadyReader' => l.shareBadgeMsgSteadyReader,
        _ => l.badgeDescription(id),
      };

  static const _badgeStyles = {
    'bookworm': ShareStyle.emerald,
    'natureFriend': ShareStyle.forest,
    'quizMaster': ShareStyle.indigo,
    'recycleHero': ShareStyle.teal,
    'steadyReader': ShareStyle.ember,
  };


  static const _badgeIcons = {
    'bookworm': Icons.auto_stories_rounded,
    'natureFriend': Icons.eco_rounded,
    'quizMaster': Icons.psychology_rounded,
    'recycleHero': Icons.recycling_rounded,
    'steadyReader': Icons.local_fire_department_rounded,
  };

  /// Yalnızca KAZANILMIŞ rozet için kart üretir; kazanılmamışsa null döner.
  static ShareCardData? badge({
    required BadgeDef def,
    required bool earned,
    required String displayName,
    String? username,
    DateTime? earnedAt,
    AppLocalizations? l10n,
  }) {
    if (!earned) return null;
    final l = l10n ?? templateL10n;
    final title = l.badgeTitle(def.id);
    return ShareCardData(
      eyebrow: l.shareEyebrowNewBadge,
      headline: l.shareBadgeHeadline(title),
      message: _badgeMessage(def.id, l),
      displayName: displayName,
      username: username,
      dateText: earnedAt != null ? _date(earnedAt, l) : null,
      emoji: def.emoji,
      icon: _badgeIcons[def.id] ?? Icons.military_tech_rounded,
      style: _badgeStyles[def.id] ?? ShareStyle.emerald,
      fileName: 'eko-okur-rozet-${def.id}.png',
      shareText: l.shareBadgeText(title, def.emoji),
    );
  }

  static const _rewardEmoji = {'bag': '👜', 'tree': '🌳', 'pet': '🐾'};
  static const _rewardStyle = {'bag': ShareStyle.sand, 'tree': ShareStyle.forest, 'pet': ShareStyle.amber};

  /// Ödül talebi kartı. Durum metni gerçeği yansıtır:
  /// - pending   → "Ödül talebimi oluşturdum" (fidan henüz dikilmiş gibi GÖSTERİLMEZ)
  /// - completed → "Ödüle katkı sağladım"
  /// - rejected / cancelled / bilinmeyen → paylaşılamaz (null)
  static ShareCardData? reward({
    required String status,
    required String rewardName,
    required String? icon,
    required String displayName,
    String? username,
    DateTime? date,
    AppLocalizations? l10n,
  }) {
    final l = l10n ?? templateL10n;
    final kind = (icon == 'bag' || icon == 'tree' || icon == 'pet') ? icon! : 'other';
    final String headline;
    final String message;
    final String statusText;
    switch (status) {
      case 'pending':
        statusText = l.shareRewardStatusPending;
        headline = switch (kind) {
          'tree' => l.shareRewardPendingTree,
          'bag' => l.shareRewardPendingBag,
          'pet' => l.shareRewardPendingPet,
          _ => l.shareRewardPendingOther,
        };
        message = l.shareRewardMessagePending(rewardName);
      case 'completed':
        statusText = l.shareRewardStatusCompleted;
        headline = switch (kind) {
          'tree' => l.shareRewardCompletedTree,
          'bag' => l.shareRewardCompletedBag,
          'pet' => l.shareRewardCompletedPet,
          _ => l.shareRewardCompletedOther,
        };
        message = l.shareRewardMessageCompleted(rewardName);
      default:
        return null;
    }
    return ShareCardData(
      eyebrow: status == 'pending' ? l.shareEyebrowRewardClaim : l.shareEyebrowContribution,
      headline: headline,
      message: message,
      displayName: displayName,
      username: username,
      dateText: date != null ? _date(date, l) : null,
      statusText: statusText,
      emoji: _rewardEmoji[kind] ?? '🎁',
      icon: Icons.card_giftcard_rounded,
      style: _rewardStyle[kind] ?? ShareStyle.emerald,
      fileName: 'eko-okur-odul-$kind-$status.png',
      shareText: status == 'pending' ? l.shareRewardTextPending(headline, rewardName) : '$headline #EkoOkur',
    );
  }

  /// İlk üç sıraya özel liderlik tablosu kartı (DECISIONS.md D-30):
  /// 1. altın (en gösterişli: büyük kupa, parıltı, dolu defne çelengi),
  /// 2. gümüş (orta seviyede gösterişli), 3. bronz (sade, şık).
  /// Yalnızca [rank] 1–3 ise kart üretir; [rank] ekranda listelenen GERÇEK (sorgudan gelen,
  /// doğrulanmış) sıra olmalıdır — burada doğrulama/uydurma yapılmaz, çağıran taraf sorumludur.
  static ShareCardData? leaderboardRank({
    required int rank,
    required String displayName,
    String? username,
    required bool weekly,
    required bool friendsOnly,
    required int xp,
    DateTime? date,
    AppLocalizations? l10n,
  }) {
    if (rank < 1 || rank > 3) return null;
    final l = l10n ?? templateL10n;
    final period = weekly ? l.questsWeekly : l.leaderAllTime;
    final scope = friendsOnly ? l.friendsTitle : l.leaderScopeEveryone;
    final (emoji, icon, style, headline) = switch (rank) {
      1 => ('🏆', Icons.emoji_events_rounded, ShareStyle.gold, l.shareLeaderHeadline1),
      2 => ('🥈', Icons.military_tech_rounded, ShareStyle.silver, l.shareLeaderHeadline2),
      _ => ('🥉', Icons.military_tech_rounded, ShareStyle.bronze, l.shareLeaderHeadline3),
    };
    return ShareCardData(
      eyebrow: '$period · $scope',
      headline: headline,
      message: l.shareLeaderMessage(period, scope, NumberFormat.decimalPattern(_intl(l)).format(xp), rank),
      displayName: displayName,
      username: username,
      statusText: l.shareLeaderStatus(rank),
      dateText: date != null ? _date(date, l) : null,
      emoji: emoji,
      icon: icon,
      style: style,
      fileName: 'eko-okur-siralama-$rank-${weekly ? 'haftalik' : 'genel'}-${friendsOnly ? 'arkadaslar' : 'genel'}.png',
      shareText: l.shareLeaderText(headline, period, scope, rank),
    );
  }
}
