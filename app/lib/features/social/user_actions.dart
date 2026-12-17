import 'package:flutter/material.dart';

import '../../core/api.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

/// Başka bir kullanıcı için sade işlem sayfası (2026-11-28; mağaza gereklilikleri): şikâyet et ve engelle.
/// Sıralama, arkadaş listesi, istekler ve arama sonuçlarında kullanıcı satırına dokununca açılır. Asıl kurallar
/// (kendini şikâyet/engelleme, tekrar, günlük sınır, engelin sosyal etkileri) SUNUCUDADIR.
Future<void> showUserActions(
  BuildContext context, {
  required String uid,
  required String username,
  required String displayName,
  String? avatarId,
}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheet) {
      final l10n = sheet.l10n;
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              UserAvatar(name: displayName, avatarId: avatarId, size: 48),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(displayName, style: Theme.of(sheet).textTheme.titleMedium, overflow: TextOverflow.ellipsis),
                  Text('@$username', style: TextStyle(color: AppColors.textSecondary)),
                ]),
              ),
            ]),
            const SizedBox(height: 16),
            ListTile(
              key: const Key('user-action-report'),
              leading: Icon(Icons.flag_outlined, color: AppColors.warning),
              title: Text(l10n.userActionsReport),
              onTap: () {
                Navigator.pop(sheet);
                showReportDialog(context, uid: uid, username: username);
              },
            ),
            ListTile(
              key: const Key('user-action-block'),
              leading: Icon(Icons.block_rounded, color: AppColors.danger),
              title: Text(l10n.userActionsBlock),
              onTap: () {
                Navigator.pop(sheet);
                confirmBlock(context, uid: uid, username: username);
              },
            ),
          ]),
        ),
      );
    },
  );
}

const _reasons = ['inappropriateName', 'harassment', 'cheating', 'other'];

String _reasonLabel(AppLocalizations l, String r) => switch (r) {
      'inappropriateName' => l.reportReasonInappropriateName,
      'harassment' => l.reportReasonHarassment,
      'cheating' => l.reportReasonCheating,
      _ => l.reportReasonOther,
    };

/// Şikâyet penceresi: neden (zorunlu) + isteğe bağlı açıklama (≤300). Çift gönderim kilitli. Metin denetleyicisinin
/// ömrünü pencere widget'ı yönetir (kapanış animasyonu sürerken silinmez).
Future<void> showReportDialog(BuildContext context, {required String uid, required String username}) {
  return showDialog<void>(context: context, builder: (_) => _ReportDialog(outer: context, uid: uid, username: username));
}

class _ReportDialog extends StatefulWidget {
  final BuildContext outer;
  final String uid;
  final String username;
  const _ReportDialog({required this.outer, required this.uid, required this.username});
  @override
  State<_ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends State<_ReportDialog> {
  final _note = TextEditingController();
  var _reason = _reasons.first;
  var _busy = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final l10n = context.l10n;
    final outer = widget.outer;
    setState(() => _busy = true);
    try {
      final r = await Api.call('reportUser', {
        'uid': widget.uid,
        'reason': _reason,
        if (_note.text.trim().isNotEmpty) 'note': _note.text.trim(),
      });
      if (mounted) Navigator.pop(context);
      if (outer.mounted) showSnack(outer, r['status'] == 'alreadyReported' ? l10n.reportAlready : l10n.reportSent);
    } catch (e) {
      if (mounted) setState(() => _busy = false);
      if (outer.mounted) showSnack(outer, authErrorMessage(e, l10n), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(l10n.reportTitle),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('@${widget.username}', style: TextStyle(color: AppColors.textSecondary)),
          const SizedBox(height: 8),
          RadioGroup<String>(
            groupValue: _reason,
            onChanged: (v) => setState(() => _reason = v ?? _reason),
            child: Column(children: [
              for (final r in _reasons)
                RadioListTile<String>(
                  key: Key('report-reason-$r'),
                  value: r,
                  contentPadding: EdgeInsets.zero,
                  title: Text(_reasonLabel(l10n, r)),
                ),
            ]),
          ),
          TextField(
            controller: _note,
            maxLength: 300,
            maxLines: 3,
            minLines: 1,
            decoration: InputDecoration(labelText: l10n.reportNoteLabel),
          ),
          Text(l10n.reportPrivacyNote, style: TextStyle(color: AppColors.textSecondary, fontSize: 12.5)),
        ]),
      ),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: Text(l10n.commonCancel)),
        FilledButton(key: const Key('report-send'), onPressed: _busy ? null : _send, child: Text(l10n.reportSend)),
      ],
    );
  }
}

/// Engelleme onayı + sunucu çağrısı.
Future<void> confirmBlock(BuildContext context, {required String uid, required String username}) async {
  final l10n = context.l10n;
  final ok = await confirmDialog(context, l10n.blockConfirmTitle('@$username'), l10n.blockConfirmBody,
      danger: true, confirm: l10n.userActionsBlock);
  if (!ok || !context.mounted) return;
  try {
    await Api.call('blockUser', {'uid': uid});
    if (context.mounted) showSnack(context, l10n.blockDone('@$username'));
  } catch (e) {
    if (context.mounted) showSnack(context, authErrorMessage(e, l10n), error: true);
  }
}
