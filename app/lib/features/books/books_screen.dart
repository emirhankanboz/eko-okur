import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api.dart';
import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../services/repo.dart';
import '../../services/session.dart';
import 'add_book_screen.dart';
import '../../core/l10n.dart';

/// Kitaplar sekmesinde gösterilecek güncel istatistik.
/// Liste tamamsa (sorgu sınırına ulaşılmadıysa) doğrudan görünen aktif kitaplardan hesaplanır;
/// aksi hâlde sunucudaki `bookStats` kullanılır. Silinen kitaplar hiçbir zaman sayılmaz.
BookStatsView resolveBookStats({
  required List<Map<String, dynamic>> loadedBooks,
  required bool listComplete,
  BookStatsView? server,
}) {
  final local = BookStatsView.fromBooks(loadedBooks, minPages: XpRules.eligibleMinPages);
  if (listComplete || server == null) return local;
  return server;
}

class BooksScreen extends StatelessWidget {
  const BooksScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppSession>();
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.booksTitle)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AddBookScreen())),
        icon: const Icon(Icons.add_rounded),
        label: Text(l10n.booksFinishedBook, style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: StreamBuilder(
        stream: Repo.books(s.uid!),
        builder: (context, snap) {
          if (snap.hasError) return ErrorText(snap.error!);
          if (!snap.hasData) return const LoadingView();
          final all = snap.data!.docs;
          // Silinen (soft delete) kitaplar listede gösterilmez ve istatistiğe girmez.
          final docs = all.where((d) => d.data()['deleted'] != true).toList();
          final stats = resolveBookStats(
            loadedBooks: all.map((d) => d.data()).toList(),
            listComplete: all.length < Repo.booksLimit,
            server: s.bookStats,
          );
          return ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 100), children: [
            BookStatsRow(stats: stats, badgeProgress: (s.counters['eligibleBooks'] as num?)?.toInt() ?? 0),
            const SizedBox(height: 12),
            EkoCard(
              color: AppColors.surfaceAlt,
              borderColor: Colors.transparent,
              padding: const EdgeInsets.all(14),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.info_outline_rounded, size: 18, color: AppColors.info),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    l10n.booksXpInfo(XpRules.eligibleMinPages),
                    style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                  ),
                ),
              ]),
            ),
            // Onay/ret sonuçları + T-4 yönetici silme bildirimleri (silinen kitap listede yok ama bildirimi görülene kadar kalır).
            BookDecisionsCard(decisions: [
              for (final d in all)
                if (d.data()['decisionSeen'] == false &&
                    (d.data()['deleted'] != true || d.data()['adminDeletion'] is Map))
                  MapEntry(d.id, d.data()),
            ]),
            SectionTitle(l10n.booksLibrarySection, subtitle: docs.isEmpty ? null : l10n.booksCount(docs.length)),
            if (docs.isEmpty)
              EmptyState(
                icon: Icons.auto_stories_outlined,
                title: l10n.booksEmptyTitle,
                subtitle: l10n.booksEmptySubtitle,
                action: FilledButton.icon(
                  style: FilledButton.styleFrom(minimumSize: const Size(200, 48)),
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AddBookScreen())),
                  icon: const Icon(Icons.add_rounded),
                  label: Text(l10n.booksAddFirst),
                ),
              ),
            for (final d in docs) BookTile(key: ValueKey(d.id), id: d.id, data: d.data()),
          ]);
        },
      ),
    );
  }
}

/// "Toplam kitap" (aktif) · "Uygun kitap" (aktif ve ≥30 sayfa) · rozet ilerlemesi (tarihsel).
class BookStatsRow extends StatelessWidget {
  final BookStatsView stats;
  final int badgeProgress;
  const BookStatsRow({super.key, required this.stats, required this.badgeProgress});
  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Row(children: [
      Expanded(
        child: StatTile(
          key: const Key('stat-total-books'),
          label: l10n.booksStatTotal,
          value: '${stats.active}',
          icon: Icons.menu_book_rounded,
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: StatTile(
          key: const Key('stat-eligible-books'),
          label: l10n.booksStatEligible,
          value: '${stats.activeEligible}',
          icon: Icons.verified_rounded,
          color: AppColors.info,
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: StatTile(
          label: l10n.badgeBookwormTitle,
          value: '${badgeProgress.clamp(0, 10)}/10',
          icon: Icons.military_tech_rounded,
          color: AppColors.gold,
        ),
      ),
    ]);
  }
}

enum _BookAction { edit, delete, cancel, resubmit, remove }

/// Kitap talebi durumu (2026-11-28). Alanı olmayan eski kitaplar onaylıdır.
String bookStatusOf(Map<String, dynamic> b) {
  final s = b['status'];
  return s == 'pending' || s == 'rejected' || s == 'cancelled' ? s as String : 'approved';
}

/// Onay/ret sonucu kartı: kullanıcı görene kadar Kitaplar sekmesinde bildirim noktası yanar; "Anladım" ile kapanır.
class BookDecisionsCard extends StatefulWidget {
  final List<MapEntry<String, Map<String, dynamic>>> decisions;
  const BookDecisionsCard({super.key, required this.decisions});
  @override
  State<BookDecisionsCard> createState() => _BookDecisionsCardState();
}

class _BookDecisionsCardState extends State<BookDecisionsCard> {
  bool _busy = false;

  Future<void> _dismiss() async {
    setState(() => _busy = true);
    try {
      await Api.call('markBookDecisionsSeen', {
        'bookIds': [for (final e in widget.decisions) e.key]
      });
    } catch (e) {
      if (mounted) showSnack(context, authErrorMessage(e, context.l10n), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    AppColors.watch(context);
    if (widget.decisions.isEmpty) return const SizedBox.shrink();
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: EkoCard(
        key: const Key('book-decisions'),
        color: AppColors.surfaceAlt,
        borderColor: AppColors.primary,
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(l10n.booksDecisionsTitle, style: const TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          for (final MapEntry(key: id, value: b) in widget.decisions)
            if (b['adminDeletion'] is Map)
              AdminDeletionNotice(
                  key: ValueKey('admin-deletion-$id'), title: '${b['title'] ?? ''}', notice: b['adminDeletion'] as Map)
            else
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  bookStatusOf(b) == 'approved'
                      ? l10n.booksDecisionApproved('${b['title'] ?? ''}', (b['xpAwarded'] as num?)?.toInt() ?? 0)
                      : l10n.booksDecisionRejected('${b['title'] ?? ''}', bookRejectReasonText(l10n, b)),
                  style: TextStyle(color: bookStatusOf(b) == 'approved' ? AppColors.text : AppColors.danger),
                ),
              ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(onPressed: _busy ? null : _dismiss, child: Text(l10n.booksDecisionsDismiss)),
          ),
        ]),
      ),
    );
  }
}

/// T-4 (2026-11-30): yönetici kitap silme bildirimi — kitap adı, kullanıcıya uygun gerekçe, işlem tarihi, XP'nin geri
/// alınıp alınmadığı ve gerçek toplam/harcanabilir düşüş (sunucudaki geri alma planından), itiraz bilgisi.
/// XP geri alınmadıysa açıkça "XP'n değişmedi" yazılır (kullanıcıda XP kaybı izlenimi oluşmaz).
class AdminDeletionNotice extends StatelessWidget {
  final String title;
  final Map notice;
  const AdminDeletionNotice({super.key, required this.title, required this.notice});

  static DateTime? _date(Object? v) {
    if (v is Timestamp) return v.toDate();
    if (v is DateTime) return v;
    return null;
  }

  @override
  Widget build(BuildContext context) {
    AppColors.watch(context);
    final l10n = context.l10n;
    int n(Object? v) => (v as num?)?.toInt() ?? 0;
    final at = _date(notice['at']);
    final total = n(notice['revokedTotal']);
    final revoked = notice['xpRevoked'] == true && total > 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(
          at == null
              ? l10n.booksAdminDeletedNoDate(title)
              : l10n.booksAdminDeleted(title, fmtDay(context, at.toLocal())),
          style: TextStyle(color: AppColors.danger, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 2),
        Text(l10n.booksAdminDeletedReason('${notice['reason'] ?? ''}'), style: TextStyle(color: AppColors.text)),
        Text(
          revoked ? l10n.booksAdminDeletedXp(total, n(notice['recovered'])) : l10n.booksAdminDeletedNoXp,
          key: const Key('admin-deletion-xp'),
          style: TextStyle(color: AppColors.text),
        ),
        Text(l10n.booksAdminDeletedAppeal, style: TextStyle(color: AppColors.textSecondary, fontSize: 12.5)),
      ]),
    );
  }
}

class BookTile extends StatelessWidget {
  final String id;
  final Map<String, dynamic> data;
  const BookTile({super.key, required this.id, required this.data});

  void _edit(BuildContext context) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => AddBookScreen(bookId: id, initial: data)));
  }

  /// Onaylı kitabı silme (2026-11-28): kazanılan XP geri alınır. Önce SUNUCUDAN geri alınacak miktar ve bakiye alınır;
  /// bakiye yetmezse kitap silinmez ve bakiye / gerekli / eksik XP gösterilir. XP kazandırmamış kitap doğrudan silinir.
  Future<void> _delete(BuildContext context) async {
    final l10n = context.l10n;
    final title = '${data['title'] ?? ''}';
    Map<String, dynamic> p;
    try {
      p = await Api.call('previewDeleteBook', {'bookId': id});
    } catch (e) {
      if (context.mounted) showSnack(context, authErrorMessage(e, l10n), error: true);
      return;
    }
    if (!context.mounted) return;
    int n(Object? v) => (v as num?)?.toInt() ?? 0;
    final earned = n(p['earned']);
    final balance = n(p['spendableXp']);
    if (n(p['missing']) > 0) return _blocked(context, balance, earned, n(p['missing']));
    final ok = await confirmDialog(
      context,
      l10n.booksDeleteTitle,
      earned > 0 ? l10n.booksDeleteBodyXp(title, earned, balance) : l10n.booksDeleteBodyNoXp(title),
      confirm: l10n.commonDelete,
      danger: true,
    );
    if (!ok || !context.mounted) return;
    try {
      final r = await Api.call('deleteBook', {'bookId': id});
      final revoked = n((r['xpRevoke'] as Map?)?['revokedTotal']);
      if (context.mounted) showSnack(context, revoked > 0 ? l10n.booksDeletedXp(revoked) : l10n.booksDeleted);
    } catch (e) {
      if (!context.mounted) return;
      // Önizleme ile silme arasında bakiye değiştiyse (ör. ödül alındı) sunucu silmeyi reddeder: aynı bilgi gösterilir.
      if (e is AppException && e.reason == 'bookDeleteInsufficientXp') {
        return _blocked(context, n(e.details?['balance']), n(e.details?['required']), n(e.details?['missing']));
      }
      showSnack(context, authErrorMessage(e, l10n), error: true);
    }
  }

  Future<void> _blocked(BuildContext context, int balance, int required, int missing) {
    final l10n = context.l10n;
    return showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l10n.booksDeleteBlockedTitle),
        content: Text(l10n.booksDeleteBlockedBody(balance, required, missing), key: const Key('book-delete-blocked')),
        actions: [FilledButton(onPressed: () => Navigator.pop(c), child: Text(l10n.commonOk))],
      ),
    );
  }

  /// Bekleyen talebi ücretsiz iptal eder.
  Future<void> _cancel(BuildContext context) async {
    final l10n = context.l10n;
    final ok = await confirmDialog(context, l10n.booksCancelAction, l10n.booksCancelBody('${data['title'] ?? ''}'),
        confirm: l10n.booksCancelAction, danger: true);
    if (!ok || !context.mounted) return;
    try {
      await Api.call('cancelBookSubmission', {'bookId': id});
      if (context.mounted) showSnack(context, l10n.booksCancelled);
    } catch (e) {
      if (context.mounted) showSnack(context, authErrorMessage(e, l10n), error: true);
    }
  }

  /// Reddedilen / iptal edilen talebi listeden kaldırır (XP etkisi yok).
  Future<void> _remove(BuildContext context) async {
    final l10n = context.l10n;
    try {
      await Api.call('deleteBook', {'bookId': id});
      if (context.mounted) showSnack(context, l10n.booksRemoved);
    } catch (e) {
      if (context.mounted) showSnack(context, authErrorMessage(e, l10n), error: true);
    }
  }

  /// Reddedilen / iptal edilen talebi düzeltip YENİ talep olarak gönderir (form dolu açılır).
  void _resubmit(BuildContext context) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => AddBookScreen(initial: data)));
  }

  void _onAction(BuildContext context, _BookAction a) => switch (a) {
        _BookAction.edit => _edit(context),
        _BookAction.delete => _delete(context),
        _BookAction.cancel => _cancel(context),
        _BookAction.resubmit => _resubmit(context),
        _BookAction.remove => _remove(context),
      };

  void _details(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(data['title'] ?? '', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 2),
            Text(context.l10n.booksAuthorPages('${data['author']}', (data['pages'] as num?)?.toInt() ?? 0),
                style: TextStyle(color: AppColors.textSecondary)),
            if (bookStatusOf(data) == 'rejected' && bookRejectReasonText(context.l10n, data).isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(context.l10n.booksRejectReason(bookRejectReasonText(context.l10n, data)),
                  key: const Key('book-reject-reason'), style: TextStyle(color: AppColors.danger)),
            ],
            const SizedBox(height: 16),
            Flexible(child: SingleChildScrollView(child: Text(data['review'] ?? ''))),
            const SizedBox(height: 16),
            if (bookStatusOf(data) != 'pending')
              Row(children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      bookStatusOf(data) == 'approved' ? _edit(context) : _resubmit(context);
                    },
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    label: Text(
                        bookStatusOf(data) == 'approved' ? context.l10n.commonEdit : context.l10n.booksResubmitAction),
                  ),
                ),
              ]),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final xp = (data['xpAwarded'] as num?)?.toInt() ?? 0;
    final date = tsToDate(data['createdAt']);
    final pages = (data['pages'] as num?)?.toInt() ?? 0;
    final status = bookStatusOf(data);
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: EkoCard(
        padding: const EdgeInsets.fromLTRB(14, 14, 4, 14),
        onTap: () => _details(context),
        child: Row(children: [
          Container(
            width: 44,
            height: 58,
            decoration: BoxDecoration(
              color: AppColors.primarySoft,
              borderRadius: BorderRadius.circular(8),
              border: Border(left: BorderSide(color: AppColors.primary, width: 4)),
            ),
            child: Icon(Icons.auto_stories_rounded, color: AppColors.accent, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(data['title'] ?? '',
                  style: const TextStyle(fontWeight: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis),
              Text(l10n.booksAuthorPages('${data['author']}', pages),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
              if (date != null)
                Text(fmtDate(context, date), style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
              if (status != 'approved')
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: StatusPill(
                    key: Key('book-status-$id'),
                    label: switch (status) {
                      'pending' => l10n.booksStatusPending,
                      'rejected' => l10n.booksStatusRejected,
                      _ => l10n.booksStatusCancelled,
                    },
                    color: switch (status) {
                      'pending' => AppColors.warning,
                      'rejected' => AppColors.danger,
                      _ => AppColors.textMuted,
                    },
                  ),
                )
              else if (data['duplicate'] == true)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: StatusPill(label: l10n.booksDuplicatePill, color: AppColors.warning),
                ),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            if (status == 'approved')
              Text(xp > 0 ? '+$xp XP' : '0 XP',
                  style: TextStyle(fontWeight: FontWeight.w800, color: xp > 0 ? AppColors.gold : AppColors.textMuted))
            else if (status == 'pending')
              Text(l10n.booksPendingXp, style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
          ]),
          PopupMenuButton<_BookAction>(
            key: Key('book-menu-$id'),
            tooltip: l10n.booksActionsTooltip,
            icon: Icon(Icons.more_vert_rounded, color: AppColors.textSecondary),
            onSelected: (a) => _onAction(context, a),
            itemBuilder: (_) => [
              for (final (a, icon, label, danger) in switch (status) {
                'approved' => [
                    (_BookAction.edit, Icons.edit_outlined, l10n.commonEdit, false),
                    (_BookAction.delete, Icons.delete_outline_rounded, l10n.commonDelete, true),
                  ],
                'pending' => [(_BookAction.cancel, Icons.cancel_outlined, l10n.booksCancelAction, true)],
                _ => [
                    (_BookAction.resubmit, Icons.edit_outlined, l10n.booksResubmitAction, false),
                    (_BookAction.remove, Icons.delete_outline_rounded, l10n.booksRemoveAction, true),
                  ],
              })
                PopupMenuItem(
                  value: a,
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(icon, color: danger ? AppColors.danger : AppColors.accent),
                    title: Text(label, style: danger ? TextStyle(color: AppColors.danger) : null),
                  ),
                ),
            ],
          ),
        ]),
      ),
    );
  }
}

/// Ret gerekçesi (2026-12-03): yöneticinin yazdığı açıklama varsa o; yoksa seçilen yapılandırılmış kategorinin bu dildeki adı
/// (`rejectReasonCode`); ikisi de yoksa boş. Mevcut retler (yalnızca açıklama) aynen gösterilir.
String bookRejectReasonText(AppLocalizations l, Map<String, dynamic> data) {
  final text = '${data['rejectReason'] ?? ''}'.trim();
  if (text.isNotEmpty) return text;
  return switch (data['rejectReasonCode']) {
    'fakeRecord' => l.bookRejectCodeFakeRecord,
    'duplicateRecord' => l.bookRejectCodeDuplicateRecord,
    'invalidInfo' => l.bookRejectCodeInvalidInfo,
    'inappropriateContent' => l.bookRejectCodeInappropriateContent,
    'other' => l.bookRejectCodeOther,
    _ => '',
  };
}
