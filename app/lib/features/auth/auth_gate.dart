import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/widgets.dart';
import '../../services/session.dart';
import '../shell/home_shell.dart';
import 'complete_profile_screen.dart';
import 'login_screen.dart';
import 'terms_gate.dart';

/// Oturum durumuna göre giriş / profil tamamlama / ana uygulama ekranını seçer.
/// Açılış animasyonu bitince (bkz. features/splash/splash_screen.dart) bu ekrana geçilir;
/// buradan sonrası önceki sürümle birebir aynıdır.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});
  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) context.read<AppSession>().onResume();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppSession>();
    if (!s.authResolved) return const Scaffold(body: LoadingView());
    if (s.user == null) return const LoginScreen();
    if (!s.profileResolved) return const Scaffold(body: LoadingView());
    if (!s.hasProfile) return const CompleteProfileScreen();
    // K4: zorunlu koşul kabulü kapısı — koşullar yürürlükte değilken (bugün) HomeShell'i aynen döndürür.
    return TermsGate(
      uid: s.uid,
      consents: (s.profile?['consents'] as Map?)?.cast<String, dynamic>(),
      onSignOut: s.signOut,
      child: const HomeShell(),
    );
  }
}
