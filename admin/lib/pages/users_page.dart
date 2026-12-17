import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../access_reason.dart';
import '../core.dart';
import '../responsive.dart';
import 'admin_role_dialog.dart';
import 'user_details.dart';

typedef UsersListFn = Future<Map<String, dynamic>> Function(String? cursor);
typedef SetRoleFn = Future<void> Function(String uid, bool admin);

Future<Map<String, dynamic>> _defaultUsersList(String? cursor) =>
    AdminApi.call('adminListUsers', {'pageSize': 25, if (cursor != null) 'startAfterId': cursor});

Future<void> _defaultSetRole(String uid, bool admin) => AdminApi.call('adminSetRole', {'uid': uid, 'admin': admin});

/// Kullanıcılar. Bilgisayarda önceki tablo; tablet ve telefonda (tablo sığmadığı için) kullanıcı kartları — aynı
/// veriler ve işlemler. Sayfalama ve sunucu çağrıları değişmedi (testte [list]/[setRole] yerine sahte verilebilir).
/// Kullanıcı tablosunun kart düzenine geçmeden gösterildiği en küçük içerik genişliği (bilgisayar penceresi ≈1224 px).
const double usersTableMinWidth = 1100;

class UsersPage extends StatefulWidget {
  final UsersListFn list;
  final SetRoleFn setRole;
  const UsersPage({super.key, this.list = _defaultUsersList, this.setRole = _defaultSetRole});
  @override
  State<UsersPage> createState() => _UsersPageState();
}

class _UsersPageState extends State<UsersPage> {
  final List<Map<String, dynamic>> _users = [];
  String? _cursor;
  bool _loading = false;
  bool _end = false;

  /// Yetki işlemi süren kullanıcılar (aynı kullanıcı için ikinci işlem başlatılamaz).
  final Set<String> _roleBusy = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool reset = false}) async {
    if (_loading) return;
    setState(() => _loading = true);
    try {
      if (reset) {
        _users.clear();
        _cursor = null;
        _end = false;
      }
      final r = await widget.list(_cursor);
      final list = List<Map<String, dynamic>>.from(r['users'] as List);
      if (!mounted) return;
      setState(() {
        _users.addAll(list);
        _cursor = r['nextCursor'] as String?;
        _end = _cursor == null;
      });
    } catch (e) {
      if (mounted) snack(context, '$e', error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _showEmail(Map<String, dynamic> u) async {
    final reason = TextEditingController(text: 'Ödül teslimatı');
    String? reasonError;
    String? reasonCode = 'rewardDelivery';
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setD) => AlertDialog(
          title: const Text('E-posta erişimi'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('Bu erişim gerekçesiyle birlikte denetim kaydına yazılır.'),
            const SizedBox(height: 12),
            ReasonCodeField(action: 'view_email', value: reasonCode, onChanged: (v) => setD(() => reasonCode = v)),
            TextField(
              controller: reason,
              maxLength: accessReasonMax,
              decoration: InputDecoration(
                labelText: 'Gerekçe',
                helperText: accessReasonWarning,
                helperMaxLines: 3,
                errorText: reasonError,
              ),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
            FilledButton(
              onPressed: () {
                final err = accessReasonError(reason.text);
                if (err != null) return setD(() => reasonError = err);
                Navigator.pop(c, true);
              },
              child: const Text('Göster'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    try {
      final r = await AdminApi.call('adminGetUserEmail',
          {'uid': u['uid'], 'reason': reason.text.trim(), if (reasonCode != null) 'reasonCode': reasonCode});
      if (!mounted) return;
      showDialog(
        context: context,
        builder: (c) => AlertDialog(
          title: Text('@${u['username']}'),
          content: SelectableText('${r['email']}\nDoğrulanmış: ${r['emailVerified'] == true ? 'Evet' : 'Hayır'}'),
          actions: [
            TextButton(
              onPressed: () => Clipboard.setData(ClipboardData(text: '${r['email']}')),
              child: const Text('Kopyala'),
            ),
            FilledButton(onPressed: () => Navigator.pop(c), child: const Text('Kapat')),
          ],
        ),
      );
    } catch (e) {
      if (mounted) snack(context, '$e', error: true);
    }
  }

  /// 2026-12-05: yetki değişikliği artık AÇIK ONAY ister. `adminSetRole` yalnızca onay penceresinde "Yönetici yap" /
  /// "Yetkiyi kaldır" düğmesine basılınca çağrılır; Vazgeç → hiçbir çağrı yapılmaz. Hata pencerede gösterilir.
  Future<void> _setAdmin(Map<String, dynamic> u, bool admin) async {
    final uid = '${u['uid']}';
    if (_roleBusy.contains(uid)) return;
    setState(() => _roleBusy.add(uid));
    try {
      final done =
          await showAdminRoleConfirm(context, user: u, grant: admin, onConfirm: () => widget.setRole(uid, admin));
      if (done == true && mounted) snack(context, admin ? 'Yönetici yetkisi verildi' : 'Yönetici yetkisi kaldırıldı');
    } finally {
      if (mounted) setState(() => _roleBusy.remove(uid));
    }
  }

  /// Telefon/tablet: yetki seçenekleri alttan açılan listede (48 px+ satırlar); seçimden sonra yine onay penceresi.
  Future<void> _roleSheet(Map<String, dynamic> u) async {
    final v = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: Text('Yetki: ${u['displayName'] ?? ''} (@${u['username'] ?? ''})',
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          ),
          ListTile(
            key: const Key('role-sheet-grant'),
            minTileHeight: 56,
            leading: const Icon(Icons.admin_panel_settings_outlined),
            title: const Text('Yönetici yap'),
            onTap: () => Navigator.pop(c, true),
          ),
          ListTile(
            key: const Key('role-sheet-revoke'),
            minTileHeight: 56,
            leading: const Icon(Icons.remove_moderator_outlined, color: C.danger),
            title: const Text('Yöneticiliği kaldır', style: TextStyle(color: C.danger)),
            onTap: () => Navigator.pop(c, false),
          ),
          const SizedBox(height: 8),
        ]),
      ),
    );
    if (v != null && mounted) await _setAdmin(u, v);
  }

  String _books(Map<String, dynamic> u) =>
      '${(u['bookStats'] as Map?)?['active'] ?? (u['counters'] as Map?)?['books'] ?? 0}'
      ' / ${(u['counters'] as Map?)?['books'] ?? 0}';

  Widget _userCard(Map<String, dynamic> u) {
    final uid = '${u['uid']}';
    final busy = _roleBusy.contains(uid);
    return Card(
      key: Key('user-card-$uid'),
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${u['displayName'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          Text('@${u['username'] ?? ''}', style: const TextStyle(color: C.text2)),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            StatPill(label: 'Toplam XP', value: numFmt.format(u['totalXp'] ?? 0)),
            StatPill(label: 'Harcanabilir', value: numFmt.format(u['spendableXp'] ?? 0)),
            StatPill(label: 'Kitap (aktif / eklenen)', value: _books(u)),
            StatPill(label: 'Faaliyet', value: '${(u['counters'] as Map?)?['ecoActivities'] ?? 0}'),
            StatPill(label: 'Doğru cevap', value: '${(u['counters'] as Map?)?['correctAnswers'] ?? 0}'),
            StatPill(label: 'Rozet', value: '${(u['badges'] as List?)?.length ?? 0}'),
            StatPill(label: 'Kayıt', value: fmtTs(u['createdAt'])),
          ]),
          const SizedBox(height: 12),
          ActionGroup(stackBelow: 440, children: [
            OutlinedButton.icon(
              key: Key('user-details-$uid'),
              onPressed: () => showUserDetails(context, uid),
              icon: const Icon(Icons.manage_search_outlined),
              label: const Text('Ayrıntı ve hesap işlemleri'),
            ),
            OutlinedButton.icon(
              key: Key('user-email-$uid'),
              onPressed: () => _showEmail(u),
              icon: const Icon(Icons.mail_outline),
              label: const Text('E-postayı göster'),
            ),
            OutlinedButton.icon(
              key: Key('user-role-$uid'),
              onPressed: busy ? null : () => _roleSheet(u),
              icon: const Icon(Icons.admin_panel_settings_outlined),
              label: const Text('Yetki'),
            ),
          ]),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pad = pagePadding(context);
    return AdminPage(
      title: 'Kullanıcılar',
      actions: [IconButton(tooltip: 'Yenile', onPressed: () => _load(reset: true), icon: const Icon(Icons.refresh))],
      // Tablo yalnızca bilgisayarda VE kullanılabilir içerik genişliği tabloya yetiyorsa (ör. 1440); 1024 gibi
      // dar bilgisayar pencerelerinde işlem sütunu görünmez kalacağından kartlara geçilir.
      body: LayoutBuilder(builder: (context, box) {
        final cards = !screenClassOf(context).isExpanded || box.maxWidth < usersTableMinWidth;
        return ListView(padding: EdgeInsets.all(pad), children: [
          if (cards)
            for (final u in _users) _userCard(u)
          else
            Card(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(columns: const [
                  DataColumn(label: Text('Kullanıcı')),
                  DataColumn(label: Text('Toplam XP'), numeric: true),
                  DataColumn(label: Text('Harcanabilir'), numeric: true),
                  DataColumn(label: Text('Kitap (aktif / eklenen)'), numeric: true),
                  DataColumn(label: Text('Faaliyet'), numeric: true),
                  DataColumn(label: Text('Doğru cevap'), numeric: true),
                  DataColumn(label: Text('Rozet'), numeric: true),
                  DataColumn(label: Text('Kayıt')),
                  DataColumn(label: Text('İşlem')),
                ], rows: [
                  for (final u in _users)
                    DataRow(cells: [
                      DataCell(Text('${u['displayName']}\n@${u['username']}')),
                      DataCell(Text(numFmt.format(u['totalXp'] ?? 0))),
                      DataCell(Text(numFmt.format(u['spendableXp'] ?? 0))),
                      // Aktif (silinmemiş) kitap / toplam eklenen
                      DataCell(Text('${(u['bookStats'] as Map?)?['active'] ?? (u['counters'] as Map?)?['books'] ?? 0}'
                          ' / ${(u['counters'] as Map?)?['books'] ?? 0}')),
                      DataCell(Text('${(u['counters'] as Map?)?['ecoActivities'] ?? 0}')),
                      DataCell(Text('${(u['counters'] as Map?)?['correctAnswers'] ?? 0}')),
                      DataCell(Text('${(u['badges'] as List?)?.length ?? 0}')),
                      DataCell(Text(fmtTs(u['createdAt']))),
                      DataCell(Row(children: [
                        IconButton(
                            tooltip: 'Ayrıntı: kitaplar ve hesap işlemleri',
                            icon: const Icon(Icons.manage_search_outlined),
                            onPressed: () => showUserDetails(context, '${u['uid']}')),
                        IconButton(
                            tooltip: 'E-postayı göster',
                            icon: const Icon(Icons.mail_outline),
                            onPressed: () => _showEmail(u)),
                        PopupMenuButton<bool>(
                          key: Key('user-role-${u['uid']}'),
                          enabled: !_roleBusy.contains('${u['uid']}'),
                          tooltip: 'Yetki',
                          icon: const Icon(Icons.admin_panel_settings_outlined),
                          onSelected: (v) => _setAdmin(u, v),
                          itemBuilder: (_) => const [
                            PopupMenuItem(value: true, child: Text('Yönetici yap')),
                            PopupMenuItem(value: false, child: Text('Yöneticiliği kaldır')),
                          ],
                        ),
                      ])),
                    ]),
                ]),
              ),
            ),
          const SizedBox(height: 12),
          if (_loading) const Center(child: CircularProgressIndicator()),
          if (!_loading && !_end)
            Center(
              child: OutlinedButton(
                  key: const Key('users-load-more'), onPressed: _load, child: const Text('Daha fazla yükle')),
            ),
        ]);
      }),
    );
  }
}
