import 'user_actions.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/api.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../services/repo.dart';
import '../../services/session.dart';
import 'duels_tab.dart';
import '../../core/l10n.dart';

class FriendsScreen extends StatelessWidget {
  const FriendsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    AppColors.watch(context); // açık/koyu değişiminde yeniden çizilir (önbellekli sayfa / const)
    final uid = context.watch<AppSession>().uid!;
    final l10n = context.l10n;
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.friendsTitle),
          bottom: TabBar(isScrollable: true, tabs: [
            Tab(text: l10n.friendsTabMine),
            Tab(
              child: StreamBuilder(
                stream: Repo.incomingRequests(uid),
                builder: (_, s) {
                  final n = s.data?.docs.length ?? 0;
                  if (n == 0) return Text(l10n.friendsTabRequests);
                  return Row(mainAxisSize: MainAxisSize.min, children: [
                    Text(l10n.friendsTabRequestsCount(n)),
                    const SizedBox(width: 6),
                    NotificationDot(size: 7, background: AppColors.background),
                  ]);
                },
              ),
            ),
            Tab(text: l10n.friendsTabSearch),
            Tab(
              child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: duelsStream(uid),
                builder: (_, s) {
                  final pending = s.hasData && hasPendingDuelAttention(s.data!.docs.map((d) => d.data()));
                  if (!pending) return Text(l10n.friendsTabDuels);
                  return Row(mainAxisSize: MainAxisSize.min, children: [
                    Text(l10n.friendsTabDuels),
                    const SizedBox(width: 6),
                    NotificationDot(size: 7, background: AppColors.background),
                  ]);
                },
              ),
            ),
          ]),
        ),
        body: TabBarView(children: [_FriendList(uid: uid), _Requests(uid: uid), _Search(), DuelsTab(uid: uid)]),
      ),
    );
  }
}

Future<void> _run(BuildContext context, Future<Map<String, dynamic>> Function() fn, String okMsg) async {
  try {
    await fn();
    if (context.mounted) showSnack(context, okMsg);
  } catch (e) {
    if (context.mounted) showSnack(context, authErrorMessage(e, context.l10n), error: true);
  }
}

class _FriendList extends StatelessWidget {
  final String uid;
  const _FriendList({required this.uid});
  @override
  Widget build(BuildContext context) {
    return StreamBuilder(
      stream: Repo.friends(uid),
      builder: (context, snap) {
        if (snap.hasError) return ErrorText(snap.error!);
        if (!snap.hasData) return const LoadingView();
        final docs = snap.data!.docs;
        if (docs.isEmpty) {
          return EmptyState(
              icon: Icons.group_outlined, title: context.l10n.friendsEmptyTitle, subtitle: context.l10n.friendsEmptySubtitle);
        }
        return ListView.builder(
          padding: const EdgeInsets.all(12),
          itemCount: docs.length,
          itemBuilder: (_, i) {
            final f = docs[i].data();
            return ListTile(
              // Şikâyet / engelleme (2026-11-28)
              onTap: () => showUserActions(context,
                  uid: docs[i].id,
                  username: '${f['username']}',
                  displayName: '${f['displayName'] ?? ''}',
                  avatarId: f['avatarId'] as String?),
              leading: UserAvatar(name: (f['displayName'] as String?) ?? '', avatarId: f['avatarId'] as String?, size: 40),
              title: Text(f['displayName'] ?? ''),
              subtitle: Text('@${f['username']}'),
              trailing: IconButton(
                icon: Icon(Icons.person_remove_outlined, color: AppColors.textSecondary),
                onPressed: () async {
                  final l10n = context.l10n;
                  final ok = await confirmDialog(context, l10n.friendRemoveTitle, l10n.friendRemoveBody('${f['username']}'),
                      danger: true, confirm: l10n.friendRemoveConfirm);
                  if (ok && context.mounted) {
                    await _run(context, () => Api.call('removeFriend', {'friendUid': docs[i].id}), l10n.friendRemoved);
                  }
                },
              ),
            );
          },
        );
      },
    );
  }
}

class _Requests extends StatelessWidget {
  final String uid;
  const _Requests({required this.uid});
  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ListView(padding: const EdgeInsets.all(12), children: [
      SectionTitle(l10n.friendsIncoming),
      StreamBuilder(
        stream: Repo.incomingRequests(uid),
        builder: (context, snap) {
          if (snap.hasError) return ErrorText(snap.error!);
          final docs = snap.data?.docs ?? [];
          if (docs.isEmpty) return Text(l10n.friendsNoPending, style: TextStyle(color: AppColors.textSecondary));
          return Column(children: [
            for (final d in docs)
              ListTile(
                onTap: () => showUserActions(context,
                    uid: '${d.data()['from']}',
                    username: '${d.data()['fromUsername']}',
                    displayName: '${d.data()['fromDisplayName'] ?? ''}',
                    avatarId: d.data()['fromAvatarId'] as String?),
                leading: UserAvatar(
                    name: (d.data()['fromDisplayName'] as String?) ?? '',
                    avatarId: d.data()['fromAvatarId'] as String?,
                    size: 40),
                title: Text(d.data()['fromDisplayName'] ?? ''),
                subtitle: Text('@${d.data()['fromUsername']}'),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  IconButton(
                    tooltip: l10n.friendReject,
                    icon: Icon(Icons.close, color: AppColors.danger),
                    onPressed: () => _run(context, () => Api.call('respondFriendRequest', {'requestId': d.id, 'accept': false}),
                        l10n.friendRequestRejected),
                  ),
                  IconButton(
                    tooltip: l10n.friendAccept,
                    icon: Icon(Icons.check, color: AppColors.primary),
                    onPressed: () => _run(context, () => Api.call('respondFriendRequest', {'requestId': d.id, 'accept': true}),
                        l10n.friendNowFriends),
                  ),
                ]),
              ),
          ]);
        },
      ),
      SectionTitle(l10n.friendsOutgoing),
      StreamBuilder(
        stream: Repo.outgoingRequests(uid),
        builder: (context, snap) {
          final docs = snap.data?.docs ?? [];
          if (docs.isEmpty) return Text(l10n.friendsNoPending, style: TextStyle(color: AppColors.textSecondary));
          return Column(children: [
            for (final d in docs)
              ListTile(
                onTap: () => showUserActions(context,
                    uid: '${d.data()['to']}',
                    username: '${d.data()['toUsername']}',
                    displayName: '${d.data()['toDisplayName'] ?? ''}',
                    avatarId: d.data()['toAvatarId'] as String?),
                leading: UserAvatar(
                    name: (d.data()['toDisplayName'] as String?) ?? '',
                    avatarId: d.data()['toAvatarId'] as String?,
                    size: 40),
                title: Text(d.data()['toDisplayName'] ?? ''),
                subtitle: Text(l10n.friendOutgoingPending('${d.data()['toUsername']}')),
                trailing: TextButton(
                  onPressed: () =>
                      _run(context, () => Api.call('cancelFriendRequest', {'to': d.data()['to']}), l10n.friendRequestWithdrawn),
                  child: Text(l10n.friendWithdraw),
                ),
              ),
          ]);
        },
      ),
    ]);
  }
}

class _Search extends StatefulWidget {
  const _Search();
  @override
  State<_Search> createState() => _SearchState();
}

class _SearchState extends State<_Search> {
  final _ctrl = TextEditingController();
  Timer? _debounce;
  List<Map<String, dynamic>> _results = [];
  bool _loading = false;

  @override
  void dispose() {
    _debounce?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  void _onChanged(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () async {
      setState(() => _loading = true);
      try {
        final r = await Repo.searchUsers(v);
        if (mounted) setState(() => _results = r);
      } finally {
        if (mounted) setState(() => _loading = false);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final me = context.watch<AppSession>().uid;
    final l10n = context.l10n;
    return ListView(padding: const EdgeInsets.all(16), children: [
      TextField(
        controller: _ctrl,
        onChanged: _onChanged,
        autocorrect: false,
        decoration: InputDecoration(labelText: l10n.friendSearchLabel, prefixIcon: const Icon(Icons.search)),
      ),
      const SizedBox(height: 12),
      if (_loading) const LinearProgressIndicator(),
      for (final u in _results.where((u) => u['uid'] != me))
        ListTile(
          onTap: () => showUserActions(context,
              uid: '${u['uid']}',
              username: '${u['username']}',
              displayName: '${u['displayName'] ?? ''}',
              avatarId: u['avatarId'] as String?),
          leading: UserAvatar(name: (u['displayName'] as String?) ?? '', avatarId: u['avatarId'] as String?, size: 40),
          title: Text(u['displayName'] ?? ''),
          subtitle: Text('@${u['username']} · ${l10n.commonXp(fmtNum(context, (u['totalXp'] as num?) ?? 0))}'),
          trailing: FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(90, 40)),
            onPressed: () async {
              try {
                final r = await Api.call('sendFriendRequest', {'username': u['username']});
                if (context.mounted) {
                  showSnack(context, r['status'] == 'accepted' ? l10n.friendNowFriends : l10n.friendRequestSent);
                }
              } catch (e) {
                if (context.mounted) showSnack(context, authErrorMessage(e, l10n), error: true);
              }
            },
            child: Text(l10n.friendAdd),
          ),
        ),
      if (!_loading && _ctrl.text.trim().length >= 2 && _results.where((u) => u['uid'] != me).isEmpty)
        EmptyState(icon: Icons.person_search_outlined, title: l10n.friendNotFound),
    ]);
  }
}
