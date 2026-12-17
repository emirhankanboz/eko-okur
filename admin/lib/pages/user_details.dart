import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../access_reason.dart';
import '../core.dart';
import '../responsive.dart';
import 'xp_breakdown.dart';
import '../moderation_rules.dart';
import 'book_delete_dialog.dart';

/// Kullanıcı ayrıntısı (2026-11-28): kullanıcının kitapları (yönetici okuma yetkisiyle, ek kural gerekmez), kitap
/// silme (gerekçeli, `adminDeleteBook`) ve hesap silme (güçlü onaylı, `adminDeleteUser` — kullanıcının kendi silmesiyle
/// aynı sunucu altyapısı). Yönetici hesapları ve kendi hesabınız silinemez (sunucu da denetler).
Future<void> showUserDetails(BuildContext context, String uid) {
  return showDialog<void>(context: context, builder: (_) => UserDetailsDialog(uid: uid));
}

class UserDetailsDialog extends StatefulWidget {
  final String uid;
  const UserDetailsDialog({super.key, required this.uid});
  @override
  State<UserDetailsDialog> createState() => _UserDetailsDialogState();
}

class _UserDetailsDialogState extends State<UserDetailsDialog> {
  late final Future<DocumentSnapshot<Map<String, dynamic>>> _user =
      FirebaseFirestore.instance.collection('users').doc(widget.uid).get();
  final Set<String> _busy = {};

  Future<void> _deleteBook(String bookId, Map<String, dynamic> b) async {
    // XP geri alma isteğe bağlı (varsayılan KAPALI); miktar onaydan önce sunucudan alınıp gösterilir (2026-11-28).
    final choice = await showBookDeleteDialog(
      context,
      title: '${b['title'] ?? ''}',
      loadPreview: () => AdminApi.call('adminBookXpPreview', {'uid': widget.uid, 'bookId': bookId}),
    );
    if (choice == null || !mounted) return;
    setState(() => _busy.add(bookId));
    try {
      final r = await AdminApi.call('adminDeleteBook',
          {'uid': widget.uid, 'bookId': bookId, 'reason': choice.reason, if (choice.reasonCode != null) 'reasonCode': choice.reasonCode, if (choice.revokeXp) 'revokeXp': true});
      if (!mounted) return;
      final msg = bookDeleteResultMessage(r['xpRevoke'] as Map<String, dynamic>?, alreadyDeleted: r['alreadyDeleted'] == true);
      if (choice.revokeXp) {
        // Geri alınamayan miktar ve bekleyen talep bilgisi gözden kaçmasın diye pencere ile gösterilir.
        final warn = r['xpRevoke'] is Map<String, dynamic> ? pendingClaimsWarning(r['xpRevoke'] as Map<String, dynamic>) : null;
        await showDialog<void>(
          context: context,
          builder: (c) => AlertDialog(
            title: const Text('Sonuç'),
            content: Text(warn == null ? msg : '$msg\n\n$warn', key: const Key('book-delete-result')),
            actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text('Tamam'))],
          ),
        );
      } else {
        snack(context, msg);
      }
    } catch (e) {
      if (mounted) snack(context, '$e', error: true);
    } finally {
      if (mounted) setState(() => _busy.remove(bookId));
    }
  }

  Future<void> _deleteUser(Map<String, dynamic> u) async {
    final username = '${u['username'] ?? ''}';
    final typed = TextEditingController();
    final reason = TextEditingController();
    var ack = false;
    String? err;
    String? reasonCode;
    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (c) => StatefulBuilder(
        builder: (c, setD) => AlertDialog(
          title: const Text('Hesabı kalıcı olarak sil'),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: C.dangerSoft, borderRadius: BorderRadius.circular(10)),
                  child: Text(
                    'Silinecek hesap: ${u['displayName'] ?? ''} (@$username)\nKimlik: ${widget.uid}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Kullanıcının kendi hesap silmesiyle aynı işlem uygulanır: profil, kitaplar, arkadaşlıklar, istekler ve '
                  'giriş hesabı silinir; düellolar rakipte "Silinmiş kullanıcı" olarak kalır; bekleyen ödül talepleri iptal '
                  'edilip stok iade edilir; tamamlanmış talepler, teslim kanıtları ve denetim kayıtları mevcut saklama '
                  'kurallarıyla korunur. Bu işlem GERİ ALINAMAZ.',
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('confirm-username'),
                  controller: typed,
                  decoration: InputDecoration(
                    labelText: 'Onay için kullanıcı adını yazın: $username',
                    // Telefonda etiket kısaltılabildiği için yazılacak ad ayrıca alanın altında gösterilir.
                    helperText: screenClassOf(context).isCompact ? 'Yazılacak kullanıcı adı: $username' : null,
                    helperMaxLines: 2,
                  ),
                ),
                const SizedBox(height: 8),
                ReasonCodeField(action: 'delete_user', value: reasonCode, onChanged: (v) => setD(() => reasonCode = v)),
                TextField(
                  key: const Key('delete-reason'),
                  controller: reason,
                  maxLength: accessReasonMax,
                  decoration: const InputDecoration(labelText: 'Silme gerekçesi', helperText: accessReasonWarning, helperMaxLines: 3),
                ),
                CheckboxListTile(
                  key: const Key('delete-ack'),
                  contentPadding: EdgeInsets.zero,
                  value: ack,
                  onChanged: (v) => setD(() => ack = v ?? false),
                  title: const Text('Bu işlemin geri alınamayacağını anlıyorum.'),
                ),
                if (err != null) Text(err!, style: const TextStyle(color: C.danger)),
              ]),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
            FilledButton(
              key: const Key('delete-user-confirm'),
              style: FilledButton.styleFrom(backgroundColor: C.danger),
              onPressed: () {
                final e = deleteUserConfirmError(
                    typedUsername: typed.text, username: username, reason: reason.text, acknowledged: ack);
                if (e != null) return setD(() => err = e);
                Navigator.pop(c, true);
              },
              child: const Text('Hesabı sil'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy.add('__user'));
    try {
      await AdminApi.call('adminDeleteUser',
          {'uid': widget.uid, 'reason': reason.text.trim(), if (reasonCode != null) 'reasonCode': reasonCode, 'confirmUsername': typed.text.trim()});
      if (!mounted) return;
      snack(context, 'Hesap silindi');
      Navigator.pop(context);
    } catch (e) {
      if (mounted) snack(context, '$e', error: true);
    } finally {
      if (mounted) setState(() => _busy.remove('__user'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final compact = screenClassOf(context).isCompact;
    return Dialog(
      // Telefonda pencere neredeyse tam ekran (kenarlarda 8 px); diğerlerinde önceki gibi.
      insetPadding: EdgeInsets.all(compact ? 8 : 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 960, maxHeight: 760),
        child: FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          future: _user,
          builder: (context, us) {
            if (us.hasError) return Padding(padding: const EdgeInsets.all(24), child: Text('${us.error}'));
            if (!us.hasData) return const Padding(padding: EdgeInsets.all(48), child: Center(child: CircularProgressIndicator()));
            if (!us.data!.exists) {
              return const Padding(padding: EdgeInsets.all(24), child: Text('Kullanıcı bulunamadı (hesap silinmiş olabilir).'));
            }
            final u = us.data!.data()!;
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              // Dar pencerede ad/bilgi tam genişlikte, düğmeler alt satırda (taşma yok); genişte önceki tek satır.
              LayoutBuilder(builder: (context, c) {
                final narrow = c.maxWidth < 640;
                final info = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${u['displayName'] ?? ''}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                  Text('@${u['username'] ?? ''} · Kayıt: ${fmtTs(u['createdAt'])} · Toplam XP: ${numFmt.format(u['totalXp'] ?? 0)}',
                      style: const TextStyle(color: C.text2)),
                ]);
                // D9: XP kaynak analizi ayrı pencerede, yalnızca istenince yüklenir.
                final xpBtn = OutlinedButton.icon(
                  key: const Key('xp-breakdown-open'),
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (d) => Dialog(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 820, maxHeight: 720),
                        child: SingleChildScrollView(child: XpBreakdownCard(uid: widget.uid)),
                      ),
                    ),
                  ),
                  icon: const Icon(Icons.insights_outlined),
                  label: const Text('XP kaynakları'),
                );
                final delBtn = OutlinedButton.icon(
                  key: const Key('delete-user'),
                  style: OutlinedButton.styleFrom(foregroundColor: C.danger),
                  onPressed: _busy.contains('__user') ? null : () => _deleteUser(u),
                  icon: const Icon(Icons.person_off_outlined),
                  label: const Text('Hesabı sil'),
                );
                final close =
                    IconButton(tooltip: 'Kapat', onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close));
                if (narrow) {
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 4, 8),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: info), close]),
                      const SizedBox(height: 10),
                      Padding(
                        padding: const EdgeInsets.only(right: 12),
                        child: ActionGroup(stackBelow: 360, children: [xpBtn, delBtn]),
                      ),
                    ]),
                  );
                }
                return Padding(
                  padding: const EdgeInsets.fromLTRB(24, 20, 12, 8),
                  child: Row(children: [
                    Expanded(child: info),
                    xpBtn,
                    const SizedBox(width: 8),
                    delBtn,
                    close,
                  ]),
                );
              }),
              Padding(
                padding: EdgeInsets.fromLTRB(compact ? 16 : 24, 0, compact ? 16 : 24, 8),
                child: const Text(
                  'Kitaplar — uygulama yalnızca bitirilmiş kitapları kaydeder (okunan sayfa = kitabın sayfa sayısı).',
                  style: TextStyle(color: C.text2, fontSize: 13),
                ),
              ),
              Expanded(
                child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: FirebaseFirestore.instance
                      .collection('users')
                      .doc(widget.uid)
                      .collection('books')
                      .orderBy('createdAt', descending: true)
                      .limit(200)
                      .snapshots(),
                  builder: (context, bs) {
                    if (bs.hasError) return Center(child: Text('${bs.error}'));
                    if (!bs.hasData) return const Center(child: CircularProgressIndicator());
                    final docs = bs.data!.docs;
                    if (docs.isEmpty) return const Center(child: Text('Kitap yok.'));
                    return UserBooksTable(
                      books: [for (final d in docs) MapEntry(d.id, d.data())],
                      busy: _busy,
                      onDelete: _deleteBook,
                    );
                  },
                ),
              ),
            ]);
          },
        ),
      ),
    );
  }
}

/// Kullanıcının kitap tablosu (2026-11-28 düzeltme). Silme düğmesi İLK sütundadır: sekiz sütunlu tablo pencereden
/// (en fazla 960 px) geniş olduğundan son sütundaki düğme yatay kaydırma gerektiriyor ve görünmüyordu.
/// 2026-12-05: kullanılabilir genişlik [cardsBelow] altındaysa (telefon, dar tablet) aynı bilgiler ve aynı silme
/// işlemi kitap kartlarıyla gösterilir (yatay kaydırma yok).
class UserBooksTable extends StatelessWidget {
  final List<MapEntry<String, Map<String, dynamic>>> books;
  final Set<String> busy;
  final void Function(String bookId, Map<String, dynamic> book) onDelete;
  static const double cardsBelow = 760;
  const UserBooksTable({super.key, required this.books, required this.busy, required this.onDelete});

  static bool _canDelete(Map<String, dynamic> b) =>
      !(b['deleted'] == true || (b['status'] != null && b['status'] != 'approved'));

  Widget _cards(BuildContext context) => Scrollbar(
        child: ListView(
          key: const Key('user-books-cards'),
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          children: [
            for (final MapEntry(key: id, value: b) in books)
              Card(
                key: Key('user-book-card-$id'),
                margin: const EdgeInsets.only(bottom: 8),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text('${b['title'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                    Text(authorLabel(b['author']), style: const TextStyle(color: C.text2)),
                    const SizedBox(height: 8),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      StatPill(label: 'Sayfa', value: '${b['pages'] ?? 0}'),
                      StatPill(label: 'Okunan sayfa', value: b['deleted'] == true ? '—' : '${b['pages'] ?? 0}'),
                      StatPill(label: 'Durum', value: bookStatusLabel(b)),
                      StatPill(label: 'XP', value: bookXpLabel(b)),
                      StatPill(label: 'Eklenme', value: fmtTs(b['createdAt'])),
                    ]),
                    if ('${b['review'] ?? ''}'.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text('Değerlendirme: ${b['review']}', maxLines: 3, overflow: TextOverflow.ellipsis),
                    ],
                    if (_canDelete(b)) ...[
                      const SizedBox(height: 10),
                      ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: minTouchTarget),
                        child: OutlinedButton.icon(
                          key: Key('delete-book-$id'),
                          style: OutlinedButton.styleFrom(foregroundColor: C.danger),
                          onPressed: busy.contains(id) ? null : () => onDelete(id, b),
                          icon: const Icon(Icons.delete_outline),
                          label: const Text('Kitabı sil'),
                        ),
                      ),
                    ],
                  ]),
                ),
              ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) => c.maxWidth < cardsBelow ? _cards(context) : _table(context));
  }

  Widget _table(BuildContext context) {
    return Scrollbar(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(columnSpacing: 28, columns: const [
            DataColumn(label: Text('İşlem')),
            DataColumn(label: Text('Kitap')),
            DataColumn(label: Text('Yazar')),
            DataColumn(label: Text('Sayfa'), numeric: true),
            DataColumn(label: Text('Okunan sayfa'), numeric: true),
            DataColumn(label: Text('Durum')),
            DataColumn(label: Text('XP')),
            DataColumn(label: Text('Eklenme')),
          ], rows: [
            for (final MapEntry(key: id, value: b) in books)
              DataRow(cells: [
                // Silme yalnızca ONAYLI kitaplarda (bekleyenler Kitap Onayları'ndan değerlendirilir, 2026-11-28).
                DataCell(!_canDelete(b)
                    ? const SizedBox()
                    : IconButton(
                        key: Key('delete-book-$id'),
                        tooltip: 'Kitabı sil',
                        icon: const Icon(Icons.delete_outline, color: C.danger),
                        onPressed: busy.contains(id) ? null : () => onDelete(id, b),
                      )),
                DataCell(ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 240),
                    child: Tooltip(
                      message: '${b['review'] ?? ''}',
                      child: Text('${b['title'] ?? ''}', overflow: TextOverflow.ellipsis),
                    ))),
                DataCell(Text(authorLabel(b['author']))),
                DataCell(Text('${b['pages'] ?? 0}')),
                DataCell(Text(b['deleted'] == true ? '—' : '${b['pages'] ?? 0}')),
                DataCell(Text(bookStatusLabel(b))),
                DataCell(Text(bookXpLabel(b))),
                DataCell(Text(fmtTs(b['createdAt']))),
              ]),
          ]),
        ),
      ),
    );
  }
}
