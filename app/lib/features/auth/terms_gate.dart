import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../profile/legal_info_screen.dart';
import '../profile/profile_screen.dart';
import 'legal_update_screen.dart';
import 'legal_versions.dart';

/// K4 (2026-12-03): ZORUNLU kullanım koşulu kabulü kapısı. BUGÜN ETKİSİZ: koşullar yürürlükte değil
/// (`requiredTermsSeq == null`) → [child] aynen döner, hiçbir şey okunmaz/gösterilmez; mevcut kullanıcı davranışı değişmez.
///
/// Koşullar yürürlüğe girince (sunucu `ACTIVE_LEGAL.terms` ve bu dosyadaki ayna birlikte) son esaslı sürümü kabul etmemiş
/// kullanıcı normal ekranlara (HomeShell) GEÇEMEZ:
///  - Kapı HomeShell'in YERİNE kendi iç gezginini gösterir (alt gezinme çubuğu yok); geri tuşu, alt sekmeler veya doğrudan
///    rota ile atlanamaz. Kapı etkinleşince üstte açık olan rotalar kapatılır.
///  - Karar SUNUCUNUN yazdığı `consents.termsSeq` değerine dayanır (istemci bu alanı yazamaz; önbellek eski değeri
///    gösterebilir ama kabul edilmemiş bir durumu "kabul edilmiş" gösteremez). Kabul ancak sunucu kaydı profil akışına
///    yansıyınca kapıyı açar; çevrimdışı kabul GEÇERLİ SAYILMAZ (metinler çevrimdışı okunabilir).
///  - Yeniden açma ve hesap değiştirme: kapı her derlemede o anki oturumun profilinden yeniden hesaplanır (durum uid'ye
///    bağlıdır).
///  - Kabul etmek istemeyen kullanıcı TEMEL HAKLAR ekranına gider: hukuki metinler + destek + itiraz, KVKK/açık rıza (geri
///    çekme), hesap silme, koşulları kabul etme, çıkış. Sunucu da normal işlemleri bağımsız olarak reddeder
///    (`termsRequired`; eski istemci ve doğrudan çağrı dahil).
/// Aydınlatma, koşul kabulü ve isteğe bağlı açık rıza AYRI kalır (LegalUpdateScreen; kutular işaretsiz).
class TermsGate extends StatefulWidget {
  final Widget child;
  final String? uid;
  final Map<String, dynamic>? consents;
  final int? requiredSeq;
  final String? termsVersion;
  final LegalCall? call;
  final Future<void> Function()? onSignOut;

  /// Testler için: temel haklar ekranındaki hedef ekranlar (varsayılan: gerçek ekranlar).
  final WidgetBuilder? legalInfoBuilder;
  final WidgetBuilder? consentBuilder;
  final Future<void> Function(BuildContext context)? onDeleteAccount;

  /// Esaslı değişikliğin ÖNCEDEN bildirimi (yalnızca bilgi; erişimi kısıtlamaz). Oturum başına bir kez gösterilir.
  final UpcomingTerms? upcoming;

  const TermsGate({
    super.key,
    required this.child,
    required this.uid,
    required this.consents,
    this.requiredSeq = requiredTermsSeq,
    this.termsVersion = activeTermsVersion,
    this.call,
    this.onSignOut,
    this.legalInfoBuilder,
    this.consentBuilder,
    this.onDeleteAccount,
    this.upcoming = upcomingTerms,
  });

  /// Kapı engelliyor mu? (saf; koşullar yürürlükte değilse daima false)
  static bool blocks({required Map<String, dynamic>? consents, required int? requiredSeq, required String? termsVersion}) =>
      requiredSeq != null && termsVersion != null && !termsAcceptedFor(consents, requiredSeq);

  @override
  State<TermsGate> createState() => _TermsGateState();
}

class _TermsGateState extends State<TermsGate> {
  bool _wasBlocking = false;
  bool _upcomingShown = false;

  @override
  Widget build(BuildContext context) {
    final blocking = TermsGate.blocks(consents: widget.consents, requiredSeq: widget.requiredSeq, termsVersion: widget.termsVersion);
    if (!blocking) {
      _wasBlocking = false;
      final up = widget.upcoming;
      if (up != null && !_upcomingShown) {
        _upcomingShown = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          showSnack(context, context.l10n.termsUpcomingNotice(up.version, up.effectiveDate));
        });
      }
      return widget.child;
    }
    if (!_wasBlocking) {
      _wasBlocking = true;
      // Kapı etkinleşti: kapının üstünde açık kalmış rotalar (doğrudan yönlendirme) kapatılır.
      final route = ModalRoute.of(context);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Navigator.of(context, rootNavigator: true).popUntil((r) => r == route || r.isFirst);
      });
    }
    // İç gezgin: temel haklar ekranından açılan sayfalar yalnızca bu gezginde yaşar; kök sayfa geri tuşuyla kapanmaz.
    return PopScope(
      canPop: false,
      child: Navigator(
        key: ValueKey('terms-gate-${widget.uid}'),
        onGenerateRoute: (_) => MaterialPageRoute(builder: (_) => _TermsGateHome(gate: widget)),
      ),
    );
  }
}

class _TermsGateHome extends StatefulWidget {
  final TermsGate gate;
  const _TermsGateHome({required this.gate});
  @override
  State<_TermsGateHome> createState() => _TermsGateHomeState();
}

class _TermsGateHomeState extends State<_TermsGateHome> {
  bool _rights = false;

  @override
  Widget build(BuildContext context) {
    AppColors.watch(context); // iç gezginin kök sayfası da tema değişiminde yeniden çizilir
    final g = widget.gate;
    if (!_rights) {
      return LegalUpdateScreen(
        key: const Key('terms-gate-accept'),
        pending: const LegalPending(termsUpdate: true),
        termsVersion: g.termsVersion,
        call: g.call,
        blocking: true,
        onNotNow: () => setState(() => _rights = true),
      );
    }
    return BasicRightsScreen(
      onAcceptTerms: () => setState(() => _rights = false),
      onSignOut: g.onSignOut,
      legalInfoBuilder: g.legalInfoBuilder,
      consentBuilder: g.consentBuilder,
      onDeleteAccount: g.onDeleteAccount,
    );
  }
}

/// Koşulları kabul etmeyen kullanıcının her zaman erişebildiği temel haklar ekranı.
class BasicRightsScreen extends StatelessWidget {
  final VoidCallback onAcceptTerms;
  final Future<void> Function()? onSignOut;
  final WidgetBuilder? legalInfoBuilder;
  final WidgetBuilder? consentBuilder;
  final Future<void> Function(BuildContext context)? onDeleteAccount;
  const BasicRightsScreen({
    super.key,
    required this.onAcceptTerms,
    this.onSignOut,
    this.legalInfoBuilder,
    this.consentBuilder,
    this.onDeleteAccount,
  });

  void _push(BuildContext context, WidgetBuilder b) => Navigator.of(context).push(MaterialPageRoute(builder: b));

  @override
  Widget build(BuildContext context) {
    AppColors.watch(context);
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.rightsTitle), automaticallyImplyLeading: false),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(20), children: [
          Text(l10n.rightsIntro, key: const Key('rights-intro'), style: TextStyle(color: AppColors.textSecondary)),
          const SizedBox(height: 16),
          FilledButton(key: const Key('rights-accept'), onPressed: onAcceptTerms, child: Text(l10n.rightsAcceptTerms)),
          const SizedBox(height: 16),
          EkoGroup(children: [
            EkoListTile(
              key: const Key('rights-legal-info'),
              icon: Icons.menu_book_outlined,
              title: l10n.rightsLegalInfo,
              onTap: () => _push(context, legalInfoBuilder ?? (_) => const LegalInfoScreen()),
            ),
            EkoListTile(
              key: const Key('rights-consent'),
              icon: Icons.privacy_tip_outlined,
              title: l10n.rightsConsent,
              onTap: () => _push(context, consentBuilder ?? (_) => const PrivacyConsentScreen()),
            ),
            EkoListTile(
              key: const Key('rights-sign-out'),
              icon: Icons.logout_rounded,
              title: l10n.profileSignOut,
              onTap: () => onSignOut?.call(),
            ),
            EkoListTile(
              key: const Key('rights-delete'),
              icon: Icons.delete_forever_outlined,
              title: l10n.profileDeleteAccount,
              color: AppColors.danger,
              onTap: () => (onDeleteAccount ?? ProfileScreen.deleteAccountFlow)(context),
            ),
          ]),
        ]),
      ),
    );
  }
}
