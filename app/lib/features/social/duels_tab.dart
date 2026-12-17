import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api.dart';
import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../services/session.dart';
import 'start_duel_screen.dart';
import 'duel_play_screen.dart';
import '../../core/l10n.dart';
import '../../core/l10n_labels.dart';

/// Bir düello kartının (users/{uid}/duels/{id}) sunduğu genel durum.
enum DuelFilter { active, completed, cancelled, expired }

String _overallStatusFor(DuelFilter f) => switch (f) {
      DuelFilter.active => 'open',
      DuelFilter.completed => 'completed',
      DuelFilter.cancelled => 'cancelled',
      DuelFilter.expired => 'voided',
    };

/// Filtre etiketi seçili dilde ([l10n] verilmezse Türkçe).
String duelFilterLabel(DuelFilter f, [AppLocalizations? l10n]) {
  final l = l10n ?? templateL10n;
  return switch (f) {
    DuelFilter.active => l.duelFilterActive,
    DuelFilter.completed => l.duelFilterCompleted,
    DuelFilter.cancelled => l.duelFilterCancelled,
    DuelFilter.expired => l.duelFilterExpired,
  };
}

String _emptyTitle(DuelFilter f, AppLocalizations l) => switch (f) {
      DuelFilter.active => l.duelEmptyActiveTitle,
      DuelFilter.completed => l.duelEmptyCompleted,
      DuelFilter.cancelled => l.duelEmptyCancelled,
      DuelFilter.expired => l.duelEmptyExpired,
    };

/// Arkadaşlar ekranının 4. sekmesi: düello geçmişi, istatistikler ve yeni düello başlatma.
/// Tüm liste TEK bir sorgudan (Repo.myDuels) gelir; filtre sekmeleri istemci tarafında
/// uygulanır (ek composite index gerekmez, DECISIONS/plan ile uyumlu).
class DuelsTab extends StatefulWidget {
  final String uid;
  const DuelsTab({super.key, required this.uid});
  @override
  State<DuelsTab> createState() => _DuelsTabState();
}

class _DuelsTabState extends State<DuelsTab> {
  DuelFilter _filter = DuelFilter.active;

  @override
  Widget build(BuildContext context) {
    // Galibiyet/mağlubiyet/beraberlik: tüm zamanların doğru sayısı için kullanıcı profilindeki
    // sunucu-tutulan sayaçlardan (AppSession.duelWins/...) okunur — aşağıdaki liste yalnızca
    // en güncel 200 kartla sınırlıdır ve istatistik için kullanılmaz (bkz. session.dart).
    final session = context.watch<AppSession>();
    final l10n = context.l10n;
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: duelsStream(widget.uid),
      builder: (context, snap) {
        if (snap.hasError) return ErrorText(snap.error!);
        if (!snap.hasData) return const LoadingView();
        final docs = snap.data!.docs;
        final filtered = docs.where((d) => d.data()['overallStatus'] == _overallStatusFor(_filter)).toList();

        return ListView(padding: const EdgeInsets.all(12), children: [
          Row(children: [
            Expanded(
                child: StatTile(
                    label: l10n.duelStatWins, value: '${session.duelWins}', icon: Icons.emoji_events_outlined, color: AppColors.gold)),
            const SizedBox(width: 10),
            Expanded(
                child: StatTile(
                    label: l10n.duelStatLosses, value: '${session.duelLosses}', icon: Icons.close_rounded, color: AppColors.danger)),
            const SizedBox(width: 10),
            Expanded(
                child: StatTile(
                    label: l10n.duelStatDraws, value: '${session.duelDraws}', icon: Icons.handshake_outlined, color: AppColors.info)),
          ]),
          const SizedBox(height: 14),
          FilledButton.icon(
            icon: const Icon(Icons.flash_on_rounded),
            label: Text(l10n.duelStartNew),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const StartDuelScreen())),
          ),
          const SizedBox(height: 18),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              for (final f in DuelFilter.values)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(duelFilterLabel(f, l10n)),
                    selected: _filter == f,
                    onSelected: (_) => setState(() => _filter = f),
                  ),
                ),
            ]),
          ),
          const SizedBox(height: 12),
          if (filtered.isEmpty)
            EmptyState(
              icon: Icons.sports_kabaddi_outlined,
              title: _emptyTitle(_filter, l10n),
              subtitle: _filter == DuelFilter.active ? l10n.duelEmptyActiveSubtitle : null,
            )
          else
            for (final d in filtered) _DuelCard(uid: widget.uid, doc: d),
        ]);
      },
    );
  }
}

/// Yalnızca ilgili diğer widget'lar (sekme bildirim noktası) için dışa açılan akış.
Stream<QuerySnapshot<Map<String, dynamic>>> duelsStream(String uid) =>
    FirebaseFirestore.instance.collection('users').doc(uid).collection('duels').orderBy('createdAtMs', descending: true).limit(200).snapshots();

/// Sekme başlığında bildirim noktası: üzerime kalan (henüz başlamadığım) açık bir düello var mı?
/// Firestore'dan bağımsız saf fonksiyon (bkz. BookStatsView.fromBooks ile aynı yaklaşım):
/// widget testlerinde gerçek Firestore olmadan doğrulanabilir.
bool hasPendingDuelAttention(Iterable<Map<String, dynamic>> cards) =>
    cards.any((c) => c['overallStatus'] == 'open' && c['myLegStatus'] == 'not_started');

class _DuelCard extends StatelessWidget {
  final String uid;
  final QueryDocumentSnapshot<Map<String, dynamic>> doc;
  const _DuelCard({required this.uid, required this.doc});

  @override
  Widget build(BuildContext context) {
    final d = doc.data();
    final overall = d['overallStatus'] as String? ?? 'open';
    final myLeg = d['myLegStatus'] as String? ?? 'not_started';
    final invitedByMe = d['invitedByMe'] == true;
    final categoryId = d['category'] as String?;
    final l10n = context.l10n;
    final categoryLabel =
        categoryId != null && quizCategories.containsKey(categoryId) ? l10n.quizCategoryLabel(categoryId) : null;
    // Rakip hesabını sildiyse kimlik alanları sunucuda kaldırılır (opponentDeleted) → yerelleştirilmiş ifade.
    final opponentName = duelOpponentName(d, l10n);

    // Durum kimlikleri (overallStatus / outcome / myLegStatus) değişmedi; yalnızca etiketler.
    final (statusLabel, statusColor) = switch (overall) {
      'completed' => switch (d['outcome']) {
          'win' => (l10n.duelYouWon, AppColors.gold),
          'loss' => (l10n.duelYouLost, AppColors.danger),
          'draw' => (l10n.duelDraw, AppColors.info),
          _ => (l10n.claimStatusCompleted, AppColors.textSecondary),
        },
      'cancelled' => (l10n.claimStatusCancelled, AppColors.textMuted),
      'voided' => (l10n.duelExpired, AppColors.warning),
      _ => switch (myLeg) {
          'done' => (l10n.duelWaitingOpponent, AppColors.info),
          'in_progress' => (l10n.duelInProgress, AppColors.primary),
          _ => (invitedByMe ? l10n.duelAwaitingReply : l10n.duelYourTurn, AppColors.gold),
        },
    };

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: EkoCard(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => DuelPlayScreen(duelId: doc.id, initialCard: d)),
        ),
        child: Row(children: [
          UserAvatar(name: opponentName, avatarId: duelOpponentAvatarId(d), size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(opponentName, style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(categoryLabel ?? l10n.quizTitle, style: TextStyle(color: AppColors.textSecondary, fontSize: 12.5)),
              if (overall == 'completed')
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text('${d['myScore'] ?? '-'} / ${d['oppScore'] ?? '-'}', style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                ),
            ]),
          ),
          const SizedBox(width: 8),
          StatusPill(label: statusLabel, color: statusColor),
          if (invitedByMe && overall == 'open' && myLeg == 'not_started')
            IconButton(
              tooltip: l10n.duelCancelAction,
              icon: Icon(Icons.close_rounded, color: AppColors.textMuted, size: 20),
              onPressed: () => _cancel(context, doc.id),
            ),
        ]),
      ),
    );
  }

  Future<void> _cancel(BuildContext context, String duelId) async {
    final l10n = context.l10n;
    final ok = await confirmDialog(context, l10n.duelCancelTitle, l10n.duelCancelBody, danger: true, confirm: l10n.duelCancelAction);
    if (!ok || !context.mounted) return;
    try {
      final r = await Api.call('cancelDuel', {'duelId': duelId});
      if (!context.mounted) return;
      if (r['ok'] == true) {
        showSnack(context, l10n.duelCancelled);
      } else {
        showSnack(context, l10n.duelCannotCancel, error: true);
      }
    } catch (e) {
      if (context.mounted) showSnack(context, authErrorMessage(e, l10n), error: true);
    }
  }
}
