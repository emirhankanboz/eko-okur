import 'package:flutter/material.dart';

import '../core.dart';
import '../responsive.dart';

/// D9 (2026-11-28): ödül talebini / kullanıcıyı inceleyen yönetici için XP kaynak analizi.
/// Veri `adminXpBreakdown` sunucu fonksiyonundan YALNIZCA yönetici "Analizi yükle" dediğinde alınır (ekran açılınca
/// otomatik/sürekli okuma yok). Değerler tarafsız bilgi içindir: kimse otomatik olarak "hileci" sayılmaz; engelleme,
/// XP silme veya talep reddi YAPILMAZ. Karar her zaman yöneticidedir.

/// Ledger'da gerçekte var olan kazanç kaynakları (functions/src/lib/xpBreakdown.ts EARN_SOURCES ile aynı sıra).
const xpSourceLabels = <String, String>{
  'book': 'Kitap okuma',
  'eco': 'Çevre faaliyetleri',
  'quiz': 'Bilgi yarışması (quiz)',
  'game': 'Atık Avcısı',
  'questDaily': 'Günlük görevler (günün ilk açılışı dahil)',
  'questWeekly': 'Haftalık görevler',
  'other': 'Diğer / tanımsız kayıt',
};

const _cappedLabels = <String, String>{'book': 'Kitap', 'eco': 'Çevre', 'quiz': 'Quiz', 'game': 'Atık Avcısı'};

int _n(dynamic v) => v is num ? v.toInt() : 0;
Map<String, dynamic> _m(dynamic v) => v is Map ? v.map((k, x) => MapEntry('$k', x)) : <String, dynamic>{};

/// Gün anahtarı "2026-11-28" → "28.11.2026".
String fmtDayKey(String? k) {
  if (k == null || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(k)) return '-';
  final p = k.split('-');
  return '${p[2]}.${p[1]}.${p[0]}';
}

/// Kapsam açıklaması (tam/kısmi) — kısmi geçmişte kesin toplam iddia edilmez.
String xpCoverageText(Map<String, dynamic> cov) {
  final count = _n(cov['ledgerCount']);
  final scanned = _n(cov['scanned']);
  final range = '${fmtDayKey(cov['oldestDayKey'] as String?)} – ${fmtDayKey(cov['newestDayKey'] as String?)}';
  if (count == 0) return 'XP hareketi kaydı yok.';
  if (cov['complete'] == true) return 'Tüm XP geçmişi incelendi: ${numFmt.format(count)} kayıt ($range).';
  return 'KISMİ: toplam ${numFmt.format(count)} kaydın yalnızca en yeni ${numFmt.format(scanned)} kaydı incelendi '
      '($range). Aşağıdaki "tüm zamanlar" değerleri yalnızca bu aralığı kapsar; kesin toplam değildir.';
}

/// Profil bakiyesi ile ledger'ın uyumu (yalnızca tam geçmişte). Fark varsa tarafsız açıklama.
String? xpReconciliationText(Map<String, dynamic>? rec) {
  if (rec == null) return null;
  final td = _n(rec['totalDiff']);
  final sd = _n(rec['spendableDiff']);
  if (td == 0 && sd == 0) return 'Profil bakiyesi XP hareketleriyle birebir uyumlu.';
  return 'Profil bakiyesi XP hareketlerinden farklı (toplam: ${td >= 0 ? '+' : ''}${numFmt.format(td)}, '
      'harcanabilir: ${sd >= 0 ? '+' : ''}${numFmt.format(sd)} XP). Eski sürümlerden kalan, hareket kaydı tutulmadan '
      'yapılmış değişiklikler olabilir; tek başına kötüye kullanım göstergesi değildir.';
}

/// Son 30 günde günlük sınıra ulaşılan günler (yalnızca bilgi; >0 olması tek başına bir şey kanıtlamaz).
String xpCapDaysText(Map<String, dynamic> capDays, Map<String, dynamic> caps) {
  final parts = <String>[
    for (final e in _cappedLabels.entries)
      if (_n(capDays[e.key]) > 0) '${e.value}: ${_n(capDays[e.key])} gün (sınır ${_n(caps[e.key])} XP)',
  ];
  if (parts.isEmpty) return 'Son 30 günde hiçbir sınırlı kategoride günlük XP sınırına ulaşılmadı.';
  return 'Son 30 günde günlük sınıra ulaşılan günler — ${parts.join(' · ')}. '
      'Düzenli kullanan kullanıcılarda olağandır; yalnızca inceleme için bilgi.';
}

class XpBreakdownCard extends StatefulWidget {
  /// Ödül talebi kimliği (talep detayından) veya kullanıcı kimliği (kullanıcı ayrıntısından) — biri verilmeli.
  final String? claimId;
  final String? uid;

  /// Testlerde sunucu çağrısının yerine geçer.
  final Future<Map<String, dynamic>> Function(Map<String, dynamic> data)? loader;
  const XpBreakdownCard({super.key, this.claimId, this.uid, this.loader}) : assert(claimId != null || uid != null);

  @override
  State<XpBreakdownCard> createState() => _XpBreakdownCardState();
}

class _XpBreakdownCardState extends State<XpBreakdownCard> {
  Map<String, dynamic>? _data;
  bool _loading = false;
  String? _error;

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final req = widget.claimId != null ? {'claimId': widget.claimId} : {'uid': widget.uid};
      final r = await (widget.loader ?? (d) => AdminApi.call('adminXpBreakdown', d))(req);
      if (mounted) setState(() => _data = r);
    } catch (e) {
      if (mounted) setState(() => _error = '$e'.replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    return Card(
      key: const Key('xp-breakdown-card'),
      child: Padding(
        padding: EdgeInsets.all(screenClassOf(context).isCompact ? 16 : 24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // Dar alanda (telefon) "Analizi yükle" başlığın altında tam genişlikte; genişte önceki tek satır.
          LayoutBuilder(builder: (context, c) {
            final title = Expanded(child: Text('XP kaynak analizi', style: Theme.of(context).textTheme.titleMedium));
            final load = FilledButton.icon(
              key: const Key('xp-breakdown-load'),
              onPressed: _loading ? null : _load,
              icon: _loading
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.download_outlined),
              label: const Text('Analizi yükle'),
            );
            final refresh =
                IconButton(tooltip: 'Yenile', onPressed: _loading ? null : _load, icon: const Icon(Icons.refresh));
            final head = [const Icon(Icons.insights_outlined, color: C.accent), const SizedBox(width: 10), title];
            if (c.maxWidth < 360 && d == null) {
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: head),
                const SizedBox(height: 10),
                ConstrainedBox(constraints: const BoxConstraints(minHeight: minTouchTarget), child: load),
              ]);
            }
            return Row(children: [...head, if (d == null) load else refresh]);
          }),
          if (d == null && _error == null)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'Kullanıcının XP\'yi hangi kaynaklardan kazandığını gösterir. Yalnızca siz yüklediğinizde okunur; '
                'görüntüleme denetim kaydına yazılır.',
                style: TextStyle(color: C.text2, fontSize: 13),
              ),
            ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('Analiz yüklenemedi: $_error', style: const TextStyle(color: C.danger)),
            ),
          if (d != null) ...[const SizedBox(height: 12), XpBreakdownView(data: d)],
        ]),
      ),
    );
  }
}

/// Analiz sonucunun salt gösterimi (testlenebilir).
class XpBreakdownView extends StatelessWidget {
  final Map<String, dynamic> data;
  const XpBreakdownView({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    final cov = _m(data['coverage']);
    final earned = _m(data['earned']);
    final w7 = _m(_m(data['windows'])['last7']);
    final w30 = _m(_m(data['windows'])['last30']);
    final claim = data['claim'] == null ? null : _m(data['claim']);
    final complete = cov['complete'] == true;
    final rec = xpReconciliationText(data['reconciliation'] == null ? null : _m(data['reconciliation']));
    // Genişte etiket 230 px sütunda (önceki görünüm); dar alanda (telefon) etiket üstte, değer altta.
    Widget kv(String k, String v, {Color? color}) => InfoRow(
          label: k,
          labelWidth: 230,
          value: Text(v, style: TextStyle(fontWeight: FontWeight.w600, color: color)),
        );
    String w(Map<String, dynamic> win, String key) => win['complete'] == true
        ? numFmt.format(_n(_m(win['earned'])[key]))
        : '≥ ${numFmt.format(_n(_m(win['earned'])[key]))}';
    final allLabel = complete ? 'Tüm zamanlar' : 'İncelenen aralık';

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(xpCoverageText(cov),
          key: const Key('xp-coverage'),
          style: TextStyle(
              color: complete ? C.text2 : C.warning, fontWeight: complete ? FontWeight.w400 : FontWeight.w700)),
      const SizedBox(height: 12),
      kv('Toplam XP (profil)', '${numFmt.format(_n(data['totalXp']))} XP'),
      kv('Harcanabilir XP (profil)', '${numFmt.format(_n(data['spendableXp']))} XP'),
      if (claim != null && claim['priceXp'] != null)
        kv('Bu talebin XP maliyeti', '${numFmt.format(_n(claim['priceXp']))} XP', color: C.gold),
      if (data['accountAgeDays'] != null) kv('Hesap yaşı', '${_n(data['accountAgeDays'])} gün'),
      kv('Kazanılan XP ($allLabel)', '${numFmt.format(_n(data['earnedTotal']))} XP'),
      kv('Harcanan XP (ödüller)', '${numFmt.format(_n(data['spent']))} XP'),
      kv('İade edilen XP (reddedilen talepler)', '${numFmt.format(_n(data['refunded']))} XP'),
      kv(
          'Geri alınan XP (kitap)',
          _n(data['revokeUnrecovered']) > 0
              ? '${numFmt.format(_n(data['revoked']))} XP (${numFmt.format(_n(data['revokeUnrecovered']))} XP harcandığı için bakiyeden düşülemedi)'
              : '${numFmt.format(_n(data['revoked']))} XP'),
      const SizedBox(height: 16),
      // Dar alanda (telefon) dört sütunlu tablo yerine kaynak başına satır; genişte önceki tablo.
      LayoutBuilder(builder: (context, c) {
        if (c.maxWidth < 520) {
          String tot(Map<String, dynamic> win) => win['complete'] == true
              ? numFmt.format(_n(win['earnedTotal']))
              : '≥ ${numFmt.format(_n(win['earnedTotal']))}';
          Widget item(String label, String all, String d30, String d7, {bool bold = false}) => Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: C.border))),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(label, style: TextStyle(fontWeight: bold ? FontWeight.w800 : FontWeight.w600)),
                  const SizedBox(height: 6),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    StatPill(label: allLabel, value: all),
                    StatPill(label: 'Son 30 gün${w30['complete'] == true ? '' : ' (kısmi)'}', value: d30),
                    StatPill(label: 'Son 7 gün${w7['complete'] == true ? '' : ' (kısmi)'}', value: d7),
                  ]),
                ]),
              );
          return Column(key: const Key('xp-source-list'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final e in xpSourceLabels.entries)
              if (e.key != 'other' || _n(earned['other']) > 0)
                item(e.value, numFmt.format(_n(earned[e.key])), w(w30, e.key), w(w7, e.key)),
            item('Toplam kazanç', numFmt.format(_n(data['earnedTotal'])), tot(w30), tot(w7), bold: true),
          ]);
        }
        return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          key: const Key('xp-source-table'),
          headingRowHeight: 36,
          dataRowMinHeight: 32,
          dataRowMaxHeight: 36,
          columns: [
            const DataColumn(label: Text('Kaynak')),
            DataColumn(label: Text(allLabel), numeric: true),
            DataColumn(label: Text('Son 30 gün${w30['complete'] == true ? '' : ' (kısmi)'}'), numeric: true),
            DataColumn(label: Text('Son 7 gün${w7['complete'] == true ? '' : ' (kısmi)'}'), numeric: true),
          ],
          rows: [
            for (final e in xpSourceLabels.entries)
              if (e.key != 'other' || _n(earned['other']) > 0)
                DataRow(cells: [
                  DataCell(Text(e.value)),
                  DataCell(Text(numFmt.format(_n(earned[e.key])))),
                  DataCell(Text(w(w30, e.key))),
                  DataCell(Text(w(w7, e.key))),
                ]),
            DataRow(cells: [
              const DataCell(Text('Toplam kazanç', style: TextStyle(fontWeight: FontWeight.w800))),
              DataCell(
                  Text(numFmt.format(_n(data['earnedTotal'])), style: const TextStyle(fontWeight: FontWeight.w800))),
              DataCell(Text(
                  w30['complete'] == true
                      ? numFmt.format(_n(w30['earnedTotal']))
                      : '≥ ${numFmt.format(_n(w30['earnedTotal']))}',
                  style: const TextStyle(fontWeight: FontWeight.w800))),
              DataCell(Text(
                  w7['complete'] == true
                      ? numFmt.format(_n(w7['earnedTotal']))
                      : '≥ ${numFmt.format(_n(w7['earnedTotal']))}',
                  style: const TextStyle(fontWeight: FontWeight.w800))),
            ]),
          ],
        ),
      );
      }),
      const SizedBox(height: 12),
      Text('Etkin gün: son 7 günde ${_n(w7['activeDays'])}, son 30 günde ${_n(w30['activeDays'])}.',
          style: const TextStyle(color: C.text2, fontSize: 13)),
      const SizedBox(height: 4),
      Text(xpCapDaysText(_m(data['capDaysLast30']), _m(data['dailyCaps'])),
          style: const TextStyle(color: C.text2, fontSize: 13)),
      if (rec != null) ...[
        const SizedBox(height: 4),
        Text(rec, key: const Key('xp-reconciliation'), style: const TextStyle(color: C.text2, fontSize: 13)),
      ],
      const SizedBox(height: 8),
      const Text(
        'Düello ve rozetler XP kazandırmaz. Bu bilgiler yalnızca incelemeye yardımcı olur; kullanıcı hakkında otomatik '
        'bir karar verilmez. Talebi onaylama/reddetme kararı size aittir.',
        style: TextStyle(color: C.muted, fontSize: 12),
      ),
    ]);
  }
}
