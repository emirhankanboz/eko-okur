import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../services/session.dart';
import 'legal_texts_l10n.dart';
import 'legal_versions.dart';
import 'register_screen.dart';

/// T-2 (2026-11-30): yeniden bilgilendirme ekranını KENDİLİĞİNDEN gösterme anahtarı — KAPALI.
/// Yeni bir aydınlatma / koşul / açık rıza sürümü hukukçu onayıyla yürürlüğe alınırken (sunucuda `ACTIVE_LEGAL` ve
/// `legal_versions.dart` ile BİRLİKTE) açılır. Kapalıyken `LegalUpdateGate` hiçbir şey yapmaz (mevcut kullanıcılar görmez).
const legalUpdatePromptEnabled = false;

typedef LegalCall = Future<Map<String, dynamic>> Function(String name, Map<String, dynamic> data);

/// Yeniden bilgilendirme ekranı. Üç işlem AYRIDIR: aydınlatma = "bilgilendirildim" (onay/rıza değil), koşullar = kabul,
/// açık rıza = İSTEĞE BAĞLI (verilmemesi hiçbir özelliği engellemez). Yalnızca DEĞİŞEN belgeler gösterilir; kutular varsayılan
/// işaretsiz; metinler uygulama içinde (çevrimdışı). Sunucu yalnızca yürürlükteki sürümü kabul eder (`acknowledgeLegalUpdate`,
/// idempotent). Adımlar sırayla gönderilir; başarılı adım yeniden denemede TEKRAR gönderilmez → ağ hatasında çift/yanlış kayıt
/// oluşmaz. "Daha sonra" ekranı kapatır: erişim politikası hukukçu kararına bırakıldı (zorunlu hesap engeli YOK); kullanıcı
/// hesabını silebilir ve rızasını Profil'den geri çekebilir.
class LegalUpdateScreen extends StatefulWidget {
  final LegalPending pending;
  final String noticeVersion;
  final String? termsVersion;
  final String consentVersion;
  final LegalCall? call;

  /// K4 (2026-12-03): ZORUNLU koşul kabulü kipi (`TermsGate`). Ekran kapatılamaz; "Daha sonra" yerine "Şimdi değil"
  /// ([onNotNow] → temel haklar ekranı). Başarılı kabulden sonra ekran kendini KAPATMAZ: kapı, sunucunun yazdığı
  /// `consents.termsSeq` profil akışına yansıyınca açılır (kabul yalnızca sunucu kaydıyla geçerli sayılır).
  final bool blocking;
  final VoidCallback? onNotNow;
  const LegalUpdateScreen({
    super.key,
    required this.pending,
    this.noticeVersion = activeKvkkNoticeVersion,
    this.termsVersion = activeTermsVersion,
    this.consentVersion = activeExplicitConsentVersion,
    this.call,
    this.blocking = false,
    this.onNotNow,
  });

  @override
  State<LegalUpdateScreen> createState() => _LegalUpdateScreenState();
}

class _LegalUpdateScreenState extends State<LegalUpdateScreen> {
  bool _notice = false;
  bool _terms = false;
  bool _consent = false;
  String? _noticeLang, _termsLang, _consentLang;
  bool _busy = false;
  final _done = <String>{};

  bool get _canSubmit =>
      !_busy && (!widget.pending.noticeUpdate || _notice) && (!widget.pending.termsUpdate || _terms);

  Future<void> _submit() async {
    final l10n = context.l10n;
    final call = widget.call ?? Api.call;
    setState(() => _busy = true);
    try {
      if (widget.pending.noticeUpdate && !_done.contains('notice')) {
        await call('acknowledgeLegalUpdate', {
          'document': 'kvkkNotice',
          'version': widget.noticeVersion,
          if (_noticeLang != null) 'language': _noticeLang,
        });
        _done.add('notice');
      }
      if (widget.pending.termsUpdate && widget.termsVersion != null && !_done.contains('terms')) {
        await call('acknowledgeLegalUpdate', {
          'document': 'terms',
          'version': widget.termsVersion,
          if (_termsLang != null) 'language': _termsLang,
        });
        _done.add('terms');
      }
      // Açık rıza YALNIZCA kullanıcı işaretlediyse verilir; işaretlenmezse hiçbir çağrı yapılmaz (önceki karar olduğu gibi
      // kalır, yeni sürüm için rıza verilmemiş olur). Geri çekme her zaman Profil > KVKK ve Açık Rıza'dan.
      if (widget.pending.consentReview && _consent && !_done.contains('consent')) {
        await call('updateConsent', {'explicitConsent': true, if (_consentLang != null) 'explicitConsentLanguage': _consentLang});
        _done.add('consent');
      }
      if (mounted && !widget.blocking) Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      final reason = e is AppException ? e.reason : null;
      final code = e is AppException ? e.code : null;
      if (reason == 'legalVersionOutdated') {
        // Sunucudaki yürürlükteki sürüm bu uygulamadakinden farklı: eski uygulama sürümü.
        showSnack(context, l10n.termsAppOutdated, error: true);
      } else if (code == 'network' || code == 'unavailable' || code == 'deadline-exceeded') {
        // Çevrimdışı: metinler okunabilir ama kabul sunucu kaydı olmadan GEÇERLİ SAYILMAZ.
        showSnack(context, l10n.termsAcceptOffline, error: true);
      } else {
        showSnack(context, '${l10n.legalUpdateFailed} ${authErrorMessage(e, l10n)}', error: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _section({
    required Key key,
    required String title,
    required String body,
    required String checkbox,
    required bool value,
    required ValueChanged<bool> onChanged,
    required VoidCallback onRead,
    bool optional = false,
  }) {
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: EkoCard(
        key: key,
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(body, style: TextStyle(color: AppColors.textSecondary)),
          TextButton(onPressed: onRead, child: Text(l10n.consentReadText)),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: value,
            onChanged: _busy ? null : (v) => onChanged(v ?? false),
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(checkbox),
            subtitle: optional ? Text(l10n.legalUpdateConsentOptional) : null,
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    AppColors.watch(context);
    final l10n = context.l10n;
    final p = widget.pending;
    return Scaffold(
      appBar: AppBar(title: Text(widget.blocking ? l10n.termsGateTitle : l10n.legalUpdateTitle), automaticallyImplyLeading: false),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(20), children: [
          Text(widget.blocking ? l10n.termsGateBody : l10n.legalUpdateIntro, key: const Key('legal-update-intro')),
          if (p.noticeUpdate)
            _section(
              key: const Key('legal-update-notice'),
              title: l10n.legalNoticeTitle,
              body: l10n.legalUpdateNoticeBody(widget.noticeVersion),
              checkbox: l10n.legalUpdateNoticeCheckbox,
              value: _notice,
              onChanged: (v) => setState(() {
                _notice = v;
                _noticeLang = v ? legalTextLanguage(l10n) : null;
              }),
              onRead: () => ProfileConsentFields.showText(context, (l) => l.legalNoticeTitle, kvkkNoticeFor),
            ),
          if (p.termsUpdate && widget.termsVersion != null)
            _section(
              key: const Key('legal-update-terms'),
              title: l10n.legalTermsTitle,
              body: l10n.legalUpdateTermsBody(widget.termsVersion!),
              checkbox: l10n.consentTermsCheckbox,
              value: _terms,
              onChanged: (v) => setState(() {
                _terms = v;
                _termsLang = v ? legalTextLanguage(l10n) : null;
              }),
              onRead: () => ProfileConsentFields.showText(context, (l) => l.legalTermsTitle, termsTextFor),
            ),
          if (p.consentReview)
            _section(
              key: const Key('legal-update-consent'),
              title: l10n.legalConsentTitle,
              body: l10n.legalUpdateConsentBody(widget.consentVersion),
              checkbox: l10n.consentExplicitCheckbox,
              value: _consent,
              optional: true,
              onChanged: (v) => setState(() {
                _consent = v;
                _consentLang = legalTextLanguage(l10n);
              }),
              onRead: () => ProfileConsentFields.showText(context, (l) => l.legalConsentTitle, explicitConsentFor),
            ),
          const SizedBox(height: 16),
          FilledButton(
            key: const Key('legal-update-submit'),
            onPressed: _canSubmit ? _submit : null,
            child: _busy
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : Text(l10n.legalUpdateContinue),
          ),
          if (widget.blocking)
            TextButton(
              key: const Key('terms-gate-not-now'),
              onPressed: _busy ? null : widget.onNotNow,
              child: Text(l10n.termsGateNotNow),
            )
          else
            TextButton(
              key: const Key('legal-update-later'),
              onPressed: _busy ? null : () => Navigator.of(context).pop(false),
              child: Text(l10n.legalUpdateLater),
            ),
          Text(l10n.legalUpdateRights, style: TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
        ]),
      ),
    );
  }
}

/// Ana kabuğu saran, yeniden bilgilendirmeyi (yalnızca anahtar AÇIKKEN ve bekleyen işlem varsa) oturum başına bir kez gösteren
/// ince katman. `legalUpdatePromptEnabled = false` iken çocuğu aynen döndürür (hiçbir şey okumaz, hiçbir şey göstermez).
class LegalUpdateGate extends StatefulWidget {
  final Widget child;
  final bool enabled;
  const LegalUpdateGate({super.key, required this.child, this.enabled = legalUpdatePromptEnabled});
  @override
  State<LegalUpdateGate> createState() => _LegalUpdateGateState();
}

class _LegalUpdateGateState extends State<LegalUpdateGate> {
  bool _shown = false;

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    final consents = (context.watch<AppSession>().profile?['consents'] as Map?)?.cast<String, dynamic>();
    final pending = consents == null ? null : legalPendingFor(consents);
    if (!_shown && pending != null && !pending.isEmpty) {
      _shown = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => LegalUpdateScreen(pending: pending), fullscreenDialog: true));
      });
    }
    return widget.child;
  }
}
