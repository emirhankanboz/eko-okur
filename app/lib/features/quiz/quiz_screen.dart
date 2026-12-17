import 'package:flutter/material.dart';

import '../../core/api.dart';
import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../core/content_l10n.dart';
import '../../core/l10n.dart';
import '../../core/l10n_labels.dart';

/// Bilgi yarışması: 10 soru, 4 seçenek. Doğru cevaplar yalnızca gönderimden sonra sunucudan gelir.
class QuizScreen extends StatefulWidget {
  final String category;
  const QuizScreen({super.key, required this.category});
  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen> {
  bool _loading = true;
  bool _submitting = false;
  // Mesaj dil bağımsız saklanır ve çizimde seçili dile çevrilir.
  String Function(AppLocalizations l10n)? _error;
  String? _sessionId;
  List<Map<String, dynamic>> _questions = [];
  List<int?> _answers = [];
  int _index = 0;
  Map<String, dynamic>? _result;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    try {
      final r = await Api.call('startQuiz', {'category': widget.category});
      setState(() {
        _sessionId = r['sessionId'] as String;
        _questions = List<Map<String, dynamic>>.from(r['questions'] as List);
        _answers = List<int?>.filled(_questions.length, null);
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = (l) => authErrorMessage(e, l);
        _loading = false;
      });
    }
  }

  Future<void> _submit() async {
    setState(() => _submitting = true);
    try {
      final r = await Api.call('submitQuiz', {'sessionId': _sessionId, 'answers': _answers});
      if (!mounted) return;
      if (r['expired'] == true) {
        setState(() => _error = (l) => l.quizExpired);
        return;
      }
      setState(() => _result = r);
      showRewardResult(context, r);
    } catch (e) {
      if (mounted) showSnack(context, authErrorMessage(e, context.l10n), error: true);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    AppColors.watch(context); // açık/koyu değişiminde yeniden çizilir (önbellekli sayfa / const)
    final l10n = context.l10n;
    final title = quizCategories.containsKey(widget.category) ? l10n.quizCategoryLabel(widget.category) : l10n.quizTitle;
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(child: _body()),
    );
  }

  Widget _body() {
    final l10n = context.l10n;
    if (_loading) return const LoadingView();
    if (_error != null) {
      return EmptyState(icon: Icons.quiz_outlined, title: l10n.quizStartFailed, subtitle: _error!(l10n));
    }
    if (_result != null) return _resultView();
    final q = localizedQuestion(_questions[_index], l10n);
    final options = q.options;
    final last = _index == _questions.length - 1;
    return ListView(padding: const EdgeInsets.all(20), children: [
      Row(children: [
        Text(l10n.quizQuestionProgress(_index + 1, _questions.length), style: TextStyle(color: AppColors.textSecondary)),
        const Spacer(),
        Text(l10n.quizXpPerCorrect, style: TextStyle(color: AppColors.accent, fontWeight: FontWeight.w700)),
      ]),
      const SizedBox(height: 8),
      ProgressBar(value: (_index + 1) / _questions.length, height: 6),
      const SizedBox(height: 20),
      AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        child: Text(q.text, key: ValueKey(_index), style: Theme.of(context).textTheme.titleLarge),
      ),
      const SizedBox(height: 20),
      for (var i = 0; i < options.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: EkoCard(
            borderColor: _answers[_index] == i ? AppColors.primary : null,
            color: _answers[_index] == i ? AppColors.primary.withValues(alpha: 0.18) : null,
            onTap: () => setState(() => _answers[_index] = i),
            child: Row(children: [
              CircleAvatar(
                radius: 14,
                backgroundColor: _answers[_index] == i ? AppColors.primary : AppColors.surfaceAlt,
                child: Text(String.fromCharCode(65 + i),
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _answers[_index] == i ? AppColors.onPrimary : AppColors.textSecondary)),
              ),
              const SizedBox(width: 12),
              Expanded(child: Text(options[i])),
            ]),
          ),
        ),
      const SizedBox(height: 12),
      Row(children: [
        if (_index > 0)
          Expanded(
            child: OutlinedButton(onPressed: () => setState(() => _index--), child: Text(l10n.commonBack)),
          ),
        if (_index > 0) const SizedBox(width: 12),
        Expanded(
          child: FilledButton(
            onPressed: _answers[_index] == null || _submitting
                ? null
                : () => last ? _submit() : setState(() => _index++),
            child: Text(last ? (_submitting ? l10n.quizSubmitting : l10n.quizFinish) : l10n.quizNext),
          ),
        ),
      ]),
    ]);
  }

  Widget _resultView() {
    final r = _result!;
    final results = List<bool>.from(r['results'] as List);
    final correctIdx = List<int>.from((r['correctIndexes'] as List).map((e) => (e as num).toInt()));
    final xp = (r['xpAwarded'] as num?)?.toInt() ?? 0;
    final l10n = context.l10n;
    return ListView(padding: const EdgeInsets.all(20), children: [
      EkoCard(
        color: AppColors.primarySoft,
        borderColor: Colors.transparent,
        child: Column(children: [
          Text(l10n.quizCorrectCount('${r['correctCount']}', '${r['total']}'), style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 4),
          Text('+$xp XP', style: Theme.of(context).textTheme.titleLarge?.copyWith(color: AppColors.gold)),
          if (r['capReached'] == true)
            Text(l10n.quizCapReached, style: TextStyle(color: AppColors.textSecondary)),
        ]),
      ),
      SectionTitle(l10n.quizAnswerKey),
      for (var i = 0; i < _questions.length; i++)
        if (localizedQuestion(_questions[i], l10n) case final q)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: EkoCard(
            borderColor: results[i] ? AppColors.primary : AppColors.danger,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(results[i] ? Icons.check_circle : Icons.cancel, color: results[i] ? AppColors.primary : AppColors.danger),
                const SizedBox(width: 8),
                Expanded(child: Text(q.text, style: const TextStyle(fontWeight: FontWeight.w700))),
              ]),
              const SizedBox(height: 6),
              Text(l10n.quizCorrectAnswer(q.options[correctIdx[i]]),
                  style: TextStyle(color: AppColors.accent)),
              if (!results[i] && _answers[i] != null)
                Text(l10n.quizYourAnswer(q.options[_answers[i]!]),
                    style: TextStyle(color: AppColors.textSecondary)),
            ]),
          ),
        ),
      const SizedBox(height: 12),
      FilledButton(
        onPressed: () => Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => QuizScreen(category: widget.category)),
        ),
        child: Text(l10n.quizNew),
      ),
    ]);
  }
}
