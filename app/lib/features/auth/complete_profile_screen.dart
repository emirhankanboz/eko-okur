import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../services/session.dart';
import 'legal_texts_l10n.dart';
import 'legal_versions.dart';
import 'register_screen.dart';
import '../../core/l10n.dart';

/// Auth hesabı olup Firestore profili olmayan kullanıcılar için (ör. kayıt yarıda kaldıysa).
class CompleteProfileScreen extends StatefulWidget {
  /// Yürürlükteki koşul sürümü (varsayılan null → koşul kutusu yok). Testler için enjekte edilebilir.
  final String? termsVersion;
  const CompleteProfileScreen({super.key, this.termsVersion = activeTermsVersion});
  @override
  State<CompleteProfileScreen> createState() => _CompleteProfileScreenState();
}

class _CompleteProfileScreenState extends State<CompleteProfileScreen> {
  final _form = GlobalKey<FormState>();
  final _username = TextEditingController();
  final _displayName = TextEditingController();
  bool _kvkk = false;
  bool _consent = false;
  bool _terms = false;
  String? _termsLang;
  /// Kutunun işaretlendiği/değiştirildiği andaki hukuki metin dili (sonradan dil değişse de korunur).
  String? _kvkkLang;
  String? _consentLang;
  bool _busy = false;
  String? _avatarId;

  @override
  void dispose() {
    _username.dispose();
    _displayName.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    if (widget.termsVersion != null && !_terms) {
      showSnack(context, context.l10n.registerTermsRequired, error: true);
      return;
    }
    if (!_kvkk) {
      showSnack(context, context.l10n.completeProfileKvkkRequired, error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      await submitProfile(
        username: _username.text,
        displayName: _displayName.text,
        kvkkAck: _kvkk,
        explicitConsent: _consent,
        avatarId: _avatarId,
        kvkkNoticeLanguage: _kvkkLang,
        explicitConsentLanguage: _consentLang,
        termsVersion: widget.termsVersion,
        termsAccepted: _terms,
        termsLanguage: _termsLang,
      );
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
        title: Text(l10n.completeProfileTitle),
        actions: [
          TextButton(onPressed: () => context.read<AppSession>().signOut(), child: Text(l10n.commonSignOutShort)),
        ],
      ),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(padding: const EdgeInsets.all(24), children: [
            Text(l10n.completeProfileIntro),
            const SizedBox(height: 20),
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
            const SizedBox(height: 20),
            FilledButton(onPressed: _busy ? null : _submit, child: Text(l10n.completeProfileStart)),
          ]),
        ),
      ),
    );
  }
}
