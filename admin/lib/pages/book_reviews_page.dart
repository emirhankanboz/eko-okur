import 'package:flutter/material.dart';

import '../access_reason.dart';
import '../core.dart';
import '../moderation_rules.dart';
import '../responsive.dart';
import 'user_details.dart';

typedef BookListFn = Future<List<Map<String, dynamic>>> Function(String status);
typedef BookReviewFn = Future<Map<String, dynamic>> Function(
    Map<String, dynamic> item, String decision, String? reason, String? reasonCode);

Future<List<Map<String, dynamic>>> _defaultList(String status) async {
  final r = await AdminApi.call('adminListBookSubmissions', {'status': status});
  return List<Map<String, dynamic>>.from((r['items'] as List).map((e) => Map<String, dynamic>.from(e as Map)));
}

Future<Map<String, dynamic>> _defaultReview(Map<String, dynamic> item, String decision, String? reason, String? reasonCode) =>
    AdminApi.call('adminReviewBook', {
      'uid': item['uid'],
      'bookId': item['bookId'],
      'decision': decision,
      if (reason != null && reason.isNotEmpty) 'reason': reason,
      if (reasonCode != null) 'reasonCode': reasonCode,
    });

/// Kitap Onayları (2026-11-28): kullanıcıların gönderdiği kitaplar yönetici onayından sonra okuma kaydı olur ve XP
/// kazandırır. Liste ve işlemler yalnızca sunucu fonksiyonlarıyla (`adminListBookSubmissions`, `adminReviewBook`);
/// onay/ret denetim kaydına yazılır. Ret gerekçesi zorunludur ve kullanıcıya gösterilir.
class BookReviewsPage extends StatefulWidget {
  final VoidCallback? onChanged;
  final BookListFn list;
  final BookReviewFn review;
  const BookReviewsPage({super.key, this.onChanged, this.list = _defaultList, this.review = _defaultReview});
  @override
  State<BookReviewsPage> createState() => _BookReviewsPageState();
}

class _BookReviewsPageState extends State<BookReviewsPage> {
  String _status = 'pending';
  late Future<List<Map<String, dynamic>>> _future = widget.list(_status);
  final Set<String> _busy = {};

  void _reload() => setState(() {
        _future = widget.list(_status);
      });

  Future<void> _decide(Map<String, dynamic> b, String decision) async {
    String? reason;
    String? reasonCode;
    if (decision == 'reject') {
      final r = await _askRejectReason(b);
      if (r == null) return;
      (reason, reasonCode) = r;
    } else {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Kitabı onayla'),
          content: Text(bookApproveConfirmText(b), key: const Key('approve-text')),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
            FilledButton(key: const Key('approve-confirm'), onPressed: () => Navigator.pop(c, true), child: const Text('Onayla')),
          ],
        ),
      );
      if (ok != true) return;
    }
    if (!mounted) return;
    final id = '${b['bookId']}';
    setState(() => _busy.add(id));
    try {
      final r = await widget.review(b, decision, reason, reasonCode);
      if (!mounted) return;
      snack(context, bookReviewResultMessage(decision, r));
      widget.onChanged?.call();
      _reload();
    } catch (e) {
      if (mounted) snack(context, '$e', error: true);
      _reload();
    } finally {
      if (mounted) setState(() => _busy.remove(id));
    }
  }

  /// Ret gerekçesi: (açıklama, kategori). Kategori yeterliyse açıklama boş bırakılabilir (kullanıcıya kategorinin adı
  /// gösterilir); kategori yoksa veya "Diğer" ise açıklama zorunlu. İptal → null.
  Future<(String?, String?)?> _askRejectReason(Map<String, dynamic> b) async {
    final reason = TextEditingController();
    String? err;
    String? code;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setD) => AlertDialog(
          title: const Text('Kitabı reddet'),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('"${b['title']}" reddedilecek; XP verilmez. Gerekçe kullanıcıya gösterilir ve denetim kaydına yazılır.'),
            const SizedBox(height: 12),
            ReasonCodeField(action: 'reject_book', value: code, onChanged: (v) => setD(() => code = v)),
            TextField(
              key: const Key('reject-reason'),
              controller: reason,
              maxLength: accessReasonMax,
              decoration: InputDecoration(
                labelText: 'Ret gerekçesi (kategori yeterliyse isteğe bağlı)',
                helperText: 'Kullanıcının görebileceği kısa ve nazik bir açıklama yazın; kişisel bilgi yazmayın. Açıklama '
                    'boşsa kullanıcıya seçilen kategori gösterilir.',
                helperMaxLines: 2,
                errorText: err,
              ),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
            FilledButton(
              key: const Key('reject-confirm'),
              style: FilledButton.styleFrom(backgroundColor: C.danger),
              onPressed: () {
                final e = reasonWithCodeError(reason.text, code);
                if (e != null) return setD(() => err = e);
                Navigator.pop(c, true);
              },
              child: const Text('Reddet'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return null;
    final text = reason.text.trim();
    return (text.isEmpty ? null : text, code);
  }

  @override
  Widget build(BuildContext context) {
    return AdminPage(
      title: 'Kitap Onayları',
      actions: [IconButton(tooltip: 'Yenile', onPressed: _reload, icon: const Icon(Icons.refresh))],
      body: ListView(padding: EdgeInsets.all(pagePadding(context)), children: [
        Wrap(spacing: 8, runSpacing: 4, children: [
          for (final (v, l) in const [('pending', 'Bekleyen'), ('approved', 'Onaylanan'), ('rejected', 'Reddedilen')])
            ChoiceChip(
              key: Key('filter-$v'),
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
            if (snap.hasError) return Text('${snap.error}'.replaceFirst('Exception: ', ''), style: const TextStyle(color: C.danger));
            if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
            final list = snap.data!;
            if (list.isEmpty) return const Padding(padding: EdgeInsets.all(24), child: Text('Bu durumda kitap talebi yok.'));
            return Column(children: [for (final b in list) _tile(b)]);
          },
        ),
      ]),
    );
  }

  Widget _tile(Map<String, dynamic> b) {
    final id = '${b['bookId']}';
    final busy = _busy.contains(id);
    return Card(
      key: Key('book-review-$id'),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Text('${b['title'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
            ),
            const SizedBox(width: 8),
            Text(bookReviewStatusLabel(b['status'] as String?), style: const TextStyle(color: C.text2, fontSize: 12)),
          ]),
          const SizedBox(height: 4),
          Text('Yazar: ${authorLabel(b['author'])} · ${b['pages'] ?? 0} sayfa · Tahmini taban XP: ${b['baseXp'] ?? 0}'),
          Text(
            'Kullanıcı: ${b['username'] != null ? '@${b['username']}' : '—'} · Gönderim: ${fmtTs(b['submittedAt'])}',
            style: const TextStyle(color: C.text2, fontSize: 13),
          ),
          for (final w in bookReviewWarnings(b))
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(w, style: const TextStyle(color: C.warning, fontWeight: FontWeight.w600)),
            ),
          if ('${b['review'] ?? ''}'.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text('Değerlendirme: ${b['review']}', maxLines: 4, overflow: TextOverflow.ellipsis),
          ],
          if (b['status'] == 'approved')
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('Onaylandı · ${fmtTs(b['reviewedAt'])} · ${b['xpAwarded'] ?? 0} XP verildi',
                  style: const TextStyle(color: C.accent, fontWeight: FontWeight.w600)),
            ),
          if (b['status'] == 'rejected')
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('Reddedildi · ${fmtTs(b['reviewedAt'])} · Gerekçe: ${reasonCodeLabel('reject_book', b['rejectReasonCode'] as String?) ?? ''}${b['rejectReasonCode'] != null && b['rejectReason'] != null ? ' — ' : ''}${b['rejectReason'] ?? ''}',
                  style: const TextStyle(color: C.danger, fontWeight: FontWeight.w600)),
            ),
          const SizedBox(height: 8),
          // Telefonda düğmeler tam genişlikte ve 48 px (onay/ret pencereleri aynen).
          ActionGroup(children: [
            OutlinedButton.icon(
              onPressed: () => showUserDetails(context, '${b['uid']}'),
              icon: const Icon(Icons.person_search_outlined),
              label: const Text('Kullanıcıyı incele'),
            ),
            if (b['status'] == 'pending') ...[
              OutlinedButton(
                key: Key('reject-$id'),
                style: OutlinedButton.styleFrom(foregroundColor: C.danger),
                onPressed: busy ? null : () => _decide(b, 'reject'),
                child: const Text('Reddet'),
              ),
              FilledButton(
                key: Key('approve-$id'),
                onPressed: busy ? null : () => _decide(b, 'approve'),
                child: const Text('Onayla'),
              ),
            ],
          ]),
        ]),
      ),
    );
  }
}
