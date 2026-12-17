import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../audit_format.dart';
import '../core.dart';
import '../responsive.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final _ref = FirebaseFirestore.instance.collection('config').doc('emissionFactors');
  final _fields = const {
    'carKgPerKm': 'Araba (kg CO₂e/km)',
    'busKgPerKm': 'Otobüs (kg CO₂e/km)',
    'metroKgPerKm': 'Metro (kg CO₂e/km)',
    'tramKgPerKm': 'Tramvay (kg CO₂e/km)',
  };
  final Map<String, TextEditingController> _ctrls = {};
  final _source = TextEditingController();
  final _version = TextEditingController();
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    for (final k in _fields.keys) {
      _ctrls[k] = TextEditingController();
    }
    _load();
  }

  Future<void> _load() async {
    final d = (await _ref.get()).data() ?? {};
    for (final k in _fields.keys) {
      _ctrls[k]!.text = '${d[k] ?? ''}';
    }
    _source.text = d['source'] as String? ?? '';
    _version.text = d['version'] as String? ?? '';
    if (mounted) setState(() => _loaded = true);
  }

  Future<void> _save() async {
    try {
      final data = <String, dynamic>{
        'source': _source.text.trim(),
        'version': _version.text.trim(),
        'walkKgPerKm': 0,
        'bikeKgPerKm': 0,
      };
      for (final k in _fields.keys) {
        final v = double.tryParse(_ctrls[k]!.text.trim().replaceAll(',', '.'));
        if (v == null || v < 0 || v > 1) throw Exception('${_fields[k]} 0–1 arasında bir sayı olmalı');
        data[k] = v;
      }
      await _ref.set(data, SetOptions(merge: true));
      if (mounted) snack(context, 'Emisyon katsayıları kaydedildi');
    } catch (e) {
      if (mounted) snack(context, '$e', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final compact = screenClassOf(context).isCompact;
    final cardPad = EdgeInsets.all(compact ? 16 : 20);
    return AdminPage(
      title: 'Ayarlar',
      body: ListView(padding: EdgeInsets.all(pagePadding(context, wide: 24)), children: [
        Card(
          child: Padding(
            padding: cardPad,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Başlangıç verisi', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              const Text('Eksikse varsayılan 3 ödülü ve emisyon katsayılarını oluşturur. Mevcut kayıtların üzerine yazmaz.'),
              const SizedBox(height: 12),
              FilledButton.icon(
                icon: const Icon(Icons.auto_fix_high),
                label: const Text('Varsayılan verileri oluştur'),
                onPressed: () async {
                  try {
                    await AdminApi.call('adminBootstrap');
                    await _load();
                    if (context.mounted) snack(context, 'Tamam');
                  } catch (e) {
                    if (context.mounted) snack(context, '$e', error: true);
                  }
                },
              ),
            ]),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: cardPad,
            child: !_loaded
                ? const Center(child: CircularProgressIndicator())
                : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Emisyon katsayıları (tahmini karbon hesabı)', style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 8),
                    const Text('Değerler yolcu-km başına kg CO₂e. Değiştirdiğinizde yalnızca yeni kayıtlar etkilenir; '
                        'kaynak ve sürüm alanlarını mutlaka güncelleyin.', style: TextStyle(color: C.text2)),
                    const SizedBox(height: 12),
                    // Dar alanda alanlar tam genişlikte (alt alta); genişte önceki 220 px'lik dizilim.
                    LayoutBuilder(
                      builder: (context, c) => Wrap(spacing: 12, runSpacing: 12, children: [
                        for (final e in _fields.entries)
                          SizedBox(
                            width: c.maxWidth < 464 ? c.maxWidth : 220,
                            child: TextField(
                              controller: _ctrls[e.key],
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              decoration: InputDecoration(labelText: e.value),
                            ),
                          ),
                      ]),
                    ),
                    const SizedBox(height: 12),
                    TextField(controller: _source, decoration: const InputDecoration(labelText: 'Kaynak')),
                    const SizedBox(height: 12),
                    TextField(controller: _version, decoration: const InputDecoration(labelText: 'Sürüm')),
                    const SizedBox(height: 12),
                    FilledButton(onPressed: _save, child: const Text('Kaydet')),
                  ]),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: cardPad,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Denetim kaydı (son 50)', style: Theme.of(context).textTheme.titleLarge),
              StreamBuilder(
                stream: FirebaseFirestore.instance.collection('adminAudit').orderBy('at', descending: true).limit(50).snapshots(),
                builder: (context, s) {
                  if (s.hasError) return Text('${s.error}');
                  if (!s.hasData) return const LinearProgressIndicator();
                  return Column(children: [
                    for (final d in s.data!.docs)
                      Builder(builder: (_) {
                        final v = formatAuditEntry(d.data(), fmtTs);
                        return ListTile(
                          dense: !compact,
                          contentPadding: compact ? EdgeInsets.zero : null,
                          leading: v.redacted ? const Icon(Icons.shield_outlined, size: 18, color: C.text2) : null,
                          title: Text(v.title),
                          subtitle: Text(v.subtitle),
                        );
                      }),
                  ]);
                },
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}
