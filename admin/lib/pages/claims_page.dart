import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core.dart';
import '../platform/bytes_viewer.dart';
import '../responsive.dart';
import 'xp_breakdown.dart';

const claimStatusLabels = {
  'pending': 'Beklemede',
  'completed': 'Tamamlandı',
  'rejected': 'Reddedildi',
  'cancelled': 'İptal',
};

(Color, Color, IconData) claimStatusStyle(String? s) => switch (s) {
      'completed' => (C.accent, C.primarySoft, Icons.check_circle_rounded),
      'rejected' => (C.danger, C.dangerSoft, Icons.cancel_rounded),
      'cancelled' => (C.text2, C.surfaceAlt, Icons.block_rounded),
      _ => (C.warning, C.warningSoft, Icons.schedule_rounded),
    };

class ClaimStatusChip extends StatelessWidget {
  final String? status;
  const ClaimStatusChip(this.status, {super.key});
  @override
  Widget build(BuildContext context) {
    final (fg, bg, icon) = claimStatusStyle(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 14, color: fg),
        const SizedBox(width: 4),
        Text(claimStatusLabels[status] ?? '$status', style: TextStyle(color: fg, fontWeight: FontWeight.w700, fontSize: 12)),
      ]),
    );
  }
}

/// Talebi sonuçlandırır. Ret: XP ve stok iadesi sunucuda, tek transaction'da ve yalnızca bir kez.
Future<void> resolveClaim(BuildContext context, String claimId, Map<String, dynamic> data, String status) async {
  final note = TextEditingController();
  PlatformFile? proof;
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, set) => AlertDialog(
        title: Text(status == 'completed' ? 'Talebi tamamla' : 'Talebi reddet'),
        content: SizedBox(
          width: 460,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${data['rewardName']} · @${data['username']}'),
            if (status == 'rejected')
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text('${numFmt.format(data['priceXp'] ?? 0)} XP kullanıcıya otomatik iade edilecek.',
                    style: const TextStyle(color: C.warning, fontWeight: FontWeight.w600)),
              ),
            const SizedBox(height: 12),
            TextField(
                controller: note,
                maxLines: 3,
                maxLength: 500,
                decoration: const InputDecoration(labelText: 'Yönetici notu (kullanıcı görür)')),
            if (status == 'completed')
              Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                OutlinedButton.icon(
                  icon: const Icon(Icons.attach_file),
                  label: const Text('Kanıt ekle (isteğe bağlı)'),
                  onPressed: () async {
                    final r = await FilePicker.platform.pickFiles(
                      type: FileType.custom,
                      allowedExtensions: ['jpg', 'jpeg', 'png', 'pdf'],
                      withData: true,
                    );
                    if (r != null && r.files.isNotEmpty) set(() => proof = r.files.first);
                  },
                ),
                if (proof != null)
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 360),
                    child: Text(proof!.name, overflow: TextOverflow.ellipsis),
                  ),
              ]),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: status == 'rejected' ? C.danger : C.primary),
            onPressed: () => Navigator.pop(c, true),
            child: Text(status == 'completed' ? 'Tamamlandı olarak işaretle' : 'Reddet ve XP iade et'),
          ),
        ],
      ),
    ),
  );
  if (ok != true || !context.mounted) return;
  try {
    String? proofPath;
    final p = proof;
    if (p != null && p.bytes != null) {
      if (p.size > 5 * 1024 * 1024) throw Exception('Kanıt dosyası 5 MB\'tan küçük olmalı.');
      final ext = (p.extension ?? '').toLowerCase();
      final type = ext == 'pdf' ? 'application/pdf' : ext == 'png' ? 'image/png' : 'image/jpeg';
      // 2026-11-27: kanıt SUNUCUDA yazılır (adminUploadClaimProof): istemci SDK'sıyla yüklemede Firebase dosyaya
      // kuralları atlayan bir indirme erişim anahtarı ekler; sunucu (Admin SDK) yüklemesinde anahtar OLUŞMAZ.
      final up = await AdminApi.call('adminUploadClaimProof', {
        'claimId': claimId,
        'contentType': type,
        'dataBase64': base64Encode(p.bytes!),
      });
      proofPath = up['proofPath'] as String?;
    }
    try {
      await AdminApi.call('adminUpdateClaim', {
        'claimId': claimId,
        'status': status,
        if (note.text.trim().isNotEmpty) 'adminNote': note.text.trim(),
        if (proofPath != null) 'proofPath': proofPath,
      });
    } catch (_) {
      // Dosya yüklendi ama talep güncellenemedi → dosya hiçbir talebe bağlı değil (sahipsiz). Silinmez; denetim
      // kaydına bildirilir (yalnızca talep kimliği + yol; bağlantı/anahtar yok). Bildirim de başarısız olursa
      // asıl hata yine gösterilir.
      if (proofPath != null) {
        try {
          await AdminApi.call('adminRecordOrphanProof', {'claimId': claimId, 'proofPath': proofPath});
        } catch (_) {}
      }
      rethrow;
    }
    if (context.mounted) snack(context, status == 'completed' ? 'Talep tamamlandı' : 'Talep reddedildi, XP iade edildi');
  } catch (e) {
    if (context.mounted) snack(context, '$e', error: true);
  }
}

Future<void> showClaimEmail(BuildContext context, Map<String, dynamic> c) async {
  if (c['uid'] == null) {
    snack(context, 'Kullanıcı hesabını silmiş.', error: true);
    return;
  }
  try {
    final r = await AdminApi.call('adminGetUserEmail', {'uid': c['uid'], 'reason': 'Ödül talebi: ${c['rewardName']}', 'reasonCode': 'rewardDelivery'});
    if (!context.mounted) return;
    showDialog(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('@${c['username']}'),
        content: SelectableText('${r['email']}'),
        actions: [
          TextButton(
            onPressed: () => launchUrl(Uri.parse(
                'mailto:${r['email']}?subject=${Uri.encodeComponent('Eko Okur ödül talebin: ${c['rewardName']}')}')),
            child: const Text('E-posta yaz'),
          ),
          FilledButton(onPressed: () => Navigator.pop(d), child: const Text('Kapat')),
        ],
      ),
    );
  } catch (e) {
    if (context.mounted) snack(context, '$e', error: true);
  }
}

/// En büyük kanıt boyutu (yükleme sınırı 5 MB, Storage kuralı < 5 MB).
const proofMaxBytes = 5 * 1024 * 1024;

/// Kanıt türü dosya uzantısından (yükleme sırasında da aynı eşleme kullanılır).
String proofContentType(String path) {
  final p = path.toLowerCase();
  if (p.endsWith('.pdf')) return 'application/pdf';
  if (p.endsWith('.png')) return 'image/png';
  return 'image/jpeg';
}

/// Kanıtı açar (2026-11-27): paylaşılabilir indirme bağlantısı ÜRETİLMEZ ve Storage istemci SDK'sı KULLANILMAZ
/// (Firebase API okuması dosyaya erişim anahtarı ekleyebiliyor). Dosya yetki denetimli `adminGetClaimProof` sunucu
/// fonksiyonundan alınır (her görüntüleme denetim kaydına yazılır) ve yerel bir `blob:` adresinde açılır.
/// Hata mesajında dosya yolu/bağlantı gösterilmez.
Future<void> openClaimProof(BuildContext context, String claimId) async {
  try {
    final r = await AdminApi.call('adminGetClaimProof', {'claimId': claimId});
    final bytes = base64Decode(r['dataBase64'] as String);
    if (bytes.isEmpty || bytes.length > proofMaxBytes) throw StateError('size');
    await openBytesInNewTab(bytes, (r['contentType'] as String?) ?? 'application/octet-stream');
  } catch (e) {
    if (context.mounted) snack(context, 'Kanıt dosyası açılamadı (${e.runtimeType}).', error: true);
  }
}

class ClaimsPage extends StatefulWidget {
  const ClaimsPage({super.key});
  @override
  State<ClaimsPage> createState() => _ClaimsPageState();
}

class _ClaimsPageState extends State<ClaimsPage> {
  String _status = 'pending';

  @override
  Widget build(BuildContext context) {
    final pad = pagePadding(context);
    return AdminPage(
      title: 'Ödül Talepleri',
      body: Column(children: [
        Padding(
          padding: EdgeInsets.fromLTRB(pad, 0, pad, 16),
          child: Align(
            alignment: Alignment.centerLeft,
            child: AdaptiveChoiceBar<String>(
              keyPrefix: 'claim-filter',
              segmentedMinWidth: 470,
              options: [for (final e in claimStatusLabels.entries) (e.key, e.value)],
              selected: _status,
              onSelected: (v) => setState(() => _status = v),
            ),
          ),
        ),
        Expanded(
          child: StreamBuilder(
            stream: FirebaseFirestore.instance
                .collection('rewardClaims')
                .where('status', isEqualTo: _status)
                .orderBy('createdAt', descending: true)
                .limit(100)
                .snapshots(),
            builder: (context, s) {
              if (s.hasError) return Center(child: Text('${s.error}'));
              if (!s.hasData) return const Center(child: CircularProgressIndicator());
              final docs = s.data!.docs;
              if (docs.isEmpty) return const Center(child: Text('Bu durumda talep yok.', style: TextStyle(color: C.text2)));
              return ListView(padding: EdgeInsets.symmetric(horizontal: pad), children: [
                for (final d in docs)
                  ClaimCard(
                    claimId: d.id,
                    data: d.data(),
                    onOpen: () => Navigator.push(
                        context, MaterialPageRoute(builder: (_) => ClaimDetailPage(claimId: d.id))),
                    onEmail: () => showClaimEmail(context, d.data()),
                    onProof: () => openClaimProof(context, d.id),
                    onReject: () => resolveClaim(context, d.id, d.data(), 'rejected'),
                    onComplete: () => resolveClaim(context, d.id, d.data(), 'completed'),
                  ),
              ]);
            },
          ),
        ),
      ]),
    );
  }
}

/// Talep listesindeki kart. Genişte önceki tek satır; dar alanda (telefon) bilgi + durum üstte, işlemler altta
/// (e-posta/kanıt ikonları ve tam genişlikte Reddet/Tamamla). Onay pencereleri ([resolveClaim]) aynı.
class ClaimCard extends StatelessWidget {
  final String claimId;
  final Map<String, dynamic> data;
  final VoidCallback onOpen;
  final VoidCallback onEmail;
  final VoidCallback onProof;
  final VoidCallback onReject;
  final VoidCallback onComplete;
  const ClaimCard({
    super.key,
    required this.claimId,
    required this.data,
    required this.onOpen,
    required this.onEmail,
    required this.onProof,
    required this.onReject,
    required this.onComplete,
  });

  @override
  Widget build(BuildContext context) {
    final d = data;
    final pending = d['status'] == 'pending';
    final info = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('${d['rewardName']} — ${numFmt.format(d['priceXp'] ?? 0)} XP', style: const TextStyle(fontWeight: FontWeight.bold)),
      Text('@${d['username']} · ${fmtTs(d['createdAt'])}', style: const TextStyle(color: C.text2)),
      if (d['adminNote'] != null) Text('Not: ${d['adminNote']}'),
      if (d['refunded'] == true) const Text('XP iade edildi', style: TextStyle(color: C.warning)),
    ]);
    final mail = IconButton(
        key: Key('claim-email-$claimId'), tooltip: 'E-posta', icon: const Icon(Icons.mail_outline), onPressed: onEmail);
    final proof = d['proofPath'] == null
        ? null
        : IconButton(
            key: Key('claim-proof-$claimId'), tooltip: 'Kanıtı aç', icon: const Icon(Icons.attachment), onPressed: onProof);
    final reject = OutlinedButton(key: Key('claim-reject-$claimId'), onPressed: onReject, child: const Text('Reddet'));
    final complete = FilledButton(key: Key('claim-complete-$claimId'), onPressed: onComplete, child: const Text('Tamamla'));
    return Card(
      key: Key('claim-card-$claimId'),
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onOpen,
        child: LayoutBuilder(builder: (context, c) {
          if (c.maxWidth >= 640) {
            return Padding(
              padding: const EdgeInsets.all(16),
              child: Row(children: [
                Expanded(child: info),
                ClaimStatusChip(d['status'] as String?),
                mail,
                if (proof != null) proof,
                if (pending) ...[
                  const SizedBox(width: 8),
                  reject,
                  const SizedBox(width: 8),
                  complete,
                ],
              ]),
            );
          }
          return Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: info),
                const SizedBox(width: 8),
                ClaimStatusChip(d['status'] as String?),
              ]),
              const SizedBox(height: 6),
              Row(children: [
                mail,
                if (proof != null) proof,
                const Spacer(),
                const Text('Ayrıntı', style: TextStyle(color: C.text2)),
                const Icon(Icons.chevron_right, color: C.text2),
              ]),
              if (pending) ...[
                const SizedBox(height: 4),
                ActionGroup(stackBelow: 360, children: [reject, complete]),
              ],
            ]),
          );
        }),
      ),
    );
  }
}

/// Sipariş (ödül talebi) detay sayfası. Bildirim merkezinden de açılır.
class ClaimDetailPage extends StatelessWidget {
  final String claimId;
  const ClaimDetailPage({super.key, required this.claimId});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Sipariş detayı')),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance.collection('rewardClaims').doc(claimId).snapshots(),
        builder: (context, s) {
          if (s.hasError) return Center(child: Text('${s.error}'));
          if (!s.hasData) return const Center(child: CircularProgressIndicator());
          final c = s.data!.data();
          if (c == null) return const Center(child: Text('Sipariş bulunamadı.'));
          final status = c['status'] as String?;
          final compact = screenClassOf(context).isCompact;
          // Genişte etiket 170 px sütunda (önceki görünüm); dar alanda etiket üstte, değer altta.
          Widget row(String k, String v) => InfoRow(
                label: k,
                labelWidth: 170,
                stackBelow: 420,
                padding: const EdgeInsets.symmetric(vertical: 6),
                value: SelectableText(v, style: const TextStyle(fontWeight: FontWeight.w600)),
              );
          return Align(
            alignment: Alignment.topLeft,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: ListView(padding: EdgeInsets.fromLTRB(compact ? 12 : 24, 0, compact ? 12 : 24, 24), children: [
                Card(
                  child: Padding(
                    padding: EdgeInsets.all(compact ? 16 : 24),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(color: C.primarySoft, borderRadius: BorderRadius.circular(14)),
                          child: const Icon(Icons.redeem_rounded, color: C.accent),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('${c['rewardName']}', style: Theme.of(context).textTheme.titleLarge),
                            Text('${numFmt.format(c['priceXp'] ?? 0)} XP', style: const TextStyle(color: C.gold, fontWeight: FontWeight.w800)),
                          ]),
                        ),
                        ClaimStatusChip(status),
                      ]),
                      const Divider(height: 32),
                      row('Sipariş no', claimId),
                      row('Kullanıcı', '@${c['username']}'),
                      row('Oluşturulma', fmtTs(c['createdAt'])),
                      if (c['handledAt'] != null) row('Sonuçlanma', fmtTs(c['handledAt'])),
                      row('XP iadesi', c['refunded'] == true ? 'Yapıldı (${fmtTs(c['refundedAt'])})' : 'Yok'),
                      if (c['adminNote'] != null) row('Yönetici notu', '${c['adminNote']}'),
                      if (c['userDeleted'] == true) row('Hesap', 'Kullanıcı hesabını silmiş'),
                      const SizedBox(height: 16),
                      ActionGroup(spacing: 10, children: [
                        OutlinedButton.icon(
                          onPressed: () => showClaimEmail(context, c),
                          icon: const Icon(Icons.mail_outline),
                          label: const Text('E-posta adresini gör'),
                        ),
                        if (c['proofPath'] != null)
                          OutlinedButton.icon(
                            onPressed: () => openClaimProof(context, claimId),
                            icon: const Icon(Icons.attachment),
                            label: const Text('Kanıtı aç'),
                          ),
                        if (status == 'pending') ...[
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(foregroundColor: C.danger),
                            onPressed: () => resolveClaim(context, claimId, c, 'rejected'),
                            icon: const Icon(Icons.close_rounded),
                            label: const Text('Reddet ve XP iade et'),
                          ),
                          FilledButton.icon(
                            onPressed: () => resolveClaim(context, claimId, c, 'completed'),
                            icon: const Icon(Icons.check_rounded),
                            label: const Text('Tamamlandı'),
                          ),
                        ],
                      ]),
                    ]),
                  ),
                ),
                // D9: XP kaynak analizi — yalnızca yönetici yüklediğinde okunur (hesap silinmişse gösterilmez).
                if (c['uid'] != null && c['userDeleted'] != true) ...[
                  const SizedBox(height: 16),
                  XpBreakdownCard(claimId: claimId),
                ],
              ]),
            ),
          );
        },
      ),
    );
  }
}
