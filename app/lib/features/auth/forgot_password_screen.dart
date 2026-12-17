import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../core/api.dart';
import '../../core/widgets.dart';
import '../../core/l10n.dart';

class ForgotPasswordScreen extends StatefulWidget {
  final String initialEmail;
  const ForgotPasswordScreen({super.key, this.initialEmail = ''});
  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _form = GlobalKey<FormState>();
  late final _email = TextEditingController(text: widget.initialEmail);
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    final lang = authEmailLanguageCode(context.l10n);
    try {
      await FirebaseAuth.instance.setLanguageCode(lang);
      await FirebaseAuth.instance.sendPasswordResetEmail(email: _email.text.trim());
      if (!mounted) return;
      // Hesap var/yok bilgisini sızdırmamak için her durumda aynı mesaj.
      showSnack(context, context.l10n.forgotPasswordSent);
      Navigator.pop(context);
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      if (e.code == 'user-not-found') {
        showSnack(context, context.l10n.forgotPasswordSent);
        Navigator.pop(context);
      } else {
        showSnack(context, authErrorMessage(e, context.l10n), error: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.forgotPasswordTitle)),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(padding: const EdgeInsets.all(24), children: [
            Text(l10n.forgotPasswordIntro),
            const SizedBox(height: 20),
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(labelText: l10n.authEmailLabel, prefixIcon: const Icon(Icons.mail_outline)),
              validator: (v) => Validators.email(v, l10n: l10n),
            ),
            const SizedBox(height: 20),
            FilledButton(onPressed: _busy ? null : _send, child: Text(l10n.forgotPasswordSend)),
          ]),
        ),
      ),
    );
  }
}
