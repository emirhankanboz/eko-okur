import 'package:flutter/material.dart';

import '../access_reason.dart';
import '../core.dart';
import '../moderation_rules.dart';

/// Yönetici kitap silme onayı (2026-11-28): gerekçe + isteğe bağlı "XP'yi de geri al" (varsayılan KAPALI).
/// Geri alınacak miktar SUNUCUDAN (`adminBookXpPreview`, kitabın kalıcı XP kaydı) gelir ve onaydan önce gösterilir;
/// harcanmış olduğu için geri alınamayacak kısım ve bekleyen ödül talebi uyarısı da burada görünür.
class BookDeleteChoice {
  final String reason;
  final bool revokeXp;
  /// K10: yapılandırılmış kategori (isteğe bağlı; seçilmezse kaydedilmez).
  final String? reasonCode;
  const BookDeleteChoice(this.reason, this.revokeXp, [this.reasonCode]);
}

Future<BookDeleteChoice?> showBookDeleteDialog(
  BuildContext context, {
  required String title,
  required Future<Map<String, dynamic>> Function() loadPreview,
}) {
  return showDialog<BookDeleteChoice>(
    context: context,
    builder: (_) => BookDeleteDialog(title: title, loadPreview: loadPreview),
  );
}

class BookDeleteDialog extends StatefulWidget {
  final String title;
  final Future<Map<String, dynamic>> Function() loadPreview;
  const BookDeleteDialog({super.key, required this.title, required this.loadPreview});

  @override
  State<BookDeleteDialog> createState() => _BookDeleteDialogState();
}

class _BookDeleteDialogState extends State<BookDeleteDialog> {
  final _reason = TextEditingController();
  late final Future<Map<String, dynamic>> _preview = widget.loadPreview();
  bool _revoke = false; // varsayılan KAPALI
  String? _reasonCode;
  String? _err;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  void _confirm() {
    final e = accessReasonError(_reason.text);
    if (e != null) return setState(() => _err = e);
    Navigator.pop(context, BookDeleteChoice(_reason.text.trim(), _revoke, _reasonCode));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Kitabı sil'),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
              '"${widget.title}" kullanıcının kitaplığından kaldırılacak (güncel istatistikleri düşer). Rozetler, '
              'tamamlanmış görevler ve ödül talepleri DEĞİŞMEZ. XP yalnızca aşağıdaki seçenek işaretlenirse geri alınır. '
              'İşlem denetim kaydına yazılır.',
            ),
            const SizedBox(height: 12),
            ReasonCodeField(action: 'delete_book', value: _reasonCode, onChanged: (v) => setState(() => _reasonCode = v)),
            TextField(
              key: const Key('book-delete-reason'),
              controller: _reason,
              maxLength: accessReasonMax,
              decoration: InputDecoration(labelText: 'Gerekçe', helperText: bookDeleteReasonWarning, helperMaxLines: 3, errorText: _err),
            ),
            FutureBuilder<Map<String, dynamic>>(
              future: _preview,
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Row(children: [
                      SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                      SizedBox(width: 10),
                      Expanded(child: Text('XP bilgisi sunucudan alınıyor…')),
                    ]),
                  );
                }
                if (snap.hasError) {
                  return Text(
                    'XP bilgisi alınamadı; bu yüzden XP geri alma seçeneği kapalı. Kitap yine de silinebilir.\n'
                    '${'${snap.error}'.replaceFirst('Exception: ', '')}',
                    key: const Key('xp-preview-error'),
                    style: const TextStyle(color: C.danger),
                  );
                }
                final p = snap.data!;
                final earned = (p['earned'] as num?)?.toInt() ?? 0;
                final warn = pendingClaimsWarning(p);
                return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  CheckboxListTile(
                    key: const Key('revoke-xp'),
                    contentPadding: EdgeInsets.zero,
                    value: _revoke,
                    onChanged: earned > 0 ? (v) => setState(() => _revoke = v ?? false) : null,
                    title: const Text("Bu kitaptan kazanılan XP'yi de geri al"),
                  ),
                  Container(
                    key: const Key('xp-preview'),
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: C.surfaceAlt, borderRadius: BorderRadius.circular(10)),
                    child: Text(xpRevokePreviewText(p)),
                  ),
                  if (_revoke && warn != null) ...[
                    const SizedBox(height: 8),
                    Container(
                      key: const Key('pending-claims-warning'),
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(color: C.dangerSoft, borderRadius: BorderRadius.circular(10)),
                      child: Text(warn, style: const TextStyle(fontWeight: FontWeight.w600)),
                    ),
                  ],
                ]);
              },
            ),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Vazgeç')),
        FilledButton(
          key: const Key('book-delete-confirm'),
          style: FilledButton.styleFrom(backgroundColor: C.danger),
          onPressed: _confirm,
          child: Text(_revoke ? "Kitabı sil ve XP'yi geri al" : 'Kitabı sil'),
        ),
      ],
    );
  }
}
