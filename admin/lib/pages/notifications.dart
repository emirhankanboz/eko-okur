import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../core.dart';
import 'claims_page.dart';

/// Yönetici Bildirim Merkezi (DECISIONS.md D-22).
/// - Bildirimler `adminNotifications` koleksiyonundan gerçek zamanlı okunur (yalnızca yöneticiler; kurallarla).
/// - Okundu bilgisi yönetici bazındadır (`readBy.{uid}`) ve yalnızca `adminMarkNotifications` ile yazılır.
/// - E-posta / SMTP / push kullanılmaz; panel açıldığında bekleyen bildirimler görünür.
class AdminNotifications {
  static Stream<QuerySnapshot<Map<String, dynamic>>> stream() => FirebaseFirestore.instance
      .collection('adminNotifications')
      .orderBy('createdAt', descending: true)
      .limit(100)
      .snapshots();

  static String? get myUid => FirebaseAuth.instance.currentUser?.uid;

  static bool isUnread(Map<String, dynamic> n, String? uid) {
    final readBy = n['readBy'];
    return uid != null && !(readBy is Map && readBy.containsKey(uid));
  }

  static Future<void> mark(List<String> ids, bool read) =>
      AdminApi.call('adminMarkNotifications', {'ids': ids, 'read': read});

  static Future<void> markAll() => AdminApi.call('adminMarkNotifications', {'all': true, 'read': true});
}

/// Sağ üstteki zil: okunmamış sayısı rozetiyle. Yeni bildirim gelince kısa bir uyarı gösterir.
class NotificationBell extends StatefulWidget {
  final VoidCallback onOpen;
  const NotificationBell({super.key, required this.onOpen});
  @override
  State<NotificationBell> createState() => _NotificationBellState();
}

class _NotificationBellState extends State<NotificationBell> {
  Set<String>? _known;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder(
      stream: AdminNotifications.stream(),
      builder: (context, s) {
        final uid = AdminNotifications.myUid;
        final docs = s.data?.docs ?? const [];
        final unread = docs.where((d) => AdminNotifications.isUnread(d.data(), uid)).length;
        if (s.hasData) {
          final ids = docs.map((d) => d.id).toSet();
          final fresh = _known == null ? <String>{} : ids.difference(_known!);
          _known = ids;
          if (fresh.isNotEmpty) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                content: Text(fresh.length == 1 ? 'Yeni ödül siparişi geldi' : '${fresh.length} yeni ödül siparişi geldi'),
                action: SnackBarAction(label: 'Göster', onPressed: widget.onOpen),
              ));
            });
          }
        }
        return Tooltip(
          message: unread > 0 ? '$unread okunmamış bildirim' : 'Bildirimler',
          child: IconButton(
            onPressed: widget.onOpen,
            icon: Badge(
              isLabelVisible: unread > 0,
              backgroundColor: C.danger,
              label: Text(unread > 99 ? '99+' : '$unread'),
              child: Icon(unread > 0 ? Icons.notifications_active_rounded : Icons.notifications_none_rounded, size: 26),
            ),
          ),
        );
      },
    );
  }
}

/// Bildirim merkezi paneli (sağdan açılan çekmece).
class NotificationCenterPanel extends StatefulWidget {
  const NotificationCenterPanel({super.key});
  @override
  State<NotificationCenterPanel> createState() => _NotificationCenterPanelState();
}

class _NotificationCenterPanelState extends State<NotificationCenterPanel> {
  bool _onlyUnread = false;

  Future<void> _run(Future<void> Function() f) async {
    try {
      await f();
    } catch (e) {
      if (mounted) snack(context, '$e', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = AdminNotifications.myUid;
    // Telefonda panel ekran genişliğinde; "Tümünü okundu yap" yer kalmayınca yalnızca ikon (ipucu metniyle).
    final screenW = MediaQuery.sizeOf(context).width;
    final narrow = screenW < 400;
    return Drawer(
      width: screenW < 440 ? screenW : 440,
      child: SafeArea(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 8, 8),
            child: Row(children: [
              const Expanded(
                child: Text('Bildirimler', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.4)),
              ),
              if (narrow)
                IconButton(
                  key: const Key('notif-mark-all'),
                  tooltip: 'Tümünü okundu yap',
                  onPressed: () => _run(AdminNotifications.markAll),
                  icon: const Icon(Icons.done_all_rounded),
                )
              else
                TextButton.icon(
                  key: const Key('notif-mark-all'),
                  onPressed: () => _run(AdminNotifications.markAll),
                  icon: const Icon(Icons.done_all_rounded, size: 18),
                  label: const Text('Tümünü okundu yap'),
                ),
              IconButton(tooltip: 'Kapat', onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded)),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Tümü')),
                ButtonSegment(value: true, label: Text('Okunmamış')),
              ],
              selected: {_onlyUnread},
              onSelectionChanged: (v) => setState(() => _onlyUnread = v.first),
            ),
          ),
          const SizedBox(height: 8),
          const Divider(height: 1),
          Expanded(
            child: StreamBuilder(
              stream: AdminNotifications.stream(),
              builder: (context, s) {
                if (s.hasError) return Center(child: Text('${s.error}'));
                if (!s.hasData) return const Center(child: CircularProgressIndicator());
                final docs = s.data!.docs
                    .where((d) => !_onlyUnread || AdminNotifications.isUnread(d.data(), uid))
                    .toList();
                if (docs.isEmpty) {
                  return Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Container(
                        width: 72,
                        height: 72,
                        decoration: const BoxDecoration(color: C.primarySoft, shape: BoxShape.circle),
                        child: const Icon(Icons.notifications_off_outlined, color: C.accent, size: 32),
                      ),
                      const SizedBox(height: 12),
                      Text(_onlyUnread ? 'Okunmamış bildirim yok' : 'Henüz bildirim yok',
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                    ]),
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  itemCount: docs.length,
                  separatorBuilder: (_, __) => const Divider(height: 1, indent: 72),
                  itemBuilder: (context, i) {
                    final d = docs[i];
                    final n = d.data();
                    final unread = AdminNotifications.isUnread(n, uid);
                    return NotificationTile(
                      data: n,
                      unread: unread,
                      onOpen: () async {
                        if (unread) _run(() => AdminNotifications.mark([d.id], true));
                        final claimId = n['claimId'] as String? ?? d.id;
                        final nav = Navigator.of(context);
                        nav.pop();
                        await nav.push(MaterialPageRoute(builder: (_) => ClaimDetailPage(claimId: claimId)));
                      },
                      onToggleRead: () => _run(() => AdminNotifications.mark([d.id], unread)),
                    );
                  },
                );
              },
            ),
          ),
        ]),
      ),
    );
  }
}

class NotificationTile extends StatelessWidget {
  final Map<String, dynamic> data;
  final bool unread;
  final VoidCallback onOpen;
  final VoidCallback onToggleRead;
  const NotificationTile({
    super.key,
    required this.data,
    required this.unread,
    required this.onOpen,
    required this.onToggleRead,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: unread ? C.primarySoft.withValues(alpha: 0.45) : Colors.transparent,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Stack(clipBehavior: Clip.none, children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(color: C.goldSoft, borderRadius: BorderRadius.circular(12)),
                child: const Icon(Icons.shopping_bag_outlined, color: C.gold),
              ),
              if (unread)
                Positioned(
                  right: -2,
                  top: -2,
                  child: Container(
                    width: 11,
                    height: 11,
                    decoration: BoxDecoration(color: C.danger, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)),
                  ),
                ),
            ]),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(data['title'] as String? ?? 'Yeni ödül talebi',
                    style: TextStyle(fontWeight: unread ? FontWeight.w800 : FontWeight.w600)),
                const SizedBox(height: 2),
                Text('@${data['username']} · ${data['rewardName']} · ${numFmt.format(data['priceXp'] ?? 0)} XP',
                    style: const TextStyle(color: C.text2, fontSize: 13)),
                const SizedBox(height: 6),
                Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  ClaimStatusChip(data['claimStatus'] as String?),
                  Text(fmtTs(data['createdAt']), style: const TextStyle(color: C.muted, fontSize: 12)),
                ]),
              ]),
            ),
            PopupMenuButton<String>(
              tooltip: 'İşlemler',
              onSelected: (_) => onToggleRead(),
              itemBuilder: (_) => [
                PopupMenuItem(value: 'toggle', child: Text(unread ? 'Okundu işaretle' : 'Okunmadı işaretle')),
              ],
            ),
          ]),
        ),
      ),
    );
  }
}
