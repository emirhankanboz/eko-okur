import 'package:flutter/material.dart';

import '../core.dart';
import '../moderation_rules.dart';
import '../responsive.dart';
import 'user_details.dart';

/// Şikâyetler (2026-11-28): kullanıcı şikâyetlerini listeler (`adminListReports`, en yeni 100), inceleme için ilgili
/// kullanıcının ayrıntısını açar ve şikâyeti sonuçlandırır (`adminResolveReport`). Şikâyet eden kişi yalnızca
/// yöneticiye görünür; şikâyet edilen kullanıcıya hiçbir yerde gösterilmez.
typedef ReportListFn = Future<List<Map<String, dynamic>>> Function(String status);

Future<List<Map<String, dynamic>>> _defaultReports(String status) async {
  final r = await AdminApi.call('adminListReports', {'status': status});
  return List<Map<String, dynamic>>.from((r['reports'] as List).map((e) => Map<String, dynamic>.from(e as Map)));
}

class ReportsPage extends StatefulWidget {
  /// Liste çağrısı (testte sahte veri verilebilir); varsayılan sunucu çağrısı değişmedi.
  final ReportListFn list;
  const ReportsPage({super.key, this.list = _defaultReports});
  @override
  State<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends State<ReportsPage> {
  String _status = 'open';
  late Future<List<Map<String, dynamic>>> _future = _load();

  Future<List<Map<String, dynamic>>> _load() => widget.list(_status);

  void _reload() => setState(() {
        _future = _load();
      });

  Future<void> _resolve(Map<String, dynamic> r, String resolution) async {
    final note = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(reportResolutionLabel(resolution)),
        content: TextField(
          controller: note,
          maxLength: 300,
          decoration: const InputDecoration(
            labelText: 'Not (isteğe bağlı)',
            helperText: 'Kişisel veya hassas bilgi yazmayın; yalnızca yapılan işlemi kısaca belirtin.',
            helperMaxLines: 2,
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Sonuçlandır')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await AdminApi.call('adminResolveReport', {
        'reportId': r['id'],
        'resolution': resolution,
        if (note.text.trim().isNotEmpty) 'note': note.text.trim(),
      });
      if (mounted) snack(context, 'Şikâyet sonuçlandırıldı');
      _reload();
    } catch (e) {
      if (mounted) snack(context, '$e', error: true);
    }
  }

  String _date(dynamic ms) => ms is num ? fmtTs(ms.toInt()) : '—';

  @override
  Widget build(BuildContext context) {
    return AdminPage(
      title: 'Şikâyetler',
      actions: [IconButton(tooltip: 'Yenile', onPressed: _reload, icon: const Icon(Icons.refresh))],
      body: ListView(padding: EdgeInsets.all(pagePadding(context)), children: [
        Wrap(spacing: 8, runSpacing: 4, children: [
          for (final (v, l) in const [('open', 'Açık'), ('resolved', 'Sonuçlanan'), ('all', 'Tümü')])
            ChoiceChip(
              key: Key('report-filter-$v'),
              label: Text(l),
              selected: _status == v,
              onSelected: (_) {
                _status = v;
                _reload();
              },
            ),
        ]),
        const SizedBox(height: 12),
        FutureBuilder<List<Map<String, dynamic>>>(
          future: _future,
          builder: (context, snap) {
            if (snap.hasError) return Text('${snap.error}', style: const TextStyle(color: C.danger));
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            final list = snap.data!;
            if (list.isEmpty) return const Padding(padding: EdgeInsets.all(24), child: Text('Şikâyet yok.'));
            return Column(children: [
              for (final r in list)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Expanded(
                          child: Text(reportReasonLabel(r['reason'] as String?),
                              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                        ),
                        const SizedBox(width: 8),
                        Text(_date(r['createdAtMs']), style: const TextStyle(color: C.text2, fontSize: 12)),
                      ]),
                      const SizedBox(height: 6),
                      Text('Şikâyet edilen: ${r['targetDisplayName'] ?? ''} (@${r['targetUsername'] ?? ''})'
                          '${r['targetExists'] == true && (r['targetCurrentUsername'] != r['targetUsername'] || r['targetCurrentDisplayName'] != r['targetDisplayName']) ? ' → şimdi: ${r['targetCurrentDisplayName']} (@${r['targetCurrentUsername']})' : ''}'
                          '${r['targetExists'] == true ? '' : ' · hesap artık yok'}'),
                      Text('Şikâyet eden: ${r['reporterUsername'] != null ? '@${r['reporterUsername']}' : 'silinmiş kullanıcı'}',
                          style: const TextStyle(color: C.text2, fontSize: 13)),
                      if (r['note'] != null) ...[
                        const SizedBox(height: 6),
                        Text('Açıklama: ${r['note']}'),
                      ],
                      if (r['status'] == 'resolved') ...[
                        const SizedBox(height: 6),
                        Text('Sonuç: ${reportResolutionLabel(r['resolution'] as String?)} · ${_date(r['resolvedAtMs'])}'
                            '${r['resolutionNote'] != null ? ' · ${r['resolutionNote']}' : ''}',
                            style: const TextStyle(color: C.accent, fontWeight: FontWeight.w600)),
                      ],
                      const SizedBox(height: 8),
                      ActionGroup(children: [
                        if (r['targetExists'] == true && r['targetUid'] != null)
                          OutlinedButton.icon(
                            onPressed: () => showUserDetails(context, r['targetUid'] as String),
                            icon: const Icon(Icons.person_search_outlined),
                            label: const Text('Kullanıcıyı incele'),
                          ),
                        if (r['status'] == 'open') ...[
                          OutlinedButton(onPressed: () => _resolve(r, 'dismissed'), child: const Text('Reddet')),
                          FilledButton(onPressed: () => _resolve(r, 'actionTaken'), child: const Text('İşlem yapıldı')),
                        ],
                      ]),
                    ]),
                  ),
                ),
            ]);
          },
        ),
      ]),
    );
  }
}
