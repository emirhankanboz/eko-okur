import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../services/session.dart';
import '../auth/auth_gate.dart';

/// Açılış ekranı: logo yumuşak biçimde `scale: 1.0 → 1.05`'e büyür ve o boyutta kalır
/// (DECISIONS.md D-33). Arka plan sabit, yalnızca logo katmanı animasyonludur; animasyon
/// tekrar etmez ve başka hiçbir geçişte yeniden tetiklenmez (bu widget oturum başına yalnızca
/// bir kez, uygulama kökünde oluşturulur).
///
/// Firebase başlatma zaten `main()`de tamamlanmıştır; burada yalnızca [AppSession]'ın ilk
/// oturum durumunu (`authResolved`) bildirmesi beklenir. Animasyon SÜRESİ kadar (yaklaşık
/// 2,8 sn) beklenir; oturum kontrolü daha UZUN sürerse animasyon bitmiş (1.05) hâlde kalır ve
/// altına küçük bir yükleme göstergesi eklenir — kullanıcı daha KISA sürerse gereksiz yere
/// bekletilmez (animasyon zaten kısa ve tek seferliktir).
class SplashScreen extends StatefulWidget {
  /// Animasyon süresi ve hedef ölçek dışarıdan da okunabilir (testler, dokümantasyon).
  static const duration = Duration(milliseconds: 2800);
  static const targetScale = 1.05;

  /// Yalnızca testler için: gerçek [AppSession]/Firebase olmadan "oturum hazır" sinyalini
  /// kontrol etmeyi sağlar (bkz. `features/shell/home_shell.dart`daki aynı test deseni).
  /// Verilmezse gerçek oturumdan (`AppSession.authResolved`) türetilir.
  final Future<void>? readySignalForTest;

  /// Yalnızca testler için: gerçek `Navigator`/`AuthGate` yerine çağrılır (verilirse).
  final VoidCallback? onReadyForTest;

  const SplashScreen({super.key, this.readySignalForTest, this.onReadyForTest});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scale;
  bool _waitingLonger = false;
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: SplashScreen.duration);
    _scale = Tween<double>(begin: 1.0, end: SplashScreen.targetScale).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
    // Yalnızca bir kez ileri oynatılır; tekrar/geri dönüş yok (repeat/reverse çağrılmaz).
    _controller.forward();
    _proceedWhenReady();
  }

  Future<void> _proceedWhenReady() async {
    final minDelay = Future<void>.delayed(SplashScreen.duration);
    var sessionResolved = false;
    final sessionReady =
        (widget.readySignalForTest ?? _waitForAuthResolved()).then((_) => sessionResolved = true);
    await minDelay;
    if (!mounted) return;
    // Animasyon süresi doldu; oturum kontrolü hâlâ sürüyorsa bunu belli eden hafif bir
    // yükleme göstergesi ekle (logo hedef ölçekte sabit kalmaya devam eder).
    if (!sessionResolved) setState(() => _waitingLonger = true);
    await sessionReady;
    if (!mounted || _navigated) return;
    _navigated = true;
    if (widget.onReadyForTest != null) {
      widget.onReadyForTest!();
    } else {
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const AuthGate()));
    }
  }

  Future<void> _waitForAuthResolved() {
    final session = context.read<AppSession>();
    if (session.authResolved) return Future.value();
    final completer = Completer<void>();
    void listener() {
      if (session.authResolved && !completer.isCompleted) completer.complete();
    }

    session.addListener(listener);
    return completer.future.whenComplete(() => session.removeListener(listener));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final logoSize = (size.shortestSide * 0.55).clamp(160.0, 320.0);
    return Scaffold(
      // Sabit, markaya özel koyu yeşil zemin: açık/koyu tema seçimi bu ekranı etkilemez,
      // böylece logo varlığıyla arka plan arasında renk geçişi/uyumsuzluk oluşmaz.
      backgroundColor: const Color(0xFF07140F),
      body: SafeArea(
        child: Center(
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            AnimatedBuilder(
              animation: _scale,
              builder: (context, child) => Transform.scale(scale: _scale.value, child: child),
              child: Image.asset(
                'assets/branding/eko_okur_logo_transparent.png',
                width: logoSize,
                height: logoSize,
                fit: BoxFit.contain,
              ),
            ),
            if (_waitingLonger) ...[
              const SizedBox(height: 40),
              const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white70),
              ),
            ],
          ]),
        ),
      ),
    );
  }
}
