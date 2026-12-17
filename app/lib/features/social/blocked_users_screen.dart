import 'package:flutter/material.dart';

import '../../core/api.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

/// Profil > Engellenen kullanıcılar (2026-11-28): liste sunucudan (`listBlockedUsers`, tek çağrı) gelir; engel
/// kaldırılabilir. Hesabı silinmiş kullanıcı "Silinmiş kullanıcı" olarak görünür.
class BlockedUsersScreen extends StatefulWidget {
  const BlockedUsersScreen({super.key});
  @override
  State<BlockedUsersScreen> createState() => _BlockedUsersScreenState();
}

class _BlockedUsersScreenState extends State<BlockedUsersScreen> {
  late Future<List<Map<String, dynamic>>> _future = _load();
  final Set<String> _busy = {};

  Future<List<Map<String, dynamic>>> _load() async {
    final r = await Api.call('listBlockedUsers');
    return List<Map<String, dynamic>>.from((r['users'] as List? ?? const []).map((e) => Map<String, dynamic>.from(e as Map)));
  }

  Future<void> _unblock(String uid) async {
    final l10n = context.l10n;
    setState(() => _busy.add(uid));
    try {
      await Api.call('unblockUser', {'uid': uid});
      if (!mounted) return;
      showSnack(context, l10n.unblockDone);
      setState(() {
        _future = _load();
      });
    } catch (e) {
      if (mounted) showSnack(context, authErrorMessage(e, l10n), error: true);
    } finally {
      if (mounted) setState(() => _busy.remove(uid));
    }
  }

  @override
  Widget build(BuildContext context) {
    AppColors.watch(context); // açık/koyu değişiminde yeniden çizilir (önbellekli sayfa / const)
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.blockedUsersTitle)),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _future,
        builder: (context, snap) {
          if (snap.hasError) return ErrorText(snap.error!);
          if (!snap.hasData) return const LoadingView();
          final users = snap.data!;
          if (users.isEmpty) return EmptyState(icon: Icons.block_outlined, title: l10n.blockedUsersEmpty);
          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: users.length,
            itemBuilder: (_, i) {
              final u = users[i];
              final deleted = u['deleted'] == true;
              final name = deleted ? l10n.deletedUserName : (u['displayName'] as String? ?? '');
              final uid = u['uid'] as String;
              return ListTile(
                leading: UserAvatar(name: name, avatarId: deleted ? null : u['avatarId'] as String?, size: 40),
                title: Text(name),
                subtitle: deleted ? null : Text('@${u['username']}'),
                trailing: OutlinedButton(
                  key: Key('unblock-$uid'),
                  // Temadaki tam genişlik varsayılanı ListTile'ın sağında kullanılamaz (arama ekranındaki düğmeyle aynı).
                  style: OutlinedButton.styleFrom(minimumSize: const Size(90, 40)),
                  onPressed: _busy.contains(uid) ? null : () => _unblock(uid),
                  child: Text(l10n.userActionsUnblock),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
