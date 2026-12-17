import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/l10n.dart';
import '../../core/legal_config.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../auth/legal_texts_l10n.dart';
import '../auth/legal_versions.dart';
import '../auth/register_screen.dart';

/// Harici bağlantı açıcı (testlerde değiştirilebilir). Yalnızca `LegalConfig`'in ürettiği güvenli adresler verilir.
typedef ExternalOpener = Future<bool> Function(Uri uri);

Future<bool> _defaultOpener(Uri uri) => launchUrl(uri, mode: LaunchMode.externalApplication);

/// T-8 (2026-11-30): Profil > Gizlilik ve Güvenlik > "Hukuki bilgiler ve destek". Tek, sade liste (mevcut EkoGroup/EkoListTile
/// tasarımı). Metinler uygulamaya gömülüdür (çevrimdışı okunur). Yayımlanmamış sayfa ve belirlenmemiş destek adresi
/// pasif "henüz yayımlanmadı" satırı olarak görünür — bozuk bağlantı veya çalışmayan iletişim kanalı GÖSTERİLMEZ.
class LegalInfoScreen extends StatelessWidget {
  final LegalConfig config;
  final String? termsVersion;
  final ExternalOpener opener;
  const LegalInfoScreen({
    super.key,
    this.config = LegalConfig.current,
    this.termsVersion = activeTermsVersion,
    this.opener = _defaultOpener,
  });

  Future<void> _open(BuildContext context, Uri uri) async {
    final l10n = context.l10n;
    // Yalnızca https (hukuki sayfa) ve mailto (destek) — LegalConfig başka şema üretmez; yine de burada da denetlenir.
    if (uri.scheme != 'https' && uri.scheme != 'mailto') return;
    bool ok;
    try {
      ok = await opener(uri);
    } catch (_) {
      ok = false;
    }
    if (!ok && context.mounted) showSnack(context, l10n.legalInfoLinkFailed, error: true);
  }

  /// Pasif satırda ok simgesi yok (tıklanabilir izlenimi verilmez); harici bağlantıda "dışarıda açılır" simgesi.
  static Widget? _trail(bool enabled, {bool external = false}) {
    if (!enabled) return const SizedBox(width: 24);
    return external ? Icon(Icons.open_in_new_rounded, size: 18, color: AppColors.textMuted) : null;
  }

  void _sheet(BuildContext context, String Function(AppLocalizations l) title, String Function(AppLocalizations l) body) =>
      ProfileConsentFields.showText(context, title, body);

  @override
  Widget build(BuildContext context) {
    AppColors.watch(context);
    final l10n = context.l10n;
    final privacyUri = config.pageUri('/gizlilik');
    final deletionUri = config.pageUri('/hesap-silme');
    final mail = config.supportMailUri();
    final termsActive = termsVersion != null;
    String appealBody(AppLocalizations l) =>
        l.legalInfoAppealBody(LegalConfig.appealWindowDays, LegalConfig.appealResponseBusinessDays) +
        (config.supportMailUri() == null
            ? '\n${l.legalInfoAppealSupportPending}'
            : '\n${l.legalInfoAppealSupportContact(config.supportMailUri()!.path)}');
    return Scaffold(
      appBar: AppBar(title: Text(l10n.legalInfoTitle)),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        EkoGroup(children: [
          EkoListTile(
            key: const Key('legal-notice'),
            icon: Icons.description_outlined,
            title: l10n.legalInfoNotice,
            subtitle: l10n.legalInfoOfflineHint,
            onTap: () => _sheet(context, (l) => l.legalNoticeTitle, kvkkNoticeFor),
          ),
          EkoListTile(
            key: const Key('legal-privacy'),
            icon: Icons.policy_outlined,
            title: l10n.legalInfoPrivacyPolicy,
            subtitle: privacyUri == null ? l10n.legalInfoNotPublished : l10n.legalInfoOpensExternally,
            color: privacyUri == null ? AppColors.textMuted : null,
            onTap: privacyUri == null ? null : () => _open(context, privacyUri),
            trailing: _trail(privacyUri != null, external: true),
          ),
          EkoListTile(
            key: const Key('legal-terms'),
            icon: Icons.gavel_rounded,
            title: l10n.legalInfoTerms,
            subtitle: termsActive ? l10n.legalInfoOfflineHint : l10n.legalInfoTermsNotActive,
            color: termsActive ? null : AppColors.textMuted,
            onTap: termsActive ? () => _sheet(context, (l) => l.legalTermsTitle, termsTextFor) : null,
            trailing: _trail(termsActive),
          ),
          EkoListTile(
            key: const Key('legal-deletion'),
            icon: Icons.person_remove_outlined,
            title: l10n.legalInfoDeletion,
            subtitle: l10n.legalInfoOfflineHint,
            onTap: () => _sheet(
              context,
              (l) => l.legalInfoDeletion,
              (l) => l.legalInfoDeletionBody + (deletionUri == null ? '' : '\n$deletionUri'),
            ),
          ),
          EkoListTile(
            key: const Key('legal-support'),
            icon: Icons.support_agent_rounded,
            title: l10n.legalInfoSupport,
            subtitle: mail == null ? l10n.legalInfoSupportMissing : mail.path,
            color: mail == null ? AppColors.textMuted : null,
            onTap: mail == null ? null : () => _open(context, mail),
            trailing: _trail(mail != null, external: true),
          ),
          EkoListTile(
            key: const Key('legal-appeal'),
            icon: Icons.report_gmailerrorred_outlined,
            title: l10n.legalInfoAppeal,
            subtitle: l10n.legalInfoOfflineHint,
            onTap: () => _sheet(context, (l) => l.legalInfoAppeal, appealBody),
          ),
        ]),
      ]),
    );
  }
}
