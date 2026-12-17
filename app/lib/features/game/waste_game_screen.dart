import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../core/api.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'waste_items.dart';
import '../../core/l10n.dart';
import '../../core/l10n_labels.dart';

enum _Phase { loading, countdown, playing, submitting, done, error }

/// Atık Avcısı: 60 saniyelik sürükle-bırak geri dönüşüm oyunu.
/// Atık dizisi sunucudan gelir; puan sunucuda bırakma olaylarından yeniden hesaplanır.
class WasteGameScreen extends StatefulWidget {
  const WasteGameScreen({super.key});
  @override
  State<WasteGameScreen> createState() => _WasteGameScreenState();
}

class _WasteGameScreenState extends State<WasteGameScreen> with SingleTickerProviderStateMixin {
  static const _fallMs = 6000;
  static const _minGapMs = 260;
  static const _itemSize = 64.0;

  late final Ticker _ticker = createTicker((_) => _tick());
  final Stopwatch _sw = Stopwatch();

  _Phase _phase = _Phase.loading;
  // Mesajlar dil bağımsız saklanır ve çizimde seçili dile çevrilir (oyun sırasında dil değişirse güncel kalır).
  String Function(AppLocalizations l10n)? _error;
  String? _sessionId;
  List<int> _sequence = const [];
  int _spawnMs = 900;
  int _durationMs = 60000;
  int _pointsPerCorrect = 5;
  int _countdown = 3;

  final Set<int> _dropped = {};
  final Set<int> _dragging = {};
  final List<Map<String, dynamic>> _drops = [];
  int _lastDropT = -100000;
  int _correct = 0;
  int _wrong = 0;
  String Function(AppLocalizations l10n)? _flash; // son bırakmanın geri bildirimi
  Map<String, dynamic>? _result;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _ticker.stop();
    _ticker.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    try {
      final r = await Api.call('startGame');
      _sessionId = r['sessionId'] as String;
      _sequence = List<int>.from((r['sequence'] as List).map((e) => (e as num).toInt()));
      _spawnMs = (r['spawnIntervalMs'] as num).toInt();
      _durationMs = (r['durationMs'] as num).toInt();
      _pointsPerCorrect = (r['pointsPerCorrect'] as num).toInt();
      if (!mounted) return;
      setState(() => _phase = _Phase.countdown);
      for (var i = 3; i > 0; i--) {
        if (!mounted) return;
        setState(() => _countdown = i);
        await Future<void>.delayed(const Duration(seconds: 1));
      }
      if (!mounted) return;
      setState(() => _phase = _Phase.playing);
      _sw.start();
      _ticker.start();
    } catch (e) {
      if (mounted) {
        setState(() {
          _phase = _Phase.error;
          _error = (l) => authErrorMessage(e, l);
        });
      }
    }
  }

  int get _elapsed => _sw.elapsedMilliseconds;

  void _tick() {
    if (_phase != _Phase.playing) return;
    if (_elapsed >= _durationMs) {
      _finish();
      return;
    }
    setState(() {});
  }

  Future<void> _finish() async {
    _ticker.stop();
    _sw.stop();
    setState(() => _phase = _Phase.submitting);
    try {
      final r = await Api.call('submitGame', {'sessionId': _sessionId, 'drops': _drops});
      if (!mounted) return;
      setState(() {
        _result = r;
        _phase = _Phase.done;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _phase = _Phase.error;
          _error = (l) => authErrorMessage(e, l);
        });
      }
    }
  }

  void _onDrop(int i, String bin) {
    final t = _elapsed;
    if (_dropped.contains(i) || t > _durationMs) return;
    if (t - _lastDropT < _minGapMs) {
      setState(() => _flash = (l) => l.gameTooFast);
      return;
    }
    final item = wasteItems[_sequence[i]];
    final ok = item.bin == bin;
    setState(() {
      _dropped.add(i);
      _drops.add({'i': i, 'bin': bin, 't': t});
      _lastDropT = t;
      if (ok) {
        _correct++;
        final pts = _pointsPerCorrect;
        _flash = (_) => '+$pts ✅';
      } else {
        _wrong++;
        _flash = (l) => l.gameWrongBin(l.wasteItemName(item.id));
      }
    });
  }

  double _xFor(int i) {
    // Atıkların yatay konumu: tekrarlamayan, dengeli dağılım.
    final r = math.Random(i * 7919 + 17);
    return 0.04 + r.nextDouble() * 0.78;
  }

  @override
  Widget build(BuildContext context) {
    AppColors.watch(context); // açık/koyu değişiminde yeniden çizilir (önbellekli sayfa / const)
    return PopScope(
      canPop: _phase != _Phase.playing && _phase != _Phase.countdown,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final l10n = context.l10n;
        final leave = await confirmDialog(context, l10n.gameLeaveTitle, l10n.gameLeaveBody, confirm: l10n.gameLeaveConfirm, danger: true);
        if (leave && context.mounted) {
          _ticker.stop();
          setState(() => _phase = _Phase.error);
          Navigator.pop(context);
        }
      },
      child: Scaffold(
        appBar: AppBar(title: Text(context.l10n.gameWasteHunterName)),
        body: SafeArea(child: _body()),
      ),
    );
  }

  Widget _body() {
    final l10n = context.l10n;
    switch (_phase) {
      case _Phase.loading:
      case _Phase.submitting:
        return Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text(l10n.commonPleaseWait),
          ]),
        );
      case _Phase.countdown:
        return Center(
          child: Text('$_countdown', style: Theme.of(context).textTheme.displayLarge?.copyWith(color: AppColors.accent)),
        );
      case _Phase.error:
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.error_outline, size: 48, color: AppColors.danger),
              const SizedBox(height: 12),
              Text(_error?.call(l10n) ?? l10n.gameEnded, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton(onPressed: () => Navigator.pop(context), child: Text(l10n.commonGoBack)),
            ]),
          ),
        );
      case _Phase.done:
        return _resultView();
      case _Phase.playing:
        return _playView();
    }
  }

  Widget _playView() {
    final left = ((_durationMs - _elapsed) / 1000).ceil().clamp(0, 999);
    final l10n = context.l10n;
    return Column(children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        child: Row(children: [
          Icon(Icons.timer_outlined, color: AppColors.accent),
          const SizedBox(width: 6),
          Text(l10n.unitSeconds('$left'), style: Theme.of(context).textTheme.titleLarge),
          const Spacer(),
          Text(l10n.gameScore(_correct * _pointsPerCorrect), style: Theme.of(context).textTheme.titleLarge),
        ]),
      ),
      ProgressBar(value: _elapsed / _durationMs, height: 6),
      SizedBox(
        height: 28,
        child: Center(child: Text(_flash?.call(l10n) ?? l10n.gameDragHint, style: TextStyle(color: AppColors.textSecondary))),
      ),
      Expanded(
        child: LayoutBuilder(builder: (context, c) {
          final h = c.maxHeight;
          final w = c.maxWidth;
          final children = <Widget>[];
          final maxIndex = math.min(_sequence.length - 1, _elapsed ~/ _spawnMs);
          for (var i = 0; i <= maxIndex; i++) {
            if (_dropped.contains(i)) continue;
            final age = _elapsed - i * _spawnMs;
            var y = age / _fallMs * (h - _itemSize);
            if (y > h - _itemSize) {
              if (!_dragging.contains(i)) continue; // kaçırılan atık
              y = h - _itemSize;
            }
            final item = wasteItems[_sequence[i]];
            children.add(Positioned(
              key: ValueKey('w$i'),
              left: _xFor(i) * (w - _itemSize),
              top: y,
              child: Draggable<int>(
                data: i,
                onDragStarted: () => _dragging.add(i),
                onDragEnd: (_) => _dragging.remove(i),
                onDraggableCanceled: (_, __) => _dragging.remove(i),
                feedback: Material(color: Colors.transparent, child: _ItemBubble(item: item, size: _itemSize * 1.2)),
                childWhenDragging: const SizedBox(width: _itemSize, height: _itemSize),
                child: _ItemBubble(item: item, size: _itemSize),
              ),
            ));
          }
          return Stack(clipBehavior: Clip.none, children: children);
        }),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 12),
        child: Row(children: [
          for (final b in bins)
            Expanded(
              child: DragTarget<int>(
                onWillAcceptWithDetails: (_) => true,
                onAcceptWithDetails: (d) => _onDrop(d.data, b.id),
                builder: (context, candidate, _) => AnimatedContainer(
                  duration: const Duration(milliseconds: 120),
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  height: 96,
                  decoration: BoxDecoration(
                    color: b.color.withValues(alpha: candidate.isNotEmpty ? 0.9 : 0.55),
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(10), bottom: Radius.circular(18)),
                    border: Border.all(color: candidate.isNotEmpty ? Colors.white : b.color, width: 2),
                  ),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(b.icon, color: Colors.white),
                    const SizedBox(height: 4),
                    Text(l10n.binLabel(b.id),
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: Colors.white)),
                  ]),
                ),
              ),
            ),
        ]),
      ),
    ]);
  }

  Widget _resultView() {
    final r = _result ?? const {};
    final rejected = r['rejected'] == true;
    final xp = (r['xpAwarded'] as num?)?.toInt() ?? 0;
    final l10n = context.l10n;
    return ListView(padding: const EdgeInsets.all(24), children: [
      Text(rejected ? '⚠️' : '🏆', textAlign: TextAlign.center, style: const TextStyle(fontSize: 80)),
      Text(rejected ? l10n.gameNotVerifiedTitle : l10n.gameOverTitle,
          textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineMedium),
      const SizedBox(height: 16),
      if (rejected)
        Text(l10n.gameRejectedBody, textAlign: TextAlign.center)
      else
        EkoCard(
          child: Column(children: [
            _row(l10n.gameCorrectWaste, '${r['correct']}'),
            _row(l10n.gameWrongWaste, '${r['wrong']}'),
            _row(l10n.gameScoreLabel, '${r['points']}'),
            const Divider(),
            _row(l10n.gameXpEarned, '+$xp XP', highlight: true),
            if (r['capReached'] == true)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(l10n.gameCapReached, style: TextStyle(color: AppColors.warning)),
              ),
          ]),
        ),
      const SizedBox(height: 24),
      FilledButton(
        onPressed: () => Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const WasteGameScreen())),
        child: Text(l10n.gamePlayAgain),
      ),
      const SizedBox(height: 12),
      OutlinedButton(onPressed: () => Navigator.pop(context), child: Text(l10n.gameBackToArena)),
    ]);
  }

  Widget _row(String a, String b, {bool highlight = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          Text(a),
          const Spacer(),
          Text(b, style: TextStyle(fontWeight: FontWeight.w800, color: highlight ? AppColors.accent : AppColors.text)),
        ]),
      );
}

class _ItemBubble extends StatelessWidget {
  final WasteItem item;
  final double size;
  const _ItemBubble({required this.item, required this.size});
  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.card,
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.cardBorder, width: 2),
        boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 6, offset: Offset(0, 3))],
      ),
      alignment: Alignment.center,
      child: Text(item.emoji, style: TextStyle(fontSize: size * 0.5)),
    );
  }
}
