import '../social/blocked_users_screen.dart';
import 'legal_info_screen.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/account_cleanup.dart';
import '../../core/api.dart';
import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../services/repo.dart';
import '../../services/session.dart';
import '../auth/legal_texts_l10n.dart';
import '../auth/register_screen.dart';
import '../badges/badges_screen.dart';
import '../social/friends_screen.dart';
import 'edit_profile_screen.dart';
import '../../core/l10n.dart';
import '../../core/l10n_labels.dart';

/// Profil: kimlik, hesap ve ayarlar. Çevre Etkim, Görevler ve Sıralama ana sayfadan açılır
/// (aynı işlevi tekrar eden menüler kaldırıldı — DECISIONS.md D-25).
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  void _open(BuildContext c, Widget w) => Navigator.push(c, MaterialPageRoute(builder: (_) => w));

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppSession>();
    final l10n = context.l10n;
    final role = roleById(s.userRole);
    final books = s.bookStats?.active ?? (s.counters['books'] as num?)?.toInt() ?? 0;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.profileTitle)),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 32), children: [
        EkoCard(
          elevated: true,
          padding: const EdgeInsets.all(18),
          child: Row(children: [
            UserAvatar(name: s.displayName, avatarId: s.avatarId, size: 64),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.displayName, style: Theme.of(context).textTheme.titleLarge),
                Text('@${s.username}', style: TextStyle(color: AppColors.textSecondary)),
                const SizedBox(height: 6),
                StatusPill(label: l10n.roleLabel(role.id), color: AppColors.accent, icon: role.icon),
              ]),
            ),
            IconButton(
              tooltip: l10n.profileEditTooltip,
              onPressed: () => _open(context, const EditProfileScreen()),
              icon: const Icon(Icons.edit_outlined),
            ),
          ]),
        ),
        if (!s.emailVerified) ...[const SizedBox(height: 12), const VerifyEmailCard()],
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
              child: StatTile(
                  label: l10n.profileTotalXp, value: fmtNum(context, s.totalXp), icon: Icons.bolt_rounded, color: AppColors.gold)),
          const SizedBox(width: 10),
          Expanded(
            child: StatTile(
                label: l10n.profileBestStreak,
                value: l10n.commonDaysCount(s.bestStreak),
                icon: Icons.local_fire_department_rounded,
                color: AppColors.coral),
          ),
          const SizedBox(width: 10),
          Expanded(child: StatTile(label: l10n.profileBooksStat, value: '$books', icon: Icons.menu_book_rounded)),
        ]),
        SectionTitle(l10n.profileSectionAccount),
        EkoGroup(children: [
          EkoListTile(
              icon: Icons.military_tech_outlined,
              title: l10n.badgesTitle,
              subtitle: l10n.profileBadgesSubtitle(s.badges.length, badgeDefs.length),
              onTap: () => _open(context, const BadgesScreen())),
          StreamBuilder(
            stream: Repo.incomingRequests(s.uid!),
            builder: (context, snap) {
              final hasPending = snap.data?.docs.isNotEmpty ?? false;
              return EkoListTile(
                icon: Icons.group_outlined,
                title: l10n.friendsTitle,
                subtitle: hasPending ? l10n.profilePendingRequest : null,
                trailing: hasPending
                    ? Row(mainAxisSize: MainAxisSize.min, children: [
                        const NotificationDot(),
                        const SizedBox(width: 8),
                        Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
                      ])
                    : null,
                onTap: () => _open(context, const FriendsScreen()),
              );
            },
          ),
          EkoListTile(
              icon: Icons.receipt_long_outlined, title: l10n.ledgerTitle, onTap: () => _open(context, const _LedgerScreen())),
        ]),
        SectionTitle(l10n.profileSectionAppearance),
        const _ThemeSelector(),
        SectionTitle(l10n.profileSectionPrivacy),
        EkoGroup(children: [
          EkoListTile(
              icon: Icons.privacy_tip_outlined, title: l10n.privacyTitle, onTap: () => _open(context, const PrivacyConsentScreen())),
          // T-8: hukuki metinler, hesap silme, destek ve itiraz bilgisi (tek ekran; çevrimdışı okunur).
          EkoListTile(
              key: const Key('profile-legal-info'),
              icon: Icons.menu_book_outlined,
              title: l10n.legalInfoTitle,
              onTap: () => _open(context, const LegalInfoScreen())),
          EkoListTile(
              icon: Icons.block_outlined,
              title: l10n.blockedUsersTitle,
              onTap: () => _open(context, const BlockedUsersScreen())),
          EkoListTile(
            icon: Icons.lock_reset_rounded,
            title: l10n.profileChangePassword,
            onTap: () async {
              final email = s.user?.email;
              if (email == null) return;
              await FirebaseAuth.instance.setLanguageCode(authEmailLanguageCode(l10n));
              await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
              if (context.mounted) showSnack(context, l10n.profilePasswordLinkSent(email));
            },
          ),
          EkoListTile(
            icon: Icons.logout_rounded,
            title: l10n.profileSignOut,
            onTap: () async {
              if (await confirmDialog(context, l10n.profileSignOut, l10n.profileSignOutConfirm,
                  confirm: l10n.commonSignOutShort)) {
                await s.signOut();
              }
            },
          ),
          EkoListTile(
            icon: Icons.delete_forever_outlined,
            title: l10n.profileDeleteAccount,
            color: AppColors.danger,
            onTap: () => deleteAccountFlow(context),
          ),
        ]),
        const SizedBox(height: 16),
        Center(child: Text(s.user?.email ?? '', style: TextStyle(color: AppColors.textMuted, fontSize: 12))),
      ]),
    );
  }

  /// Hesap silme akışı (yeniden kimlik doğrulama + sunucu silmesi). K4: temel haklar ekranından da kullanılır.
  static Future<void> deleteAccountFlow(BuildContext context) async {
    // Hesap silinince bu ekran ağaçtan kalkar; metinler baştan alınır.
    final l10n = context.l10n;
    final pw = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l10n.deleteAccountTitle),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(l10n.deleteAccountBody),
          const SizedBox(height: 12),
          TextField(controller: pw, obscureText: true, decoration: InputDecoration(labelText: l10n.authPasswordLabel)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l10n.commonCancel)),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger, minimumSize: const Size(100, 44)),
            onPressed: () => Navigator.pop(c, true),
            child: Text(l10n.deleteAccountConfirm),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.email == null) return;
    // Hesap silinince bu ekran ağaçtan kalkacağı için navigator/messenger önceden alınır.
    final nav = Navigator.of(context, rootNavigator: true);
    final messenger = ScaffoldMessenger.of(context);
    showDialog(context: context, barrierDismissible: false, builder: (_) => const LoadingView());
    final uid = user.uid;
    try {
      await user.reauthenticateWithCredential(EmailAuthProvider.credential(email: user.email!, password: pw.text));
      await user.getIdToken(true);
      // Cihaz önbelleği temizliği (account_cleanup.dart): sunucu çağrısından ÖNCE işaret; sonuç belirsizse
      // (ağ koptu) hesabın silinip silinmediği denetlenir; kesin başarısızlıkta önbelleğe dokunulmaz.
      await AccountDataCleanup.markDeleting(uid);
      try {
        await Api.call('deleteAccount');
      } catch (e) {
        final code = e is AppException ? e.code : null;
        if (AccountDataCleanup.isDefiniteFailure(code) || !await AccountDataCleanup.resolveUncertain(uid)) {
          if (AccountDataCleanup.isDefiniteFailure(code)) await AccountDataCleanup.clearMarker();
          rethrow;
        }
      }
      await AccountDataCleanup.markDeleted(uid);
      await FirebaseAuth.instance.signOut();
      nav.popUntil((r) => r.isFirst);
      messenger.showSnackBar(SnackBar(content: Text(l10n.deleteAccountDone)));
      // Ekranlar ve dinleyiciler kapandıktan sonra (çıkış + giriş ekranına dönüş) önbellek temizlenir. Başarısız
      // olursa işaret kalır ve uygulamanın bir sonraki açılışında Firestore kullanılmadan önce yeniden denenir.
      await WidgetsBinding.instance.endOfFrame;
      await AccountDataCleanup.clearNow();
    } catch (e) {
      nav.pop();
      messenger.showSnackBar(SnackBar(content: Text(authErrorMessage(e, l10n))));
    }
  }
}

/// Profildeki "E-posta adresin doğrulanmadı" kartı.
///
/// Kök neden (2026-11-27): kart `const` oluşturuluyor ve renklerini statik [AppColors]'tan alıyordu, ama
/// temaya bağımlılık kaydetmiyordu. Tema değişince Flutter bu const alt ağacı yeniden çizmediği için
/// arka plan/kenar/başlık ESKİ paletten kalıyor; gövde metni ve butonlar ise (temadan miras aldıkları için)
/// yeni temayı alıyordu → koyudan açığa geçişte koyu kart üzerinde koyu metin (kontrast ~1.05:1).
/// Çözüm: renkler [Theme.of] ile etkin temanın paletinden okunur (bu çağrı aynı zamanda tema
/// değişiminde yeniden çizilmeyi garanti eder) ve tüm metin/buton renkleri açıkça verilir.
/// Gönderme/doğrulama işlevleri DEĞİŞMEDİ.
class VerifyEmailCard extends StatefulWidget {
  const VerifyEmailCard({super.key});
  @override
  State<VerifyEmailCard> createState() => _VerifyEmailCardState();
}

class _VerifyEmailCardState extends State<VerifyEmailCard> {
  bool _busy = false;
  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final p = EkoPalette.of(Theme.of(context).brightness);
    // Açık temada uyarı rengi beyaz üzerinde 3.98:1 (normal metin için AA eşiği 4.5) → başlık metni
    // ana metin renginde; uyarı vurgusu kenarlık ve ikonla korunur. Butonlar temanın TextButton rengi
    // (brandStrong) ile açıkça verilir: açıkta 7.6:1, koyuda 9.7:1.
    final buttonStyle = TextButton.styleFrom(foregroundColor: p.brandStrong);
    return EkoCard(
      color: p.surface,
      borderColor: p.warning,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.mark_email_unread_outlined, size: 20, color: p.warning),
          const SizedBox(width: 8),
          Expanded(
            child: Text(l10n.verifyEmailTitle,
                key: const ValueKey('verify-email-title'),
                style: TextStyle(fontWeight: FontWeight.w800, color: p.text)),
          ),
        ]),
        const SizedBox(height: 4),
        Text(l10n.verifyEmailBody, key: const ValueKey('verify-email-body'), style: TextStyle(color: p.text)),
        const SizedBox(height: 8),
        // Wrap: yer yettiğinde önceki Row ile aynı görünüm; dar ekran/büyük yazıda taşmak yerine alt satıra iner.
        Wrap(children: [
          TextButton(
            key: const ValueKey('verify-email-resend'),
            style: buttonStyle,
            onPressed: _busy
                ? null
                : () async {
                    setState(() => _busy = true);
                    try {
                      await FirebaseAuth.instance.setLanguageCode(authEmailLanguageCode(l10n));
                      await FirebaseAuth.instance.currentUser?.sendEmailVerification();
                      if (context.mounted) showSnack(context, l10n.verifyEmailSent);
                    } catch (e) {
                      if (context.mounted) showSnack(context, authErrorMessage(e, l10n), error: true);
                    } finally {
                      if (mounted) setState(() => _busy = false);
                    }
                  },
            child: Text(l10n.verifyEmailResend),
          ),
          TextButton(
            key: const ValueKey('verify-email-done'),
            style: buttonStyle,
            onPressed: () async {
              final s = context.read<AppSession>();
              await s.reloadUser();
              if (context.mounted && !s.emailVerified) showSnack(context, l10n.verifyEmailNotYet);
            },
            child: Text(l10n.verifyEmailDone),
          ),
        ]),
      ]),
    );
  }
}

class _LedgerScreen extends StatelessWidget {
  const _LedgerScreen();

  /// Kategori kimlikleri (users/{uid}/ledger.category) değişmedi; yalnızca etiketler yerelleştirildi.
  static String _label(AppLocalizations l10n, String? category) => switch (category) {
        'book' => l10n.ledgerCategoryBook,
        'eco' => l10n.ledgerCategoryEco,
        'quiz' => l10n.ledgerCategoryQuiz,
        'game' => l10n.gameWasteHunterName,
        'quest' => l10n.ledgerCategoryQuest,
        'market' => l10n.navMarket,
        _ => category ?? '',
      };

  @override
  Widget build(BuildContext context) {
    AppColors.watch(context); // açık/koyu değişiminde yeniden çizilir (önbellekli sayfa / const)
    final uid = context.watch<AppSession>().uid!;
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.ledgerTitle)),
      body: StreamBuilder(
        stream: Repo.ledger(uid),
        builder: (context, snap) {
          if (snap.hasError) return ErrorText(snap.error!);
          if (!snap.hasData) return const LoadingView();
          final docs = snap.data!.docs;
          if (docs.isEmpty) return EmptyState(icon: Icons.receipt_long_outlined, title: l10n.ledgerEmpty);
          return ListView.builder(
            itemCount: docs.length,
            itemBuilder: (_, i) {
              final e = docs[i].data();
              final amt = (e['amount'] as num?)?.toInt() ?? 0;
              final date = tsToDate(e['createdAt']);
              final reason = e['reason'] as String? ?? '';
              return ListTile(
                title: Text(reason.startsWith('refund')
                    ? l10n.ledgerRefund
                    : reason.startsWith('revoke:')
                        ? l10n.ledgerBookRevoked // kitap silmesinde XP geri alma: yönetici veya kullanıcı (2026-11-28)
                        : _label(l10n, e['category'] as String?)),
                subtitle: date != null ? Text(fmtDate(context, date)) : null,
                trailing: Text(amt > 0 ? '+$amt' : '$amt',
                    style: TextStyle(fontWeight: FontWeight.w800, color: amt >= 0 ? AppColors.accent : AppColors.danger)),
              );
            },
          );
        },
      ),
    );
  }
}

/// Gizlilik ve KVKK/açık rıza ekranı. K4 (2026-12-03): koşulları kabul etmemiş kullanıcının temel haklar ekranından da
/// açılır (rızayı geri çekme hakkı); bu yüzden dışa açıktır.
class PrivacyConsentScreen extends StatefulWidget {
  const PrivacyConsentScreen({super.key});
  @override
  State<PrivacyConsentScreen> createState() => _PrivacyScreenState();
}

class _PrivacyScreenState extends State<PrivacyConsentScreen> {
  bool _busy = false;
  @override
  Widget build(BuildContext context) {
    AppColors.watch(context); // açık/koyu değişiminde yeniden çizilir (önbellekli sayfa / const)
    final s = context.watch<AppSession>();
    final l10n = context.l10n;
    final consent = (s.profile?['consents'] as Map?)?['explicitConsent'] == true;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.privacyTitle)),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        EkoCard(
          onTap: () => ProfileConsentFields.showText(context, (l) => l.legalNoticeTitle, kvkkNoticeFor),
          child: Row(children: [
            Icon(Icons.description_outlined, color: AppColors.accent),
            const SizedBox(width: 12),
            Expanded(child: Text(l10n.privacyReadNotice)),
          ]),
        ),
        const SizedBox(height: 12),
        EkoCard(
          child: SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: consent,
            onChanged: _busy
                ? null
                : (v) async {
                    setState(() => _busy = true);
                    try {
                      // Anahtarın değiştirildiği andaki metin dili kaydedilir (dil değişimi çağrı yapmaz).
                      await Api.call('updateConsent', {
                        'explicitConsent': v,
                        'explicitConsentLanguage': legalTextLanguage(l10n),
                      });
                    } catch (e) {
                      if (context.mounted) showSnack(context, authErrorMessage(e, l10n), error: true);
                    } finally {
                      if (mounted) setState(() => _busy = false);
                    }
                  },
            title: Text(l10n.privacyConsentToggle),
            subtitle: GestureDetector(
              onTap: () => ProfileConsentFields.showText(context, (l) => l.legalConsentTitle, explicitConsentFor),
              child: Text(l10n.consentReadText, style: TextStyle(color: AppColors.accent)),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          l10n.privacyFooter,
          style: TextStyle(color: AppColors.textSecondary),
        ),
      ]),
    );
  }
}

/// Tema tercihi: Sistem / Açık / Koyu (kalıcı).
class _ThemeSelector extends StatelessWidget {
  const _ThemeSelector();
  @override
  Widget build(BuildContext context) {
    final tc = context.watch<ThemeController>();
    return EkoCard(
      padding: const EdgeInsets.all(12),
      child: SizedBox(
        width: double.infinity,
        child: SegmentedButton<ThemeMode>(
          showSelectedIcon: false,
          segments: [
            ButtonSegment(
                value: ThemeMode.system,
                icon: const Icon(Icons.brightness_auto_rounded, size: 18),
                label: Text(context.l10n.themeSystem)),
            ButtonSegment(
                value: ThemeMode.light, icon: const Icon(Icons.light_mode_rounded, size: 18), label: Text(context.l10n.themeLight)),
            ButtonSegment(
                value: ThemeMode.dark, icon: const Icon(Icons.dark_mode_rounded, size: 18), label: Text(context.l10n.themeDark)),
          ],
          selected: {tc.mode},
          onSelectionChanged: (v) => tc.setMode(v.first),
        ),
      ),
    );
  }
}
