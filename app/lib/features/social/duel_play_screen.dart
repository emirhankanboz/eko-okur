import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../services/repo.dart';
import '../../services/session.dart';
import '../../core/content_l10n.dart';
import '../../core/l10n.dart';

/// Düello kartındaki rakip adı. Rakip hesabını sildiyse sunucu kimlik alanlarını kaldırır ve
/// `opponentDeleted: true` yazar → seçili dilde "Silinmiş kullanıcı" / "Deleted user".
/// Firestore'dan bağımsız saf fonksiyon (widget testlerinde doğrulanır).
String duelOpponentName(Map<String, dynamic> card, AppLocalizations l10n, {String fallback = ''}) =>
    card['opponentDeleted'] == true ? l10n.deletedUserName : (card['opponentDisplayName'] as String?) ?? fallback;

/// Silinmiş rakipte avatar gösterilmez (varsayılan simge).
String? duelOpponentAvatarId(Map<String, dynamic> card) =>
    card['opponentDeleted'] == true ? null : card['opponentAvatarId'] as String?;

enum _Phase { loading, play, watching, error }

/// Düello oynama ekranı: kendi 150 saniyelik bölümünü (veya devam eden bölümünü) başlatır,
/// her cevabı tek tek `submitDuelAnswer` ile sunucuya kaydeder ve bölüm bitince rakip
/// tamamlanana kadar canlı bir "bekleniyor" görünümüne geçer.
///
/// [initialCard] verilirse (geçmiş listesinden tıklanmışsa) ekstra bir ağ çağrısı yapmadan
/// zaten çözülmüş/bitmiş düelloları doğrudan "watching" görünümünde açar.
class DuelPlayScreen extends StatefulWidget {
  final String duelId;
  final Map<String, dynamic>? initialCard;
  const DuelPlayScreen({super.key, required this.duelId, this.initialCard});
  @override
  State<DuelPlayScreen> createState() => _DuelPlayScreenState();
}

class _DuelPlayScreenState extends State<DuelPlayScreen> {
  _Phase _phase = _Phase.loading;
  // Mesajlar dil bağımsız saklanır, çizimde seçili dile çevrilir (zamanlayıcı ve ilerleme etkilenmez).
  String Function(AppLocalizations l10n)? _error;

  List<Map<String, dynamic>> _questions = [];
  int _index = 0;
  int _remainingMs = 0;
  int? _selected;
  bool _submitting = false;
  String Function(AppLocalizations l10n)? _submitError;
  bool _lateJoinWarned = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    final c = widget.initialCard;
    final alreadyResolved = c != null && (c['overallStatus'] != 'open' || c['myLegStatus'] == 'done');
    if (alreadyResolved) {
      _phase = _Phase.watching;
    } else {
      _startOrResume();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _startOrResume() async {
    setState(() => _phase = _Phase.loading);
    try {
      final r = await Api.call('startDuelLeg', {'duelId': widget.duelId});
      if (!mounted) return;
      if (r['started'] != true) {
        // not_open / already_done / expired: kesin durum artık kart akışından okunur.
        setState(() => _phase = _Phase.watching);
        return;
      }
      final questions = List<Map<String, dynamic>>.from(r['questions'] as List);
      final answeredCount = (r['answeredCount'] as num).toInt();
      if (answeredCount >= questions.length) {
        setState(() => _phase = _Phase.watching);
        return;
      }
      final remainingMs = (r['remainingMs'] as num).toInt();
      final resumed = r['resumed'] == true;
      setState(() {
        _questions = questions;
        _index = answeredCount;
        _remainingMs = remainingMs;
        _lateJoinWarned = !resumed && remainingMs < 150000;
        _phase = _Phase.play;
      });
      _startTimer();
    } catch (e) {
      if (mounted) setState(() { _phase = _Phase.error; _error = (l) => authErrorMessage(e, l); });
    }
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_remainingMs <= 1000) {
        _timer?.cancel();
        setState(() => _remainingMs = 0);
        _onTimeUp();
        return;
      }
      setState(() => _remainingMs -= 1000);
    });
  }

  Future<void> _onTimeUp() async {
    // Sunucu yetkilidir: istemci süresi dolunca yalnızca sunucunun bu durumu
    // uzlaştırmasını (reconcile) tetikler; gerçek sonuç kart akışından okunur.
    try {
      await Api.call('startDuelLeg', {'duelId': widget.duelId});
    } catch (_) {
      // Ağ hatası olsa da bekleme ekranı gösterilir; kart akışı eninde sonunda güncellenir.
    }
    if (mounted) setState(() => _phase = _Phase.watching);
  }

  Future<void> _submit(int optionIndex) async {
    setState(() { _selected = optionIndex; _submitting = true; _submitError = null; });
    try {
      final r = await Api.call('submitDuelAnswer', {
        'duelId': widget.duelId,
        'questionIndex': _index,
        'answerIndex': optionIndex,
      });
      if (!mounted) return;
      if (r['accepted'] == true) {
        if (r['finished'] == true) {
          _timer?.cancel();
          setState(() => _phase = _Phase.watching);
          return;
        }
        setState(() { _submitting = false; _selected = null; _index++; });
        return;
      }
      // accepted == false: duel_closed / leg_done / skip_rejected / duplicate_mismatch / not_started
      _timer?.cancel();
      final reason = r['reason'] as String?;
      if (reason == 'duplicate_mismatch' || reason == 'skip_rejected') {
        // Yerel ilerleme sunucudakiyle uyumsuz: sunucudaki gerçek ilerlemeyi esas alıp yeniden eşitle.
        if (mounted) showSnack(context, context.l10n.duelSyncing, error: true);
        await _startOrResume();
      } else {
        setState(() => _phase = _Phase.watching);
      }
    } catch (e) {
      if (mounted) setState(() { _submitting = false; _submitError = (l) => authErrorMessage(e, l); });
    }
  }

  @override
  Widget build(BuildContext context) {
    AppColors.watch(context); // açık/koyu değişiminde yeniden çizilir (önbellekli sayfa / const)
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.duelTitle)),
      body: SafeArea(child: _body(context)),
    );
  }

  Widget _body(BuildContext context) {
    switch (_phase) {
      case _Phase.loading:
        return const LoadingView();
      case _Phase.error:
        return EmptyState(
            icon: Icons.error_outline_rounded, title: context.l10n.duelOpenFailed, subtitle: _error?.call(context.l10n));
      case _Phase.play:
        return _playView(context);
      case _Phase.watching:
        return _WatchingView(duelId: widget.duelId, onRetryPlay: _startOrResume);
    }
  }

  Widget _playView(BuildContext context) {
    final l10n = context.l10n;
    final q = localizedQuestion(_questions[_index], l10n);
    final options = q.options;
    final seconds = (_remainingMs / 1000).ceil();
    final danger = seconds <= 20;
    return ListView(padding: const EdgeInsets.all(20), children: [
      if (_lateJoinWarned)
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: EkoCard(
            color: AppColors.warningSoft,
            borderColor: Colors.transparent,
            child: Row(children: [
              Icon(Icons.info_outline_rounded, color: AppColors.warning),
              const SizedBox(width: 10),
              Expanded(
                child: Text(l10n.duelLateJoinWarning(seconds),
                    style: TextStyle(color: AppColors.warning)),
              ),
            ]),
          ),
        ),
      Row(children: [
        Text(l10n.quizQuestionProgress(_index + 1, _questions.length), style: TextStyle(color: AppColors.textSecondary)),
        const Spacer(),
        Icon(Icons.timer_outlined, size: 18, color: danger ? AppColors.danger : AppColors.accent),
        const SizedBox(width: 4),
        Text(l10n.unitSeconds('$seconds'),
            style: TextStyle(color: danger ? AppColors.danger : AppColors.accent, fontWeight: FontWeight.w800)),
      ]),
      const SizedBox(height: 8),
      ProgressBar(value: (_index) / _questions.length, height: 6),
      const SizedBox(height: 20),
      Text(q.text, style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 20),
      for (var i = 0; i < options.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: EkoCard(
            borderColor: _selected == i ? AppColors.primary : null,
            color: _selected == i ? AppColors.primary.withValues(alpha: 0.18) : null,
            onTap: _submitting ? null : () => _submit(i),
            child: Row(children: [
              CircleAvatar(
                radius: 14,
                backgroundColor: _selected == i ? AppColors.primary : AppColors.surfaceAlt,
                child: _submitting && _selected == i
                    ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(String.fromCharCode(65 + i),
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _selected == i ? AppColors.onPrimary : AppColors.textSecondary)),
              ),
              const SizedBox(width: 12),
              Expanded(child: Text(options[i])),
            ]),
          ),
        ),
      if (_submitError != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: EkoCard(
            color: AppColors.dangerSoft,
            borderColor: Colors.transparent,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_submitError!(l10n), style: TextStyle(color: AppColors.danger)),
              const SizedBox(height: 8),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
                onPressed: () => _submit(_selected!),
                child: Text(l10n.duelRetry),
              ),
            ]),
          ),
        ),
    ]);
  }
}

/// Rakip henüz bitirmediyse canlı bekleme görünümü, bitince sonuç; iptal/süresi dolma
/// durumlarında da bilgilendirme. Her şey users/{uid}/duels/{id} kartından okunur.
class _WatchingView extends StatelessWidget {
  final String duelId;
  final Future<void> Function() onRetryPlay;
  const _WatchingView({required this.duelId, required this.onRetryPlay});

  @override
  Widget build(BuildContext context) {
    final uid = context.watch<AppSession>().uid!;
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: Repo.duelCard(uid, duelId),
      builder: (context, snap) {
        if (snap.hasError) return ErrorText(snap.error!);
        if (!snap.hasData || !snap.data!.exists) return const LoadingView();
        final d = snap.data!.data()!;
        final l10n = context.l10n;
        final overall = d['overallStatus'] as String? ?? 'open';
        final opponentName = duelOpponentName(d, l10n, fallback: l10n.duelOpponentFallback);

        if (overall == 'cancelled') {
          return EmptyState(icon: Icons.block_outlined, title: l10n.duelCancelled);
        }
        if (overall == 'voided') {
          return EmptyState(
            icon: Icons.hourglass_disabled_outlined,
            title: l10n.duelExpiredTitle,
            subtitle: l10n.duelExpiredSubtitle,
          );
        }
        if (overall == 'completed') {
          return _resultView(context, d, opponentName);
        }
        // overall == 'open'
        final myLeg = d['myLegStatus'] as String? ?? 'not_started';
        if (myLeg == 'done') {
          final myScore = (d['myScore'] as num?)?.toInt();
          return ListView(padding: const EdgeInsets.all(20), children: [
            EkoCard(
              color: AppColors.infoSoft,
              borderColor: Colors.transparent,
              child: Column(children: [
                const SizedBox(height: 4),
                Icon(Icons.hourglass_top_rounded, color: AppColors.info, size: 32),
                const SizedBox(height: 12),
                if (myScore != null) Text(l10n.duelMyScoreCorrect(myScore), style: Theme.of(context).textTheme.headlineMedium),
                const SizedBox(height: 6),
                Text(l10n.duelWaitingResult(opponentName),
                    textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
              ]),
            ),
          ]);
        }
        // Beklenmeyen ara durum (ör. geri tuşuyla oyun ekranından çıkılmış): devam etmeyi öner.
        return EmptyState(
          icon: Icons.play_circle_outline_rounded,
          title: myLeg == 'in_progress' ? l10n.duelContinueTitle : l10n.duelStartTitle,
          action: FilledButton(onPressed: onRetryPlay, child: Text(l10n.duelContinueButton)),
        );
      },
    );
  }

  Widget _resultView(BuildContext context, Map<String, dynamic> d, String opponentName) {
    final myScore = (d['myScore'] as num?)?.toInt() ?? 0;
    final oppScore = (d['oppScore'] as num?)?.toInt() ?? 0;
    final myTimeMs = (d['myTimeMs'] as num?)?.toDouble() ?? 0;
    final oppTimeMs = (d['oppTimeMs'] as num?)?.toDouble() ?? 0;
    final outcome = d['outcome'] as String?;
    final l10n = context.l10n;
    final (title, color) = switch (outcome) {
      'win' => (l10n.duelResultWin, AppColors.gold),
      'loss' => (l10n.duelYouLost, AppColors.danger),
      _ => (l10n.duelDraw, AppColors.info),
    };
    return ListView(padding: const EdgeInsets.all(20), children: [
      EkoCard(
        color: color.withValues(alpha: AppColors.palette.isDark ? 0.16 : 0.12),
        borderColor: Colors.transparent,
        child: Column(children: [
          Text(title, style: Theme.of(context).textTheme.headlineMedium?.copyWith(color: color)),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(child: _scoreColumn(context, l10n.duelYouLabel, myScore, myTimeMs)),
            Icon(Icons.compare_arrows_rounded, color: AppColors.textMuted),
            Expanded(child: _scoreColumn(context, opponentName, oppScore, oppTimeMs)),
          ]),
        ]),
      ),
      const SizedBox(height: 16),
      OutlinedButton(onPressed: () => Navigator.pop(context), child: Text(l10n.commonClose)),
    ]);
  }

  Widget _scoreColumn(BuildContext context, String label, int score, double timeMs) => Column(children: [
        Text(label, style: TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        Text('$score/10', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 2),
        Text(context.l10n.unitSeconds((timeMs / 1000).toStringAsFixed(1)),
            style: TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
      ]);
}
