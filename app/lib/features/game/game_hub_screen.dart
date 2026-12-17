import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../services/session.dart';
import '../quiz/quiz_screen.dart';
import 'waste_game_screen.dart';
import '../../core/l10n.dart';
import '../../core/l10n_labels.dart';

class GameHubScreen extends StatefulWidget {
  const GameHubScreen({super.key});
  @override
  State<GameHubScreen> createState() => _GameHubScreenState();
}

class _GameHubScreenState extends State<GameHubScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppSession>();
    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(20), children: [
          Text(context.l10n.gameArenaTitle, style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 8),
          Align(alignment: Alignment.centerLeft, child: XpChip(xp: s.spendableXp)),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(30)),
            child: Row(children: [
              _seg(0, '♻️ ${context.l10n.gameWasteHunterName}'),
              _seg(1, '🧠 ${context.l10n.quizTitle}'),
            ]),
          ),
          const SizedBox(height: 24),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: _tab == 0 ? const _WasteIntro(key: ValueKey(0)) : const _QuizIntro(key: ValueKey(1)),
          ),
        ]),
      ),
    );
  }

  Widget _seg(int i, String label) => Expanded(
        child: GestureDetector(
          onTap: () => setState(() => _tab = i),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: _tab == i ? AppColors.primary : Colors.transparent,
              borderRadius: BorderRadius.circular(26),
            ),
            child: Text(label, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
        ),
      );
}

class _WasteIntro extends StatelessWidget {
  const _WasteIntro({super.key});
  @override
  Widget build(BuildContext context) {
    return Column(children: [
      const Text('🗑️', style: TextStyle(fontSize: 90)),
      const SizedBox(height: 8),
      Text(context.l10n.gameWasteHunterName, style: Theme.of(context).textTheme.headlineMedium),
      const SizedBox(height: 10),
      Text(
        context.l10n.gameWasteIntro,
        textAlign: TextAlign.center,
        style: TextStyle(color: AppColors.textSecondary),
      ),
      const SizedBox(height: 24),
      SizedBox(
        width: 220,
        child: FilledButton(
          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const WasteGameScreen())),
          child: Text(context.l10n.gameStart),
        ),
      ),
    ]);
  }
}

class _QuizIntro extends StatelessWidget {
  const _QuizIntro({super.key});
  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(
        context.l10n.quizIntro,
        style: TextStyle(color: AppColors.textSecondary),
      ),
      const SizedBox(height: 16),
      for (final e in quizCategories.entries)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: EkoCard(
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => QuizScreen(category: e.key))),
            child: Row(children: [
              CircleAvatar(radius: 26, backgroundColor: AppColors.surfaceAlt, child: Icon(e.value.$2, color: AppColors.accent)),
              const SizedBox(width: 14),
              Expanded(child: Text(context.l10n.quizCategoryLabel(e.key), style: Theme.of(context).textTheme.titleMedium)),
              Icon(Icons.chevron_right, color: AppColors.textSecondary),
            ]),
          ),
        ),
    ]);
  }
}
