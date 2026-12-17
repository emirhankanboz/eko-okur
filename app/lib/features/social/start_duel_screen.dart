import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api.dart';
import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../services/repo.dart';
import '../../services/session.dart';
import 'duel_play_screen.dart';
import '../../core/l10n.dart';
import '../../core/l10n_labels.dart';

/// Arkadaş + kategori seçerek yeni bir düello daveti gönderir. Oluşturulunca davet eden
/// kişi de hemen kendi bölümüne başlayabilir (bkz. DECISIONS: iki oyuncu birbirinden
/// bağımsız başlar; ayrı bir "kabul/ret" ekranı yoktur).
class StartDuelScreen extends StatefulWidget {
  const StartDuelScreen({super.key});
  @override
  State<StartDuelScreen> createState() => _StartDuelScreenState();
}

class _StartDuelScreenState extends State<StartDuelScreen> {
  String? _friendUid;
  String? _friendName;
  String _category = quizCategories.keys.first;
  bool _sending = false;

  Future<void> _send() async {
    if (_friendUid == null) return;
    setState(() => _sending = true);
    try {
      final r = await Api.call('startDuel', {'toUid': _friendUid, 'category': _category});
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => DuelPlayScreen(duelId: r['duelId'] as String)),
      );
    } catch (e) {
      if (mounted) showSnack(context, authErrorMessage(e, context.l10n), error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    AppColors.watch(context); // açık/koyu değişiminde yeniden çizilir (önbellekli sayfa / const)
    final uid = context.watch<AppSession>().uid!;
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.duelNewTitle)),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(20), children: [
          SectionTitle(l10n.duelPickFriend),
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: Repo.friends(uid),
            builder: (context, snap) {
              if (snap.hasError) return ErrorText(snap.error!);
              if (!snap.hasData) return const LoadingView();
              final docs = snap.data!.docs;
              if (docs.isEmpty) {
                return EmptyState(
                  icon: Icons.group_outlined,
                  title: l10n.duelNoFriendsTitle,
                  subtitle: l10n.duelNoFriendsSubtitle,
                );
              }
              return Column(children: [
                for (final doc in docs)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: EkoCard(
                      borderColor: _friendUid == doc.id ? AppColors.primary : null,
                      color: _friendUid == doc.id ? AppColors.primary.withValues(alpha: 0.12) : null,
                      onTap: () => setState(() {
                        _friendUid = doc.id;
                        _friendName = doc.data()['displayName'] as String?;
                      }),
                      child: Row(children: [
                        UserAvatar(name: (doc.data()['displayName'] as String?) ?? '', avatarId: doc.data()['avatarId'] as String?, size: 40),
                        const SizedBox(width: 12),
                        Expanded(child: Text(doc.data()['displayName'] ?? '', style: const TextStyle(fontWeight: FontWeight.w600))),
                        if (_friendUid == doc.id) Icon(Icons.check_circle_rounded, color: AppColors.primary),
                      ]),
                    ),
                  ),
              ]);
            },
          ),
          SectionTitle(l10n.duelPickCategory, subtitle: l10n.duelPickCategorySubtitle),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final entry in quizCategories.entries)
              ChoiceChip(
                avatar: Icon(entry.value.$2, size: 18),
                label: Text(l10n.quizCategoryLabel(entry.key)),
                selected: _category == entry.key,
                onSelected: (_) => setState(() => _category = entry.key),
              ),
          ]),
          const SizedBox(height: 28),
          FilledButton(
            onPressed: _friendUid == null || _sending ? null : _send,
            child: _sending
                ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
                : Text(_friendName == null ? l10n.duelSend : l10n.duelSendTo(_friendName!)),
          ),
        ]),
      ),
    );
  }
}
