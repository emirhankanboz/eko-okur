import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../services/session.dart';
import '../share/share_card.dart';
import '../share/share_content.dart';
import '../share/share_sheet.dart';
import '../../core/l10n.dart';
import '../../core/l10n_labels.dart';

int badgeProgress(AppSession s, BadgeDef b) {
  if (b.counter == 'streakBest') return s.bestStreak;
  return (s.counters[b.counter] as num?)?.toInt() ?? 0;
}

class BadgesScreen extends StatelessWidget {
  const BadgesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppSession>();
    final earned = s.badges;
    final count = badgeDefs.where((b) => earned.contains(b.id)).length;
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.badgesTitle)),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 32), children: [
        EkoCard(
          elevated: true,
          child: Row(children: [
            SizedBox(
              width: 64,
              height: 64,
              child: Stack(alignment: Alignment.center, children: [
                CircularProgressIndicator(
                  value: badgeDefs.isEmpty ? 0 : count / badgeDefs.length,
                  strokeWidth: 6,
                  backgroundColor: AppColors.surfaceAlt,
                  color: AppColors.gold,
                ),
                Text('$count/${badgeDefs.length}', style: Theme.of(context).textTheme.titleSmall),
              ]),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(l10n.badgesCollection, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 4),
                Text(
                  l10n.badgesIntro,
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                ),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 16),
        LayoutBuilder(builder: (context, c) {
          final cols = c.maxWidth > 560 ? 3 : 2;
          return GridView.count(
            crossAxisCount: cols,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 0.82,
            children: [
              for (var i = 0; i < badgeDefs.length; i++)
                FadeSlideIn(
                  delayMs: i * 50,
                  child: _BadgeCard(
                    def: badgeDefs[i],
                    progress: badgeProgress(s, badgeDefs[i]),
                    earned: earned.contains(badgeDefs[i].id),
                  ),
                ),
            ],
          );
        }),
      ]),
    );
  }
}

class _BadgeCard extends StatelessWidget {
  final BadgeDef def;
  final int progress;
  final bool earned;
  const _BadgeCard({required this.def, required this.progress, required this.earned});

  @override
  Widget build(BuildContext context) {
    return EkoCard(
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => BadgeDetailScreen(def: def))),
      borderColor: earned ? AppColors.gold.withValues(alpha: 0.5) : null,
      child: Column(children: [
        const SizedBox(height: 4),
        _BadgeMedal(emoji: def.emoji, earned: earned, size: 72),
        const SizedBox(height: 12),
        Text(context.l10n.badgeTitle(def.id),
            textAlign: TextAlign.center, maxLines: 2, style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 4),
        Text(
          earned ? context.l10n.badgeEarned : context.l10n.badgeDescription(def.id),
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: earned ? AppColors.gold : AppColors.textSecondary, fontSize: 12, fontWeight: FontWeight.w600),
        ),
        const Spacer(),
        if (!earned) ...[
          ProgressBar(value: progress / def.target, height: 6, color: AppColors.gold),
          const SizedBox(height: 6),
          Text('${progress.clamp(0, def.target)}/${def.target}',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary, fontWeight: FontWeight.w600)),
        ] else
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(Icons.ios_share_rounded, size: 15, color: AppColors.accent),
            const SizedBox(width: 4),
            Text(context.l10n.commonShare, style: TextStyle(color: AppColors.accent, fontWeight: FontWeight.w700, fontSize: 13)),
          ]),
      ]),
    );
  }
}

class _BadgeMedal extends StatelessWidget {
  final String emoji;
  final bool earned;
  final double size;
  const _BadgeMedal({required this.emoji, required this.earned, required this.size});
  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: earned ? AppColors.goldSoft : AppColors.surfaceAlt,
        border: Border.all(color: earned ? AppColors.gold.withValues(alpha: 0.6) : AppColors.cardBorder, width: 2),
      ),
      alignment: Alignment.center,
      child: Opacity(
        opacity: earned ? 1 : 0.35,
        child: ColorFiltered(
          colorFilter: earned
              ? const ColorFilter.mode(Colors.transparent, BlendMode.dst)
              : const ColorFilter.matrix([
                  0.33, 0.33, 0.33, 0, 0, //
                  0.33, 0.33, 0.33, 0, 0, //
                  0.33, 0.33, 0.33, 0, 0, //
                  0, 0, 0, 1, 0,
                ]),
          child: Text(emoji, style: TextStyle(fontSize: size * 0.48, height: 1)),
        ),
      ),
    );
  }
}

/// Rozet detayı: kazanılmışsa paylaşım kartı önizlemesi, paylaşma ve PNG kaydetme.
class BadgeDetailScreen extends StatelessWidget {
  final BadgeDef def;
  const BadgeDetailScreen({super.key, required this.def});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppSession>();
    final earned = s.badges.contains(def.id);
    final progress = badgeProgress(s, def);
    final l10n = context.l10n;
    final card = ShareContent.badge(
      l10n: l10n,
      def: def,
      earned: earned,
      displayName: s.displayName,
      username: s.username,
      earnedAt: s.badgeEarnedAt(def.id),
    );
    return Scaffold(
      appBar: AppBar(title: Text(l10n.badgeTitle(def.id))),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 32), children: [
        Center(child: _BadgeMedal(emoji: def.emoji, earned: earned, size: 112)),
        const SizedBox(height: 16),
        Text(l10n.badgeTitle(def.id), textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 4),
        Text(l10n.badgeDescription(def.id), textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
        const SizedBox(height: 20),
        if (card == null) ...[
          EkoCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Text(l10n.badgeProgressLabel, style: Theme.of(context).textTheme.titleSmall),
                const Spacer(),
                Text('${progress.clamp(0, def.target)}/${def.target}',
                    style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.gold)),
              ]),
              const SizedBox(height: 10),
              ProgressBar(value: progress / def.target, color: AppColors.gold),
              const SizedBox(height: 12),
              Row(children: [
                Icon(Icons.lock_outline_rounded, size: 18, color: AppColors.textMuted),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(l10n.badgeLockedHint,
                      style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
                ),
              ]),
            ]),
          ),
        ] else ...[
          Text(l10n.badgeShareCardTitle, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 10),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 340),
              child: AspectRatio(
                aspectRatio: ShareCard.size.width / ShareCard.size.height,
                child: Container(
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(28), boxShadow: ekoShadow(1.4)),
                  child: FittedBox(child: ShareCard(data: card)),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () => showSharePreview(context, card),
            icon: const Icon(Icons.ios_share_rounded),
            label: Text(l10n.shareOrSavePng),
          ),
          if (s.badgeEarnedAt(def.id) == null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                l10n.badgeNoDateNote,
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textMuted, fontSize: 12),
              ),
            ),
        ],
      ]),
    );
  }
}
