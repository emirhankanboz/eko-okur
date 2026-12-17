import 'package:flutter/material.dart';

import '../core.dart';

/// Yönetici yetkisi verme/kaldırma onayı (2026-12-05). `adminSetRole` YALNIZCA bu pencerede "onay" düğmesine
/// basılınca ([onConfirm]) çağrılır. İşlem sürerken düğmeler kilitlidir (çift gönderim yok) ve pencere kapatılamaz;
/// hata olursa pencere açık kalır ve hata gösterilir. Yetki denetimi sunucuda (`adminSetRole` → requireAdmin, kendi
/// yetkisini kaldırma engeli) değişmeden yapılır; bu pencere yalnızca yanlışlıkla dokunmaya karşı ek korumadır.
Future<bool?> showAdminRoleConfirm(
  BuildContext context, {
  required Map<String, dynamic> user,
  required bool grant,
  required Future<void> Function() onConfirm,
}) {
  return showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => AdminRoleConfirmDialog(user: user, grant: grant, onConfirm: onConfirm),
  );
}

class AdminRoleConfirmDialog extends StatefulWidget {
  final Map<String, dynamic> user;
  final bool grant;
  final Future<void> Function() onConfirm;
  const AdminRoleConfirmDialog({super.key, required this.user, required this.grant, required this.onConfirm});

  @override
  State<AdminRoleConfirmDialog> createState() => _AdminRoleConfirmDialogState();
}

class _AdminRoleConfirmDialogState extends State<AdminRoleConfirmDialog> {
  bool _busy = false;
  String? _error;

  Future<void> _confirm() async {
    if (_busy) return; // çift dokunma
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onConfirm();
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _error = '$e'.replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final u = widget.user;
    final name = '${u['displayName'] ?? ''}'.trim();
    final username = '${u['username'] ?? ''}';
    final who = name.isEmpty ? '@$username' : '$name (@$username)';
    final grant = widget.grant;
    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        key: const Key('admin-role-dialog'),
        title: Text(grant ? 'Yönetici yetkisi ver' : 'Yönetici yetkisini kaldır'),
        content: SizedBox(
          width: 460,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                key: const Key('admin-role-user'),
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: grant ? C.warningSoft : C.dangerSoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text('Kullanıcı: $who\nKimlik: ${u['uid'] ?? ''}',
                    style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
              const SizedBox(height: 12),
              Text(
                grant
                    ? '@$username kullanıcısına YÖNETİCİ YETKİSİ VERİLECEK. Bu kişi yönetici paneline girebilir; '
                        'kullanıcı, kitap, ödül ve içerik işlemlerinin tamamını yapabilir. İşlem denetim kaydına yazılır.'
                    : '@$username kullanıcısının YÖNETİCİ YETKİSİ KALDIRILACAK. Açık panel oturumları kapanır ve bu '
                        'kişi artık yönetim işlemi yapamaz. İşlem denetim kaydına yazılır.',
                key: const Key('admin-role-action'),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, key: const Key('admin-role-error'), style: const TextStyle(color: C.danger)),
              ],
            ]),
          ),
        ),
        actions: [
          TextButton(
            key: const Key('admin-role-cancel'),
            onPressed: _busy ? null : () => Navigator.of(context).pop(false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            key: const Key('admin-role-confirm'),
            style: FilledButton.styleFrom(backgroundColor: grant ? C.primary : C.danger),
            onPressed: _busy ? null : _confirm,
            child: _busy
                ? const SizedBox(
                    width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : Text(grant ? 'Yönetici yap' : 'Yetkiyi kaldır'),
          ),
        ],
      ),
    );
  }
}
