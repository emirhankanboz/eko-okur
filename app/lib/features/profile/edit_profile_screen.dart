import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../services/session.dart';
import 'avatar_picker.dart';
import '../../core/constants.dart';
import '../../core/l10n.dart';
import '../../core/l10n_labels.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});
  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _displayName;
  late final TextEditingController _username;
  String _userRole = 'general';
  bool _busy = false;
  late String? _avatarId;
  bool _avatarBusy = false;

  @override
  void initState() {
    super.initState();
    final s = context.read<AppSession>();
    _displayName = TextEditingController(text: s.displayName);
    _username = TextEditingController(text: s.username);
    final savedRole = s.profile?['userRole'];
    _userRole = ['bookworm', 'student', 'nature', 'general'].contains(savedRole) ? savedRole as String : 'general';
    _avatarId = s.avatarId;
  }

  /// Avatar değişikliği, ad/kullanıcı adı formundan BAĞIMSIZ, kendi Kaydet/Onayla akışıyla
  /// hemen sunucuya yazılır (yalnızca `avatarId` alanı; diğer profil verileri etkilenmez —
  /// bkz. DECISIONS.md D-31). İptal edilirse veya hata olursa mevcut avatar değişmez.
  Future<void> _changeAvatar() async {
    final s = context.read<AppSession>();
    final picked = await showAvatarPickerSheet(context, currentAvatarId: _avatarId, name: s.displayName);
    if (picked == null || !mounted) return; // vazgeçildi
    final newId = picked.isEmpty ? null : picked;
    if (newId == _avatarId) return; // değişiklik yok
    final previous = _avatarId;
    setState(() => _avatarBusy = true);
    try {
      await Api.call('updateProfile', {'avatarId': newId ?? ''});
      if (!mounted) return;
      setState(() => _avatarId = newId);
      showSnack(context, context.l10n.avatarUpdated);
    } catch (e) {
      if (mounted) setState(() => _avatarId = previous); // hata: mevcut avatar korunur
      if (mounted) showSnack(context, authErrorMessage(e, context.l10n), error: true);
    } finally {
      if (mounted) setState(() => _avatarBusy = false);
    }
  }

  @override
  void dispose() {
    _displayName.dispose();
    _username.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final s = context.read<AppSession>();
    final data = <String, dynamic>{};
    if (_displayName.text.trim() != s.displayName) data['displayName'] = _displayName.text.trim();
    if (_username.text.trim().toLowerCase() != s.username) data['username'] = _username.text.trim().toLowerCase();
    if (_userRole != (s.profile?['userRole'] ?? 'general')) data['userRole'] = _userRole;
    if (data.isEmpty) {
      Navigator.pop(context);
      return;
    }
    setState(() => _busy = true);
    try {
      await Api.call('updateProfile', data);
      if (!mounted) return;
      showSnack(context, context.l10n.profileUpdated);
      Navigator.pop(context);
    } catch (e) {
      if (mounted) showSnack(context, authErrorMessage(e, context.l10n), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    AppColors.watch(context); // açık/koyu değişiminde yeniden çizilir (önbellekli sayfa / const)
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.editProfileTitle)),
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.all(20), children: [
          Center(
            child: Stack(clipBehavior: Clip.none, children: [
              UserAvatar(name: _displayName.text, avatarId: _avatarId, size: 96),
              Positioned(
                right: -2,
                bottom: -2,
                child: Material(
                  color: AppColors.primary,
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: _avatarBusy ? null : _changeAvatar,
                    child: SizedBox(
                      width: 32,
                      height: 32,
                      child: _avatarBusy
                          ? const Padding(
                              padding: EdgeInsets.all(7),
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : const Icon(Icons.edit_rounded, size: 17, color: Colors.white),
                    ),
                  ),
                ),
              ),
            ]),
          ),
          const SizedBox(height: 20),
          TextFormField(
            controller: _displayName,
            decoration: InputDecoration(labelText: l10n.profileDisplayNameLabel),
            validator: (v) => Validators.displayName(v, l10n.profileDisplayNameLabel, l10n: l10n, current: context.read<AppSession>().displayName),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _username,
            decoration: InputDecoration(labelText: l10n.profileUsernameLabel, prefixText: '@'),
            validator: (v) => Validators.username(v, l10n: l10n, current: context.read<AppSession>().username),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _userRole,
            decoration: InputDecoration(labelText: l10n.profileRoleLabel),
            // Rol kimlikleri ve sırası değişmedi; yalnızca etiketler seçili dilde.
            items: [
              for (final r in roleDefs) DropdownMenuItem(value: r.id, child: Text('${r.emoji} ${l10n.roleLabel(r.id)}')),
            ],
            onChanged: _busy ? null : (value) => setState(() => _userRole = value ?? 'general'),
          ),
          const SizedBox(height: 20),
          FilledButton(onPressed: _busy ? null : _save, child: Text(l10n.commonSave)),
        ]),
      ),
    );
  }
}
