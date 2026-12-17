import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api.dart';
import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../services/repo.dart';
import '../../services/session.dart';
import '../../core/l10n.dart';
import '../../core/l10n_labels.dart';

/// "Çevre Etkim": çevre faaliyeti kaydı, karbon tasarrufu ve geçmiş tek ekranda.
/// (Eski "Çevre Faaliyetlerim" ve "Karbon Tasarrufum" girişlerinin yerini alır.)
class EcoScreen extends StatelessWidget {
  const EcoScreen({super.key});

  @override
  Widget build(BuildContext context) {
    AppColors.watch(context); // açık/koyu değişiminde yeniden çizilir (önbellekli sayfa / const)
    final s = context.watch<AppSession>();
    final l10n = context.l10n;
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.ecoScreenTitle),
          bottom: TabBar(tabs: [Tab(text: l10n.ecoTabToday), Tab(text: l10n.ecoTabHistory)]),
        ),
        body: TabBarView(children: [
          StreamBuilder<Map<String, dynamic>?>(
            stream: Repo.period(s.uid!, 'd_${s.dayKey}'),
            builder: (context, snap) {
              final done = List<String>.from((snap.data ?? const {})['ecoTypes'] as List? ?? const []);
              return ListView(padding: const EdgeInsets.fromLTRB(20, 16, 20, 32), children: [
                EcoImpactCard(
                  co2Kg: s.co2eKgTotal,
                  activities: (s.counters['ecoActivities'] as num?)?.toInt() ?? 0,
                ),
                SectionTitle(l10n.ecoLogSection, subtitle: l10n.ecoLogSubtitle(done.length, ecoActivities.length)),
                for (final a in ecoActivities)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _ActivityTile(def: a, done: done.contains(a.id)),
                  ),
                const SizedBox(height: 4),
                Text(
                  l10n.ecoDailyCapNote,
                  style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                ),
              ]);
            },
          ),
          _History(uid: s.uid!),
        ]),
      ),
    );
  }
}

/// Toplam çevresel etki özeti (Çevre Etkim ekranı ve ana sayfa özeti tarafından kullanılır).
class EcoImpactCard extends StatelessWidget {
  final double co2Kg;
  final int activities;
  final VoidCallback? onTap;
  final bool compact;
  const EcoImpactCard({super.key, required this.co2Kg, required this.activities, this.onTap, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final l10n = context.l10n;
    return EkoCard(
      onTap: onTap,
      elevated: true,
      padding: const EdgeInsets.all(18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          IconBadge(icon: Icons.public_rounded, color: AppColors.info, size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(l10n.ecoScreenTitle, style: t.titleMedium),
              Text(l10n.ecoEstimatedContribution, style: TextStyle(color: AppColors.textSecondary, fontSize: 12.5)),
            ]),
          ),
          if (onTap != null) Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
        ]),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(
            child: _Metric(
              value: '≈ ${co2Kg.toStringAsFixed(co2Kg >= 100 ? 0 : 1)} kg',
              label: l10n.ecoCo2Saved,
              color: AppColors.info,
            ),
          ),
          Container(width: 1, height: 36, color: AppColors.cardBorder),
          const SizedBox(width: 16),
          Expanded(child: _Metric(value: '$activities', label: l10n.ecoActivitiesMetric, color: AppColors.accent)),
        ]),
        if (!compact) ...[
          const SizedBox(height: 12),
          InkWell(
            onTap: () => _showMethod(context),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [
                Icon(Icons.help_outline_rounded, size: 16, color: AppColors.textSecondary),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(l10n.ecoHowCalculated,
                      style: TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w600, fontSize: 13)),
                ),
              ]),
            ),
          ),
        ],
      ]),
    );
  }

  Future<void> _showMethod(BuildContext context) async {
    final f = await Repo.emissionFactors();
    if (!context.mounted) return;
    final l10n = context.l10n;
    showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l10n.ecoMethodTitle),
        content: SingleChildScrollView(
          child: Text(
            l10n.ecoMethodBody(
              '${f?['carKgPerKm'] ?? 0.166}',
              '${f?['busKgPerKm'] ?? 0.102}',
              '${f?['metroKgPerKm'] ?? 0.028}',
              '${f?['tramKgPerKm'] ?? 0.029}',
              '${f?['source'] ?? 'UK DESNZ GHG Conversion Factors 2024'}',
            ),
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(c), child: Text(l10n.commonOk))],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  final String value;
  final String label;
  final Color color;
  const _Metric({required this.value, required this.label, required this.color});
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(value, style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: color)),
        ),
        Text(label, style: TextStyle(color: AppColors.textSecondary, fontSize: 12.5)),
      ]);
}

class _ActivityTile extends StatelessWidget {
  final EcoDef def;
  final bool done;
  const _ActivityTile({required this.def, required this.done});
  @override
  Widget build(BuildContext context) {
    return EkoCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      onTap: done ? null : () => _openLog(context, def),
      child: Row(children: [
        IconBadge(icon: def.icon, color: done ? AppColors.textMuted : AppColors.accent, size: 42),
        const SizedBox(width: 12),
        Expanded(
          child: Text(context.l10n.ecoActivityTitle(def.id),
              style: TextStyle(fontWeight: FontWeight.w700, color: done ? AppColors.textSecondary : AppColors.text)),
        ),
        done
            ? StatusPill(label: context.l10n.ecoDoneToday, color: AppColors.accent, icon: Icons.check_rounded)
            : Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(color: AppColors.goldSoft, borderRadius: BorderRadius.circular(20)),
                child: Text('+${def.xp} XP',
                    style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.gold, fontSize: 12.5)),
              ),
      ]),
    );
  }

  void _openLog(BuildContext context, EcoDef a) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: _LogSheet(def: a),
      ),
    );
  }
}

class _LogSheet extends StatefulWidget {
  final EcoDef def;
  const _LogSheet({required this.def});
  @override
  State<_LogSheet> createState() => _LogSheetState();
}

class _LogSheetState extends State<_LogSheet> {
  double _km = 3;
  String _mode = 'bus';
  bool _busy = false;
  final String _requestId = Api.newRequestId();

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      final r = await Api.call('logEcoActivity', {
        'requestId': _requestId,
        'type': widget.def.id,
        if (widget.def.transport) 'distanceKm': _km.roundToDouble(),
        if (widget.def.id == 'transit') 'transitMode': _mode,
      });
      if (!mounted) return;
      final xp = (r['xpAwarded'] as num?)?.toInt() ?? 0;
      final co2 = (r['co2eKgEstimate'] as num?)?.toDouble();
      showRewardResult(context, r,
          base: co2 != null ? context.l10n.ecoLogResultWithCo2(xp, co2.toStringAsFixed(2)) : '+$xp XP');
      Navigator.pop(context);
    } catch (e) {
      if (mounted) showSnack(context, authErrorMessage(e, context.l10n), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.def;
    final l10n = context.l10n;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            IconBadge(icon: d.icon, color: AppColors.accent, size: 44),
            const SizedBox(width: 12),
            Expanded(child: Text(l10n.ecoActivityTitle(d.id), style: Theme.of(context).textTheme.titleLarge)),
          ]),
          const SizedBox(height: 20),
          if (d.transport) ...[
            Row(children: [
              Text(l10n.ecoDistance, style: const TextStyle(fontWeight: FontWeight.w600)),
              const Spacer(),
              Text('${_km.round()} km', style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.accent)),
            ]),
            Slider(
              value: _km,
              min: 1,
              max: 30,
              divisions: 29,
              label: '${_km.round()} km',
              onChanged: (v) => setState(() => _km = v),
            ),
          ],
          if (d.id == 'transit') ...[
            Text(l10n.ecoTransitType, style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, children: [
              for (final e in transitModes.entries)
                ChoiceChip(
                  label: Text(l10n.transitModeLabel(e.key)),
                  selected: _mode == e.key,
                  onSelected: (_) => setState(() => _mode = e.key),
                ),
            ]),
          ],
          if (!d.transport)
            Text(l10n.ecoConfirmQuestion, style: TextStyle(color: AppColors.textSecondary)),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _busy ? null : _save,
            child: _busy
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : Text(l10n.ecoSaveWithXp(d.xp)),
          ),
        ]),
      ),
    );
  }
}

class _History extends StatelessWidget {
  final String uid;
  const _History({required this.uid});
  @override
  Widget build(BuildContext context) {
    return StreamBuilder(
      stream: Repo.activities(uid),
      builder: (context, snap) {
        if (snap.hasError) return ErrorText(snap.error!);
        if (!snap.hasData) return const LoadingView();
        final docs = snap.data!.docs;
        if (docs.isEmpty) {
          return EmptyState(
            icon: Icons.eco_outlined,
            title: context.l10n.ecoHistoryEmptyTitle,
            subtitle: context.l10n.ecoHistoryEmptySubtitle,
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: docs.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (_, i) {
            final a = docs[i].data();
            final def = ecoById(a['type'] as String? ?? '');
            final date = tsToDate(a['createdAt']);
            final co2 = (a['co2eKgEstimate'] as num?)?.toDouble();
            final l10n = context.l10n;
            final type = a['type'] as String? ?? '';
            final rawMode = a['transitMode'];
            final mode = rawMode is String && transitModes.containsKey(rawMode) ? l10n.transitModeLabel(rawMode) : null;
            return EkoCard(
              padding: const EdgeInsets.all(14),
              child: Row(children: [
                IconBadge(icon: def?.icon ?? Icons.eco, color: AppColors.accent, size: 40),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(def != null ? l10n.ecoActivityTitle(def.id) : type, style: const TextStyle(fontWeight: FontWeight.w700)),
                    if (a['distanceKm'] != null)
                      Text('${a['distanceKm']} km${mode != null ? ' · $mode' : ''}${co2 != null ? ' · ≈${co2.toStringAsFixed(2)} kg CO₂e' : ''}',
                          style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
                    if (date != null) Text(fmtDate(context, date), style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
                  ]),
                ),
                Text('+${a['xpAwarded'] ?? 0} XP', style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.gold)),
              ]),
            );
          },
        );
      },
    );
  }
}
