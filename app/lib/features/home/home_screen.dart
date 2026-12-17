import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants.dart';
import '../../core/l10n.dart';
import '../../core/language_picker.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../services/leaderboard_cache.dart';
import '../../services/session.dart';
import '../badges/badges_screen.dart';
import '../eco/eco_screen.dart';
import '../map/library_map_screen.dart';
import '../quests/quests_screen.dart';
import '../shell/home_shell.dart';
import '../social/leaderboard_screen.dart';
import '../../core/l10n_labels.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  void _open(BuildContext context, Widget page) => Navigator.push(context, MaterialPageRoute(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppSession>();
    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async => s.checkIn(),
          child: ListView(padding: const EdgeInsets.fromLTRB(20, 12, 20, 28), children: [
            HomeHeader(
              displayName: s.displayName,
              role: roleById(s.userRole),
              avatarId: s.avatarId,
              onAvatarTap: () => HomeShell.of(context)?.goTo(HomeTab.profile),
            ),
            const SizedBox(height: 20),
            FadeSlideIn(
              child: _XpHero(
                spendable: s.spendableXp,
                total: s.totalXp,
                streak: s.streak,
                onMarket: () => HomeShell.of(context)?.goTo(HomeTab.market),
              ),
            ),
            const SizedBox(height: 12),
            FadeSlideIn(
              delayMs: 60,
              child: EcoImpactCard(
                co2Kg: s.co2eKgTotal,
                activities: (s.counters['ecoActivities'] as num?)?.toInt() ?? 0,
                compact: true,
                onTap: () => _open(context, const EcoScreen()),
              ),
            ),
            const SizedBox(height: 12),
            FadeSlideIn(
              delayMs: 120,
              child: Row(children: [
                Expanded(
                  child: _QuickAction(
                    icon: Icons.task_alt_rounded,
                    label: context.l10n.questsTitle,
                    color: AppColors.accent,
                    onTap: () => _open(context, const QuestsScreen()),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _QuickAction(
                    icon: Icons.military_tech_rounded,
                    label: context.l10n.badgesTitle,
                    color: AppColors.gold,
                    onTap: () => _open(context, const BadgesScreen()),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _QuickAction(
                    icon: Icons.local_library_rounded,
                    label: context.l10n.librariesTitle,
                    color: AppColors.info,
                    onTap: () => _open(context, const LibraryMapScreen()),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _QuickAction(
                    icon: Icons.leaderboard_rounded,
                    label: context.l10n.leaderboardTitle,
                    color: AppColors.coral,
                    onTap: () => _open(context, const LeaderboardScreen()),
                  ),
                ),
              ]),
            ),
            SectionTitle(context.l10n.homeTodayQuests,
                trailing: TextButton(onPressed: () => _open(context, const QuestsScreen()), child: Text(context.l10n.commonSeeAll))),
            if (s.uid != null) DailyQuestList(uid: s.uid!, dayKey: s.dayKey, compact: true),
            SectionTitle(context.l10n.homeWeeklyLeaders,
                trailing: TextButton(onPressed: () => _open(context, const LeaderboardScreen()), child: Text(context.l10n.commonSeeAll))),
            _WeeklyTop(weekKey: s.weekKey, myUid: s.uid, onMore: () => _open(context, const LeaderboardScreen())),
          ]),
        ),
      ),
    );
  }
}

/// Ana sayfa üst bölümü: avatar, karşılama, kullanıcının seçtiği rol ve tema (güneş/ay) butonu.
class HomeHeader extends StatelessWidget {
  final String displayName;
  final RoleDef role;
  final String? avatarId;
  final VoidCallback? onAvatarTap;
  const HomeHeader({super.key, required this.displayName, required this.role, this.avatarId, this.onAvatarTap});

  @override
  Widget build(BuildContext context) {
    final first = displayName.trim().split(RegExp(r'\s+')).first;
    return Row(children: [
      Semantics(
        button: true,
        label: context.l10n.homeProfileSemantics,
        child: GestureDetector(
          onTap: onAvatarTap,
          child: UserAvatar(name: displayName, avatarId: avatarId, size: 50),
        ),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _FittingTitle(
            first.isEmpty ? context.l10n.homeGreetingAnonymous : context.l10n.homeGreeting(first),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 3),
          Row(children: [
            Icon(role.icon, size: 15, color: AppColors.accent),
            const SizedBox(width: 4),
            Flexible(
              child: Text(context.l10n.roleLabel(role.id),
                  key: const Key('home-role'),
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: AppColors.accent, fontWeight: FontWeight.w700, fontSize: 13)),
            ),
          ]),
        ]),
      ),
      // Dil seçici, tema butonunun hemen solunda (aynı ölçü ve stil).
      const LanguagePickerButton(),
      const SizedBox(width: 8),
      const ThemeToggleButton(),
    ]);
  }
}

/// Tek satırlık başlık: sığıyorsa olduğu gibi; biraz taşıyorsa en fazla %15 küçülerek sığar
/// (dil seçici eklendikten sonra yaygın telefon genişliklerinde ad kesilmesin diye); çok uzunsa
/// önceki gibi "…" ile kısalır. Yazı tipi, renk ve tema değişmez.
class _FittingTitle extends StatelessWidget {
  final String text;
  final TextStyle? style;
  const _FittingTitle(this.text, {this.style});

  static const double _minScale = 0.85;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final effective = DefaultTextStyle.of(context).style.merge(style);
      final painter = TextPainter(
        text: TextSpan(text: text, style: effective),
        maxLines: 1,
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
      )..layout();
      final width = painter.width;
      painter.dispose();
      if (width <= box.maxWidth || width * _minScale > box.maxWidth) {
        return Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: style);
      }
      return FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.centerStart,
        child: Text(text, maxLines: 1, style: style),
      );
    });
  }
}

/// Güneş/ay simgeli tema düğmesi: tema anında değişir ve tercih kalıcı olarak kaydedilir.
class ThemeToggleButton extends StatelessWidget {
  const ThemeToggleButton({super.key});
  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Tooltip(
      message: dark ? context.l10n.themeSwitchToLight : context.l10n.themeSwitchToDark,
      child: Material(
        color: AppColors.card,
        shape: CircleBorder(side: BorderSide(color: AppColors.cardBorder)),
        child: InkWell(
          key: const Key('theme-toggle'),
          customBorder: const CircleBorder(),
          onTap: () => context.read<ThemeController>().toggle(Theme.of(context).brightness),
          child: SizedBox(
            width: 46,
            height: 46,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              transitionBuilder: (c, a) => RotationTransition(turns: Tween(begin: 0.75, end: 1.0).animate(a), child: FadeTransition(opacity: a, child: c)),
              child: Icon(
                dark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
                key: ValueKey(dark),
                color: dark ? AppColors.gold : AppColors.text,
                size: 22,
              ),
            ),
          ),
        ),
      ),
    );
  }
}


class _XpHero extends StatelessWidget {
  final int spendable;
  final int total;
  final int streak;
  final VoidCallback onMarket;
  const _XpHero({required this.spendable, required this.total, required this.streak, required this.onMarket});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return EkoCard(
      elevated: true,
      padding: const EdgeInsets.all(20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text(context.l10n.homeXpBalance, style: TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w600)),
          const Spacer(),
          StatusPill(
            label: streak > 0 ? context.l10n.homeStreakDays(streak) : context.l10n.homeStartStreak,
            color: AppColors.coral,
            icon: Icons.local_fire_department_rounded,
          ),
        ]),
        const SizedBox(height: 6),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Icon(Icons.bolt_rounded, color: AppColors.gold, size: 34),
          const SizedBox(width: 2),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: spendable.toDouble()),
            duration: const Duration(milliseconds: 700),
            curve: Curves.easeOutCubic,
            builder: (_, v, __) => Text(fmtNum(context, v.round()), style: t.displaySmall?.copyWith(fontSize: 36)),
          ),
          const SizedBox(width: 6),
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text('XP', style: TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w700)),
          ),
        ]),
        const SizedBox(height: 4),
        Text(context.l10n.homeTotalEarned(fmtNum(context, total)),
            style: TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
        const SizedBox(height: 14),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(44)),
          onPressed: onMarket,
          icon: Icon(Icons.storefront_rounded, size: 18, color: AppColors.accent),
          label: Text(context.l10n.homeExploreRewards),
        ),
      ]),
    );
  }
}

class _QuickAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  const _QuickAction({required this.icon, required this.label, required this.color, required this.onTap});
  @override
  Widget build(BuildContext context) {
    return EkoCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
      child: Column(children: [
        IconBadge(icon: icon, color: color, size: 40),
        const SizedBox(height: 8),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(label, maxLines: 1, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
        ),
      ]),
    );
  }
}

class _WeeklyTop extends StatelessWidget {
  final String weekKey;
  final String? myUid;
  final VoidCallback onMore;
  const _WeeklyTop({required this.weekKey, required this.myUid, required this.onMore});

  @override
  Widget build(BuildContext context) {
    // D1 (2026-11-28): gerçek zamanlı dinleyici yerine önbellekli tek seferlik sorgu (LeaderboardCache).
    final s = context.watch<AppSession>();
    if (myUid == null) return const LoadingView();
    return LeaderboardLoader(
      uid: myUid!,
      ownXp: s.totalXp,
      weekKey: weekKey,
      limit: 5,
      loading: const LoadingView(),
      errorBuilder: (context, e) => ErrorText(e),
      builder: (context, docs) {
        if (docs.isEmpty) {
          return EkoCard(
            child: EmptyState(
                icon: Icons.emoji_events_outlined,
                title: context.l10n.homeWeeklyEmptyTitle,
                subtitle: context.l10n.homeWeeklyEmptySubtitle),
          );
        }
        return EkoCard(
          onTap: onMore,
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Builder(builder: (context) {
            final xps = [for (final d in docs) (d.data['weeklyXp'] as num?)?.toInt() ?? 0];
            final ranks = competitionRanks(xps);
            return Column(children: [
              for (var i = 0; i < docs.length; i++)
                LeaderRow(
                  rank: ranks[i],
                  name: docs[i].data['displayName'] ?? '',
                  username: docs[i].data['username'] ?? '',
                  xp: xps[i],
                  me: docs[i].uid == myUid,
                  avatarId: docs[i].data['avatarId'] as String?,
                  verifyRank: () => LeaderboardCache.verifyRank(weekKey: weekKey, xp: xps[i]),
                ),
            ]);
          }),
        );
      },
    );
  }
}
