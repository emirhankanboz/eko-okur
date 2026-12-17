import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../services/repo.dart';
import '../../services/session.dart';
import '../../core/l10n.dart';
import '../../core/l10n_labels.dart';

class QuestsScreen extends StatelessWidget {
  const QuestsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    AppColors.watch(context); // açık/koyu değişiminde yeniden çizilir (önbellekli sayfa / const)
    final s = context.watch<AppSession>();
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.questsTitle)),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        Text(l10n.questsIntro, style: TextStyle(color: AppColors.textSecondary)),
        SectionTitle(l10n.questsDaily),
        DailyQuestList(uid: s.uid!, dayKey: s.dayKey),
        SectionTitle(l10n.questsWeekly),
        WeeklyQuestList(uid: s.uid!, weekKey: s.weekKey),
        SectionTitle(l10n.questsDailyCaps),
        _DailyCaps(uid: s.uid!, dayKey: s.dayKey),
      ]),
    );
  }
}

class _QuestTile extends StatelessWidget {
  final QuestDef q;
  final String scope; // 'daily' | 'weekly' — aynı kimlik ('eco') iki kapsamda da var
  final int progress;
  final bool done;
  const _QuestTile({required this.q, required this.scope, required this.progress, required this.done});
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: EkoCard(
        borderColor: done ? AppColors.primary : null,
        child: Row(children: [
          CircleAvatar(
            backgroundColor: done ? AppColors.primary : AppColors.surfaceAlt,
            child: Icon(done ? Icons.check : q.icon, color: done ? AppColors.onPrimary : AppColors.accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(context.l10n.questTitle(scope, q.id), style: const TextStyle(fontWeight: FontWeight.w700)),
              if (q.target > 1) ...[
                const SizedBox(height: 6),
                ProgressBar(value: progress / q.target, height: 6),
                const SizedBox(height: 4),
                Text('${progress.clamp(0, q.target)}/${q.target}', style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
              ],
            ]),
          ),
          const SizedBox(width: 8),
          Text('+${q.xp} XP', style: TextStyle(fontWeight: FontWeight.w800, color: done ? AppColors.accent : AppColors.textSecondary)),
        ]),
      ),
    );
  }
}

class DailyQuestList extends StatelessWidget {
  final String uid;
  final String dayKey;
  final bool compact;
  const DailyQuestList({super.key, required this.uid, required this.dayKey, this.compact = false});
  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Map<String, dynamic>?>(
      stream: Repo.period(uid, 'd_$dayKey'),
      builder: (context, snap) {
        final d = snap.data ?? const {};
        final quests = Map<String, dynamic>.from(d['quests'] as Map? ?? {});
        return Column(children: [
          for (final q in dailyQuests)
            _QuestTile(q: q, scope: 'daily', progress: quests[q.id] == true ? 1 : 0, done: quests[q.id] == true),
        ]);
      },
    );
  }
}

class WeeklyQuestList extends StatelessWidget {
  final String uid;
  final String weekKey;
  const WeeklyQuestList({super.key, required this.uid, required this.weekKey});
  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Map<String, dynamic>?>(
      stream: Repo.period(uid, 'w_$weekKey'),
      builder: (context, snap) {
        final w = snap.data ?? const {};
        final quests = Map<String, dynamic>.from(w['quests'] as Map? ?? {});
        int progressOf(String id) {
          switch (id) {
            case 'books':
              return (w['eligibleBooks'] as num?)?.toInt() ?? 0;
            case 'activeDays':
              return (w['activeDays'] as List?)?.length ?? 0;
            case 'eco':
              return (w['ecoCount'] as num?)?.toInt() ?? 0;
          }
          return 0;
        }

        return Column(children: [
          for (final q in weeklyQuests) _QuestTile(q: q, scope: 'weekly', progress: progressOf(q.id), done: quests[q.id] == true),
        ]);
      },
    );
  }
}

class _DailyCaps extends StatelessWidget {
  final String uid;
  final String dayKey;
  const _DailyCaps({required this.uid, required this.dayKey});
  @override
  Widget build(BuildContext context) {
    // Kategori kimlikleri (periods.xp.{book,eco,quiz,game}) değişmedi; yalnızca etiketler.
    final l10n = context.l10n;
    final labels = {'book': l10n.profileBooksStat, 'eco': l10n.capEco, 'quiz': l10n.capQuiz, 'game': l10n.capGame};
    return StreamBuilder<Map<String, dynamic>?>(
      stream: Repo.period(uid, 'd_$dayKey'),
      builder: (context, snap) {
        final xp = Map<String, dynamic>.from((snap.data ?? const {})['xp'] as Map? ?? {});
        return EkoCard(
          child: Column(children: [
            for (final e in labels.entries)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(children: [
                  SizedBox(width: 70, child: Text(e.value)),
                  Expanded(child: ProgressBar(value: ((xp[e.key] as num?) ?? 0) / XpRules.dailyCap, height: 8)),
                  const SizedBox(width: 10),
                  Text('${(xp[e.key] as num?)?.toInt() ?? 0}/${XpRules.dailyCap}'),
                ]),
              ),
          ]),
        );
      },
    );
  }
}
