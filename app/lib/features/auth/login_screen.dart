import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/api.dart';
import '../../core/l10n.dart';
import '../../core/language_picker.dart';
import '../../core/remember_me.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'forgot_password_screen.dart';
import 'register_screen.dart';

/// Giriş ve kayıt ekranlarının ortak üst bölümü. Logo, açılış animasyonuyla AYNI şeffaf
/// varlığı (`eko_okur_logo_transparent.png`) kullanır — eski yeşil kare + beyaz kitap simgesi
/// kaldırıldı. Zemin/çerçeve EKLENMEZ (şeffaflık korunur); en-boy oranı `BoxFit.contain` ile
/// korunur (kırpma/esnetme yok). Sabit boyut, hem telefonda hem (ekranı `ConstrainedBox` ile
/// zaten sınırlanan) tablette tutarlı kalır ve form alanlarını gereksiz aşağı itmez.
class AuthHeader extends StatelessWidget {
  final String subtitle;
  const AuthHeader({super.key, required this.subtitle});
  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Image.asset(
        'assets/branding/eko_okur_logo_transparent.png',
        width: 112,
        height: 112,
        fit: BoxFit.contain,
      ),
      const SizedBox(height: 12),
      Text('Eko Okur', style: Theme.of(context).textTheme.headlineLarge),
      const SizedBox(height: 6),
      Text(subtitle, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
    ]);
  }
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _obscure = true;
  // Varsayılan KAPALI (DECISIONS.md D-32). Yalnızca başarılı girişte kalıcı olarak kaydedilir;
  // böylece başarısız bir denemeden sonra yanlışlıkla "hatırlanmış" bir oturum oluşmaz.
  bool _rememberMe = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      // Web'de Firebase'in kendi oturum kalıcılığı: "Beni Hatırla" kapalıyken sekme/tarayıcı
      // kapanınca oturum da kapanır. Android/iOS'ta bu API desteklenmez (no-op); gerçek
      // uygulama RememberMe.enforceAtColdStart() ile main()'de yapılır.
      if (kIsWeb) {
        await FirebaseAuth.instance.setPersistence(_rememberMe ? Persistence.LOCAL : Persistence.SESSION);
      }
      await FirebaseAuth.instance.signInWithEmailAndPassword(email: _email.text.trim(), password: _password.text);
      // Yalnızca giriş BAŞARILI olduktan sonra tercih kaydedilir.
      await RememberMe.set(_rememberMe);
    } catch (e) {
      if (mounted) showSnack(context, authErrorMessage(e, context.l10n), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      body: SafeArea(
        // Dil seçici sağ üst köşede sabit bir katmandır; formun yerleşimini kaydırmaz.
        child: Stack(fit: StackFit.expand, children: [
          Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Form(
                  key: _form,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    AuthHeader(subtitle: l10n.authLoginSubtitle),
                    const SizedBox(height: 32),
                    TextFormField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.email],
                      decoration: InputDecoration(labelText: l10n.authEmailLabel, prefixIcon: const Icon(Icons.mail_outline)),
                      validator: (v) => Validators.email(v, l10n: l10n),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _password,
                      obscureText: _obscure,
                      autofillHints: const [AutofillHints.password],
                      decoration: InputDecoration(
                        labelText: l10n.authPasswordLabel,
                        prefixIcon: const Icon(Icons.lock_outline),
                        // Kayıt ekranıyla ortak düğme: aynı simge/boyut/renk + TR/EN ekran okuyucu açıklaması.
                        suffixIcon: PasswordVisibilityButton(
                          key: const ValueKey('login-password-visibility'),
                          obscured: _obscure,
                          onPressed: () => setState(() => _obscure = !_obscure),
                        ),
                      ),
                      validator: (v) => (v == null || v.isEmpty) ? l10n.authPasswordRequired : null,
                      onFieldSubmitted: (_) => _login(),
                    ),
                    // Yer yettiğinde görünüm öncekiyle aynı; dar ekranda veya büyük yazı boyutunda
                    // (ya da daha uzun İngilizce metinlerde) taşmak yerine metinler "…" ile kısalır.
                    LayoutBuilder(
                      builder: (context, box) => Row(children: [
                        SizedBox(
                          height: 40,
                          child: Checkbox(
                            value: _rememberMe,
                            onChanged: (v) => setState(() => _rememberMe = v ?? false),
                          ),
                        ),
                        Expanded(
                          child: Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: GestureDetector(
                              onTap: () => setState(() => _rememberMe = !_rememberMe),
                              child: Text(l10n.authRememberMe, maxLines: 1, overflow: TextOverflow.ellipsis),
                            ),
                          ),
                        ),
                        ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: box.maxWidth * 0.55),
                          child: TextButton(
                            onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => ForgotPasswordScreen(initialEmail: _email.text)),
                            ),
                            child: Text(l10n.authForgotPassword, maxLines: 1, overflow: TextOverflow.ellipsis),
                          ),
                        ),
                      ]),
                    ),
                    const SizedBox(height: 8),
                    FilledButton(
                      onPressed: _busy ? null : _login,
                      child: _busy
                          ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
                          : Text(l10n.authLoginButton),
                    ),
                    const SizedBox(height: 16),
                    OutlinedButton(
                      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const RegisterScreen())),
                      child: Text(l10n.authGoToRegister),
                    ),
                  ]),
                ),
              ),
            ),
          ),
          const Positioned(top: 8, right: 8, child: LanguagePickerButton()),
        ]),
      ),
    );
  }
}
