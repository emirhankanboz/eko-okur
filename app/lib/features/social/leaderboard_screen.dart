import 'user_actions.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../services/leaderboard_cache.dart';
import '../../services/repo.dart';
import '../../services/session.dart';
import '../share/share_content.dart';
import '../share/share_sheet.dart';
import '../../core/l10n.dart';

class LeaderRow extends StatelessWidget {
  final int rank;
  final String name;
  final String username;
  final int xp;
  final bool me;
  /// Yalnızca `me == true` ve `rank <= 3` olduğunda dolu gelir (gerçek, doğrulanmış sıra ve XP);
  /// bu satır bir paylaşım düğmesi gösterir. Başkasının kartı oluşturulmaz.
  final bool weekly;
  final bool friendsOnly;
  final String? avatarId;
  const LeaderRow({
    super.key,
    required this.rank,
    required this.name,
    required this.username,
    required this.xp,
    this.me = false,
    this.weekly = true,
    this.friendsOnly = false,
    this.avatarId,
    this.onTap,
    this.verifyRank,
  });

  /// D1 (2026-11-28): paylaşım kartından ÖNCE güncel sırayı doğrular (önbellekteki sıra ≤5 dk eski olabilir). Dönen
  /// sıra 3'ten büyükse kart oluşturulmaz; hata olursa kart oluşturulmaz. null: doğrulama yok (yalnızca testler).
  final Future<int> Function()? verifyRank;

  /// Başka bir kullanıcının satırına dokununca (şikâyet / engelleme, 2026-11-28). Kendi satırında null.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final medal = rank == 1 ? '🥇' : rank == 2 ? '🥈' : rank == 3 ? '🥉' : null;
    final l10n = context.l10n;
    final shareCard = me
        ? ShareContent.leaderboardRank(
            l10n: l10n, rank: rank, displayName: name, username: username, weekly: weekly, friendsOnly: friendsOnly, xp: xp)
        : null;
    final row = Container(
      color: me ? AppColors.primary.withValues(alpha: 0.15) : null,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(children: [
        SizedBox(
          width: 36,
          child: medal != null
              ? Text(medal, style: const TextStyle(fontSize: 22))
              : Text('$rank', style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.textSecondary)),
        ),
        UserAvatar(name: name, avatarId: avatarId, size: 36),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(me ? l10n.leaderYouSuffix(name) : name,
                style: const TextStyle(fontWeight: FontWeight.w700), overflow: TextOverflow.ellipsis),
            Text('@$username', style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
          ]),
        ),
        Text(l10n.commonXp(fmtNum(context, xp)), style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.accent)),
        if (shareCard != null) ...[
          const SizedBox(width: 4),
          IconButton(
            tooltip: l10n.leaderShareTooltip,
            visualDensity: VisualDensity.compact,
            icon: Icon(Icons.ios_share_rounded, size: 18, color: AppColors.gold),
            onPressed: () => _share(context),
          ),
        ],
      ]),
    );
    return onTap == null ? row : InkWell(onTap: onTap, child: row);
  }

  Future<void> _share(BuildContext context) async {
    final l10n = context.l10n;
    var r = rank;
    final v = verifyRank;
    if (v != null) {
      try {
        r = await v();
      } catch (_) {
        if (context.mounted) showSnack(context, l10n.leaderShareVerifyFailed, error: true);
        return;
      }
    }
    if (!context.mounted) return;
    final card = ShareContent.leaderboardRank(
        l10n: l10n, rank: r, displayName: name, username: username, weekly: weekly, friendsOnly: friendsOnly, xp: xp);
    if (card == null) {
      showSnack(context, l10n.leaderShareNotTop3(r), error: true);
      return;
    }
    await showSharePreview(context, card);
  }
}

class LeaderboardScreen extends StatefulWidget {
  const LeaderboardScreen({super.key});
  @override
  State<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends State<LeaderboardScreen> {
  bool _friends = false;
  bool _weekly = true;

  @override
  Widget build(BuildContext context) {
    AppColors.watch(context); // açık/koyu değişiminde yeniden çizilir (önbellekli sayfa / const)
    final s = context.watch<AppSession>();
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.leaderboardScreenTitle)),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: SegmentedButton<bool>(
            segments: [
              ButtonSegment(value: true, label: Text(l10n.friendsTitle), icon: const Icon(Icons.group)),
              ButtonSegment(value: false, label: Text(l10n.leaderScopeEveryone), icon: const Icon(Icons.public)),
            ],
            selected: {_friends},
            onSelectionChanged: (v) => setState(() => _friends = v.first),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: SegmentedButton<bool>(
            segments: [
              ButtonSegment(value: true, label: Text(l10n.questsWeekly)),
              ButtonSegment(value: false, label: Text(l10n.leaderAllTime)),
            ],
            selected: {_weekly},
            onSelectionChanged: (v) => setState(() => _weekly = v.first),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            _weekly ? l10n.leaderWeeklyNote(s.weekKey) : l10n.leaderAllTimeNote,
            style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
          ),
        ),
        const SizedBox(height: 8),
        Expanded(child: _friends ? _FriendsBoard(weekly: _weekly) : _GlobalBoard(weekly: _weekly)),
      ]),
    );
  }
}

int _xpOf(Map<String, dynamic> p, bool weekly, String weekKey) {
  if (!weekly) return (p['totalXp'] as num?)?.toInt() ?? 0;
  return p['weekKey'] == weekKey ? (p['weeklyXp'] as num?)?.toInt() ?? 0 : 0;
}

class _GlobalBoard extends StatelessWidget {
  final bool weekly;
  const _GlobalBoard({required this.weekly});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppSession>();
    // D1 (2026-11-28): önbellekli tek seferlik sorgu + aşağı çekerek yenileme (gerçek zamanlı dinleyici yok).
    return LeaderboardLoader(
      key: ValueKey('global-$weekly'),
      uid: s.uid!,
      ownXp: s.totalXp,
      weekKey: weekly ? s.weekKey : null,
      limit: 50,
      refreshable: true,
      ownProfile: {'displayName': s.displayName, 'username': s.username, 'avatarId': s.avatarId},
      loading: const LoadingView(),
      errorBuilder: (context, e) => ErrorText(e),
      builder: (context, docs) {
        if (docs.isEmpty) {
          return ListView(children: [EmptyState(icon: Icons.emoji_events_outlined, title: context.l10n.leaderEmpty)]);
        }
        final ranks = competitionRanks([for (final d in docs) _xpOf(d.data, weekly, s.weekKey)]);
        return ListView.builder(
          physics: const AlwaysScrollableScrollPhysics(),
          itemCount: docs.length,
          itemBuilder: (_, i) {
            final p = docs[i].data;
            final xp = _xpOf(p, weekly, s.weekKey);
            return LeaderRow(
              rank: ranks[i],
              name: p['displayName'] ?? '',
              username: p['username'] ?? '',
              xp: xp,
              me: docs[i].uid == s.uid,
              weekly: weekly,
              avatarId: p['avatarId'] as String?,
              verifyRank: () => LeaderboardCache.verifyRank(weekKey: weekly ? s.weekKey : null, xp: xp),
              onTap: docs[i].uid == s.uid
                  ? null
                  : () => showUserActions(context,
                      uid: docs[i].uid,
                      username: '${p['username'] ?? ''}',
                      displayName: '${p['displayName'] ?? ''}',
                      avatarId: p['avatarId'] as String?),
            );
          },
        );
      },
    );
  }
}

class _FriendsBoard extends StatelessWidget {
  final bool weekly;
  const _FriendsBoard({required this.weekly});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppSession>();
    return StreamBuilder(
      stream: Repo.friends(s.uid!),
      builder: (context, fs) {
        if (fs.hasError) return ErrorText(fs.error!);
        if (!fs.hasData) return const LoadingView();
        final ids = [s.uid!, ...fs.data!.docs.map((d) => d.id)];
        return FutureBuilder<List<Map<String, dynamic>>>(
          key: ValueKey(ids.join(',')),
          future: Repo.profilesByIds(ids),
          builder: (context, ps) {
            if (ps.hasError) return ErrorText(ps.error!);
            if (!ps.hasData) return const LoadingView();
            final list = [...ps.data!]..sort((a, b) => _xpOf(b, weekly, s.weekKey).compareTo(_xpOf(a, weekly, s.weekKey)));
            final ranks = competitionRanks([for (final p in list) _xpOf(p, weekly, s.weekKey)]);
            return ListView(children: [
              for (var i = 0; i < list.length; i++)
                LeaderRow(
                  rank: ranks[i],
                  name: list[i]['displayName'] ?? '',
                  username: list[i]['username'] ?? '',
                  xp: _xpOf(list[i], weekly, s.weekKey),
                  me: list[i]['uid'] == s.uid,
                  weekly: weekly,
                  friendsOnly: true,
                  avatarId: list[i]['avatarId'] as String?,
                  // Arkadaş sıralaması: paylaşımda arkadaş profilleri BİR KEZ yeniden okunur (arkadaş sayısı kadar).
                  verifyRank: () async {
                    final fresh = await Repo.profilesByIds(ids);
                    final mine = _xpOf(fresh.firstWhere((p) => p['uid'] == s.uid, orElse: () => const {}), weekly, s.weekKey);
                    return fresh.where((p) => _xpOf(p, weekly, s.weekKey) > mine).length + 1;
                  },
                  onTap: list[i]['uid'] == s.uid
                      ? null
                      : () => showUserActions(context,
                          uid: '${list[i]['uid']}',
                          username: '${list[i]['username'] ?? ''}',
                          displayName: '${list[i]['displayName'] ?? ''}',
                          avatarId: list[i]['avatarId'] as String?),
                ),
              if (list.length == 1)
                EmptyState(
                    icon: Icons.group_add_outlined,
                    title: context.l10n.friendsEmptyTitle,
                    subtitle: context.l10n.leaderFriendsEmptySubtitle),
            ]);
          },
        );
      },
    );
  }
}
