import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../core/api.dart';
import '../../core/l10n.dart';
import '../../core/language_picker.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../profile/avatar_picker.dart';
import 'legal_texts_l10n.dart';
import 'legal_versions.dart';
import 'login_screen.dart';
import '../../core/constants.dart';
import '../../core/l10n_labels.dart';

/// Kayıt formunun profil + KVKK bölümü (kayıt ekranı ve profil tamamlama ekranında ortak).
class ProfileConsentFields extends StatelessWidget {
  final TextEditingController username;
  final TextEditingController displayName;
  final bool kvkkAck;
  final bool explicitConsent;
  final ValueChanged<bool> onKvkk;
  final ValueChanged<bool> onConsent;

  /// T-1: yürürlükteki kullanım koşulları sürümü. null (bugün) → koşul kutusu GÖSTERİLMEZ. Doluysa ayrı, varsayılan
  /// işaretsiz ve zorunlu bir kutu çıkar; metnin tamamı uygulama içinde (çevrimdışı) okunabilir.
  final String? termsVersion;
  final bool termsAccepted;
  final ValueChanged<bool>? onTerms;
  const ProfileConsentFields({
    super.key,
    required this.username,
    required this.displayName,
    required this.kvkkAck,
    required this.explicitConsent,
    required this.onKvkk,
    required this.onConsent,
    this.termsVersion,
    this.termsAccepted = false,
    this.onTerms,
  });

  /// Hukuki metin sayfası. Başlık ve metin, sayfa her çizildiğinde SEÇİLİ dilden okunur (L-Aşama 5):
  /// sayfa açıkken dil değişse bile yeniden başlatma gerekmeden güncellenir. Tasarım/kaydırma aynı.
  static void showText(
    BuildContext context,
    String Function(AppLocalizations l) title,
    String Function(AppLocalizations l) text,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.card,
      builder: (c) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.85,
        builder: (c, sc) => ListView(
          key: const ValueKey('legal-text-sheet'),
          controller: sc,
          padding: const EdgeInsets.all(20),
          children: [
            Text(title(c.l10n), style: Theme.of(c).textTheme.titleLarge),
            const SizedBox(height: 12),
            Text(text(c.l10n).trim(), key: const ValueKey('legal-text-body'), style: const TextStyle(height: 1.45)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TextFormField(
        controller: username,
        decoration: InputDecoration(
          labelText: l10n.profileUsernameLabel,
          prefixIcon: const Icon(Icons.alternate_email),
          helperText: l10n.profileUsernameHelper,
        ),
        validator: (v) => Validators.username(v, l10n: l10n),
      ),
      const SizedBox(height: 12),
      TextFormField(
        controller: displayName,
        decoration: InputDecoration(labelText: l10n.profileDisplayNameLabel, prefixIcon: const Icon(Icons.person_outline)),
        validator: (v) => Validators.displayName(v, l10n.profileDisplayNameLabel, l10n: l10n),
      ),
      const SizedBox(height: 16),
      EkoCard(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        child: Column(children: [
          if (termsVersion != null) ...[
            CheckboxListTile(
              key: const ValueKey('terms-checkbox'),
              value: termsAccepted,
              onChanged: (v) => onTerms?.call(v ?? false),
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(l10n.consentTermsCheckbox),
              subtitle: GestureDetector(
                key: const ValueKey('terms-read-link'),
                onTap: () => showText(context, (l) => l.legalTermsTitle, termsTextFor),
                child: Text(l10n.consentReadText, style: TextStyle(color: AppColors.accent, decoration: TextDecoration.underline)),
              ),
            ),
            const Divider(height: 1),
          ],
          CheckboxListTile(
            value: kvkkAck,
            onChanged: (v) => onKvkk(v ?? false),
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(l10n.consentKvkkCheckbox),
            subtitle: GestureDetector(
              onTap: () => showText(context, (l) => l.legalNoticeTitle, kvkkNoticeFor),
              child: Text(l10n.consentReadText, style: TextStyle(color: AppColors.accent, decoration: TextDecoration.underline)),
            ),
          ),
          const Divider(height: 1),
          CheckboxListTile(
            value: explicitConsent,
            onChanged: (v) => onConsent(v ?? false),
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(l10n.consentExplicitCheckbox),
            subtitle: GestureDetector(
              onTap: () => showText(context, (l) => l.legalConsentTitle, explicitConsentFor),
              child: Text(l10n.consentReadText, style: TextStyle(color: AppColors.accent, decoration: TextDecoration.underline)),
            ),
          ),
        ]),
      ),
    ]);
  }
}

Future<void> submitProfile({
  required String username,
  required String displayName,
  required bool kvkkAck,
  required bool explicitConsent,
  String userRole = 'general',
  String? avatarId,
  String? kvkkNoticeLanguage,
  String? explicitConsentLanguage,
  String? termsVersion,
  bool termsAccepted = false,
  String? termsLanguage,
}) async {
  await Api.call('completeRegistration', {
    'username': username.trim().toLowerCase(),
    'displayName': displayName.trim(),
    'kvkkNoticeAcknowledged': kvkkAck,
    'explicitConsent': explicitConsent,
    'userRole': userRole,
    if (avatarId != null && avatarId.isNotEmpty) 'avatarId': avatarId,
    // Onay anındaki metin dili (kutu işaretlendiğinde yakalanır); bilinmiyorsa gönderilmez.
    if (kvkkNoticeLanguage != null) 'kvkkNoticeLanguage': kvkkNoticeLanguage,
    if (explicitConsentLanguage != null) 'explicitConsentLanguage': explicitConsentLanguage,
    // T-2: kullanıcının gördüğü aydınlatma sürümü (sunucu yürürlükteki ile karşılaştırır; eskiyse reddeder).
    'kvkkNoticeVersion': activeKvkkNoticeVersion,
    // T-1: yalnızca koşullar yürürlükteyse ve kutu işaretlendiyse gönderilir.
    if (termsVersion != null && termsAccepted) ...{
      'termsAccepted': true,
      'termsVersion': termsVersion,
      if (termsLanguage != null) 'termsLanguage': termsLanguage,
    },
  });
}

/// Kayıt / profil tamamlama akışında "Avatarını Seç" bölümü (D-31). Kullanıcı seçim
/// yapmadan da devam edebilir; o durumda varsayımsal baş harf rozeti kullanılır.
class AvatarChoiceField extends StatelessWidget {
  final String? avatarId;
  final String previewName;
  final ValueChanged<String?> onChanged;
  const AvatarChoiceField({super.key, required this.avatarId, required this.previewName, required this.onChanged});

  Future<void> _pick(BuildContext context) async {
    final result = await showAvatarPickerSheet(context, currentAvatarId: avatarId, name: previewName);
    // null: kullanıcı vazgeçti → mevcut seçim korunur. '': bilinçli olarak seçim kaldırıldı.
    if (result == null) return;
    onChanged(result.isEmpty ? null : result);
  }

  @override
  Widget build(BuildContext context) {
    return EkoCard(
      onTap: () => _pick(context),
      padding: const EdgeInsets.all(14),
      child: Row(children: [
        UserAvatar(name: previewName, avatarId: avatarId, size: 56),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(context.l10n.avatarChoiceTitle, style: const TextStyle(fontWeight: FontWeight.w700)),
            Text(
              avatarId == null ? context.l10n.avatarChoiceOptional : context.l10n.avatarChoiceTapToChange,
              style: TextStyle(color: AppColors.textSecondary, fontSize: 12.5),
            ),
          ]),
        ),
        Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
      ]),
    );
  }
}

/// Şifre alanı için göster/gizle düğmesi. Giriş ekranındaki düğmeyle AYNI görünümdedir (aynı simgeler,
/// boyut/renk belirtilmez → alanın `suffixIcon` temasından gelir; konum: alanın sağ ucu). Ek olarak ekran
/// okuyucu için seçili dilde açıklama taşır ("Şifreyi göster/gizle"); görsel bir değişiklik yapmaz.
/// Düğmeye basmak alanın denetleyicisini, odağını ve doğrulama durumunu değiştirmez (yalnızca `obscureText`).
class PasswordVisibilityButton extends StatelessWidget {
  final bool obscured;
  final VoidCallback onPressed;
  const PasswordVisibilityButton({super.key, required this.obscured, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return IconButton(
      icon: Icon(
        obscured ? Icons.visibility_off : Icons.visibility,
        semanticLabel: obscured ? l10n.authShowPassword : l10n.authHidePassword,
      ),
      onPressed: onPressed,
    );
  }
}

class RegisterScreen extends StatefulWidget {
  /// Yürürlükteki koşul sürümü (varsayılan `activeTermsVersion` = null → koşul kutusu yok). Testler için enjekte edilebilir.
  final String? termsVersion;
  const RegisterScreen({super.key, this.termsVersion = activeTermsVersion});
  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _password2 = TextEditingController();
  final _username = TextEditingController();
  final _displayName = TextEditingController();
  bool _kvkk = false;
  bool _consent = false;
  bool _terms = false;
  /// Kutunun işaretlendiği/değiştirildiği andaki hukuki metin dili (sonradan dil değişse de korunur).
  String? _kvkkLang;
  String? _consentLang;
  String? _termsLang;
  bool _busy = false;
  /// Şifre ve şifre tekrarı alanları varsayılan olarak gizlidir; göz düğmeleri birbirinden bağımsızdır.
  bool _obscure = true;
  bool _obscure2 = true;
  String _userRole = 'general';
  String? _avatarId;

  @override
  void dispose() {
    for (final c in [_email, _password, _password2, _username, _displayName]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _register() async {
    if (!_form.currentState!.validate()) return;
    if (widget.termsVersion != null && !_terms) {
      showSnack(context, context.l10n.registerTermsRequired, error: true);
      return;
    }
    if (!_kvkk) {
      showSnack(context, context.l10n.registerKvkkRequired, error: true);
      return;
    }
    setState(() => _busy = true);
    final nav = Navigator.of(context);
    final lang = authEmailLanguageCode(context.l10n);
    try {
      final cred = await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: _email.text.trim(),
        password: _password.text,
      );
      await FirebaseAuth.instance.setLanguageCode(lang);
      await cred.user?.sendEmailVerification();
      try {
        await submitProfile(
          username: _username.text,
          displayName: _displayName.text,
          kvkkAck: _kvkk,
          explicitConsent: _consent,
          userRole: _userRole,
          avatarId: _avatarId,
          kvkkNoticeLanguage: _kvkkLang,
          explicitConsentLanguage: _consentLang,
          termsVersion: widget.termsVersion,
          termsAccepted: _terms,
          termsLanguage: _termsLang,
        );
      } catch (e) {
        // Hesap oluştu ama profil tamamlanamadı (ör. kullanıcı adı alınmış):
        // AuthGate profil tamamlama ekranını gösterecek.
        if (mounted) showSnack(context, authErrorMessage(e, context.l10n), error: true);
      }
      nav.popUntil((r) => r.isFirst);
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
      appBar: AppBar(
        title: Text(l10n.registerTitle),
        // Dil seçici AppBar'ın sağında; form yerleşimi değişmez. AppBar yüksekliğine sığması için 40 px.
        actions: const [Padding(padding: EdgeInsets.only(right: 12), child: LanguagePickerButton(size: 40))],
      ),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(padding: const EdgeInsets.all(24), children: [
            AuthHeader(subtitle: context.l10n.registerSubtitle),
            const SizedBox(height: 24),
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(labelText: l10n.authEmailLabel, prefixIcon: const Icon(Icons.mail_outline)),
              validator: (v) => Validators.email(v, l10n: l10n),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _password,
              obscureText: _obscure,
              decoration: InputDecoration(
                labelText: l10n.authPasswordLabel,
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: PasswordVisibilityButton(
                  key: const ValueKey('register-password-visibility'),
                  obscured: _obscure,
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
              ),
              validator: (v) => Validators.password(v, l10n: l10n),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _password2,
              obscureText: _obscure2,
              decoration: InputDecoration(
                labelText: l10n.registerPasswordRepeat,
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: PasswordVisibilityButton(
                  key: const ValueKey('register-password2-visibility'),
                  obscured: _obscure2,
                  onPressed: () => setState(() => _obscure2 = !_obscure2),
                ),
              ),
              validator: (v) => v != _password.text ? l10n.registerPasswordMismatch : null,
            ),
            const SizedBox(height: 12),
            ProfileConsentFields(
              username: _username,
              displayName: _displayName,
              kvkkAck: _kvkk,
              explicitConsent: _consent,
              onKvkk: (v) => setState(() {
                _kvkk = v;
                _kvkkLang = v ? legalTextLanguage(context.l10n) : null;
              }),
              onConsent: (v) => setState(() {
                _consent = v;
                _consentLang = legalTextLanguage(context.l10n);
              }),
              termsVersion: widget.termsVersion,
              termsAccepted: _terms,
              onTerms: (v) => setState(() {
                _terms = v;
                _termsLang = v ? legalTextLanguage(context.l10n) : null;
              }),
            ),
            const SizedBox(height: 12),
            AvatarChoiceField(
              avatarId: _avatarId,
              previewName: _displayName.text,
              onChanged: (v) => setState(() => _avatarId = v),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _userRole,
              decoration: InputDecoration(
                labelText: l10n.profileRoleLabel,
                prefixIcon: const Icon(Icons.interests_outlined),
                helperText: l10n.profileRoleHelper,
              ),
              // Rol kimlikleri ve sırası değişmedi; yalnızca etiketler seçili dilde.
              items: [
                for (final r in roleDefs) DropdownMenuItem(value: r.id, child: Text('${r.emoji} ${l10n.roleLabel(r.id)}')),
              ],
              onChanged: _busy ? null : (value) => setState(() => _userRole = value ?? 'general'),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _busy ? null : _register,
              child: _busy
                  ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(l10n.registerCreateAccount),
            ),
          ]),
        ),
      ),
    );
  }
}
