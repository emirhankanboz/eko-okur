import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api.dart';
import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../services/repo.dart';
import '../../services/session.dart';
import '../share/share_content.dart';
import '../share/share_sheet.dart';
import '../../core/content_l10n.dart';
import '../../core/l10n.dart';

/// Talep belgesinden ödül simge anahtarı (bag/tree/pet). Eski taleplerde `rewardIcon` yoksa kimlikten tahmin edilir.
String? claimIconKey(Map<String, dynamic> c) {
  final icon = c['rewardIcon'];
  if (icon is String && icon.isNotEmpty) return icon;
  return switch (c['rewardId']) {
    'cloth_bag' => 'bag',
    'tree' => 'tree',
    'pet_food' => 'pet',
    _ => null,
  };
}

/// Talep kartında gösterilecek ödül adı. Talep belgesi (geçmiş kayıt) DEĞİŞTİRİLMEZ: Türkçede talep
/// anındaki özgün ad, İngilizcede ödülün güncel `name_en` alanı (yoksa özgün ad) gösterilir.
String claimRewardName(Map<String, dynamic> c, Map<String, dynamic>? reward, AppLocalizations l) {
  if (isEnglishUi(l)) {
    final en = reward?['name_en'];
    if (en is String && en.trim().isNotEmpty) return en;
  }
  final original = c['rewardName'];
  return original is String && original.isNotEmpty ? original : l.marketRewardFallbackName;
}

class ClaimStatusStyle {
  final String label;
  final Color color;
  final IconData icon;
  const ClaimStatusStyle(this.label, this.color, this.icon);

  /// Durum kimlikleri değişmedi; etiket seçili dilde ([l10n] verilmezse Türkçe).
  static ClaimStatusStyle of(String status, [AppLocalizations? l10n]) {
    final l = l10n ?? templateL10n;
    return switch (status) {
      'completed' => ClaimStatusStyle(l.claimStatusCompleted, AppColors.accent, Icons.check_circle_rounded),
      'rejected' => ClaimStatusStyle(l.claimStatusRejected, AppColors.danger, Icons.cancel_rounded),
      'cancelled' => ClaimStatusStyle(l.claimStatusCancelled, AppColors.textSecondary, Icons.block_rounded),
      _ => ClaimStatusStyle(l.claimStatusAwaiting, AppColors.warning, Icons.schedule_rounded),
    };
  }
}

/// Başarılı ödül talebinden sonra gösterilen bilgilendirme penceresi (tüm ödül türleri). Teslimat iletişimi
/// e-postayla ELLE yapılır; bu pencere otomatik e-posta GÖNDERMEZ. Renkler tema paletinden (açık/koyu uyumlu).
Future<void> showClaimSuccessDialog(BuildContext context) {
  final l10n = context.l10n;
  return showDialog<void>(
    context: context,
    builder: (c) => AlertDialog(
      key: const ValueKey('claim-success-dialog'),
      icon: IconBadge(icon: Icons.mark_email_read_rounded, color: AppColors.accent, size: 56),
      title: Text(l10n.marketClaimSuccessTitle, textAlign: TextAlign.center),
      content: Text(
        l10n.marketClaimSuccessBody,
        textAlign: TextAlign.center,
        style: TextStyle(color: AppColors.textSecondary, fontSize: 14.5, height: 1.45),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      actions: [
        FilledButton(
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(46),
            backgroundColor: AppColors.primary,
            foregroundColor: AppColors.onPrimary,
          ),
          onPressed: () => Navigator.pop(c),
          child: Text(l10n.commonOk),
        ),
      ],
    ),
  );
}

class MarketScreen extends StatelessWidget {
  const MarketScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppSession>();
    final l10n = context.l10n;
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.navMarket),
          actions: [Padding(padding: const EdgeInsets.only(right: 16), child: XpChip(xp: s.spendableXp))],
          bottom: TabBar(tabs: [Tab(text: l10n.marketTabRewards), Tab(text: l10n.marketTabOrders)]),
        ),
        body: TabBarView(children: [_Rewards(), _Claims(uid: s.uid!)]),
      ),
    );
  }
}

class _Rewards extends StatelessWidget {
  const _Rewards();
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppSession>();
    final l10n = context.l10n;
    return StreamBuilder(
      stream: Repo.rewards(),
      builder: (context, snap) {
        if (snap.hasError) return ErrorText(snap.error!);
        if (!snap.hasData) return const LoadingView();
        final docs = [...snap.data!.docs]
          ..sort((a, b) => ((a.data()['order'] as num?) ?? 99).compareTo((b.data()['order'] as num?) ?? 99));
        return ListView(padding: const EdgeInsets.fromLTRB(20, 16, 20, 32), children: [
          _BalanceCard(spendable: s.spendableXp, total: s.totalXp),
          if (!s.emailVerified) ...[
            const SizedBox(height: 12),
            EkoCard(
              color: AppColors.warningSoft,
              borderColor: Colors.transparent,
              child: Row(children: [
                Icon(Icons.mark_email_unread_outlined, color: AppColors.warning),
                const SizedBox(width: 10),
                Expanded(child: Text(l10n.marketVerifyEmailBanner)),
              ]),
            ),
          ],
          SectionTitle(l10n.marketTabRewards, subtitle: l10n.marketRewardsSubtitle),
          if (docs.isEmpty) EmptyState(icon: Icons.storefront_outlined, title: l10n.marketNoRewards),
          for (final d in docs)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: RedeemableRewardCard(
                  id: d.id, data: d.data(), balance: s.spendableXp, emailVerified: s.emailVerified),
            ),
        ]);
      },
    );
  }
}

class _BalanceCard extends StatelessWidget {
  final int spendable;
  final int total;
  const _BalanceCard({required this.spendable, required this.total});
  @override
  Widget build(BuildContext context) {
    return EkoCard(
      elevated: true,
      padding: const EdgeInsets.all(20),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(context.l10n.marketSpendableBalance,
                style: TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text(context.l10n.commonXp(fmtNum(context, spendable)), style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 6),
            Text(context.l10n.marketTotalEarned(fmtNum(context, total)),
                style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
          ]),
        ),
        IconBadge(icon: Icons.bolt_rounded, color: AppColors.gold, size: 52),
      ]),
    );
  }
}

/// Ödül kartı + güvenli talep akışı:
/// - Buton istek sürerken kilitlenir (çift tıklama).
/// - Aynı deneme için aynı `requestId` kullanılır; bağlantı hatasında tekrar denenirse sunucu
///   ilk sonucu döndürür, XP iki kez düşmez.
class RedeemableRewardCard extends StatefulWidget {
  final String id;
  final Map<String, dynamic> data;
  final int balance;

  /// E-posta doğrulanmamışsa talep butonu kapalıdır ve sunucuya istek GÖNDERİLMEZ. Asıl kontrol sunucudadır
  /// (`redeemReward`, kimlik belirtecindeki `email_verified`); bu yalnızca istemci tarafı ön engeldir.
  final bool emailVerified;

  /// Testlerde sunucu çağrısını değiştirmek için.
  final Future<Map<String, dynamic>> Function(Map<String, dynamic> payload)? redeem;
  const RedeemableRewardCard(
      {super.key, required this.id, required this.data, required this.balance, this.emailVerified = true, this.redeem});

  @override
  State<RedeemableRewardCard> createState() => _RedeemableRewardCardState();
}

class _RedeemableRewardCardState extends State<RedeemableRewardCard> {
  bool _busy = false;
  String? _attemptId;

  Future<void> _redeem() async {
    if (_busy || !widget.emailVerified) return;
    final price = (widget.data['priceXp'] as num).toInt();
    final l10n = context.l10n;
    final ok = await confirmDialog(
      context,
      localizedField(widget.data, 'name', l10n) ?? l10n.marketRewardFallbackName,
      '${l10n.marketRedeemConfirm(fmtNum(context, price))}'
          '${widget.id == 'cloth_bag' ? '\n\n${l10n.marketBagDeliveryNote}' : ''}',
      confirm: l10n.marketClaimButton,
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    _attemptId ??= Api.newRequestId();
    final payload = {'rewardId': widget.id, 'requestId': _attemptId};
    try {
      final r = await (widget.redeem ?? (p) => Api.call('redeemReward', p))(payload);
      _attemptId = null;
      // Yalnızca sunucu talebi oluşturup sonuç döndürdüğünde (tüm ödül türleri). Hata yollarında gösterilmez.
      // Beklenmez: buton kilidi (finally) pencere açılırken kalkar.
      if (mounted && r['claimId'] != null) unawaited(showClaimSuccessDialog(context));
    } on AppException catch (e) {
      // Bağlantı hatasında aynı istek kimliği korunur (tekrar denemede çift düşüş olmaz).
      if (e.code != 'network' && e.code != 'unavailable' && e.code != 'deadline-exceeded') _attemptId = null;
      if (mounted) showSnack(context, authErrorMessage(e, context.l10n), error: true);
    } catch (e) {
      if (mounted) showSnack(context, authErrorMessage(e, context.l10n), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final price = (data['priceXp'] as num?)?.toInt() ?? 0;
    final stock = data['stock'] as num?;
    final outOfStock = stock != null && stock <= 0;
    final affordable = widget.balance >= price;
    final icon = rewardIcons[data['icon']] ?? Icons.card_giftcard_rounded;
    final l10n = context.l10n;
    return EkoCard(
      padding: const EdgeInsets.all(18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          IconBadge(icon: icon, color: AppColors.accent, size: 52),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(localizedField(data, 'name', context.l10n) ?? '', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 2),
              // Yer yettiğinde görünüm aynı; dar ekran/büyük yazıda taşmak yerine "…" ile kısalır.
              Row(children: [
                Icon(Icons.bolt_rounded, size: 16, color: AppColors.gold),
                Flexible(
                  child: Text(l10n.commonXp(fmtNum(context, price)),
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.text, fontWeight: FontWeight.w800)),
                ),
                if (stock != null) ...[
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(outOfStock ? '· ${l10n.marketOutOfStock}' : '· ${l10n.marketStock('$stock')}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: outOfStock ? AppColors.danger : AppColors.textMuted, fontSize: 12)),
                  ),
                ],
              ]),
            ]),
          ),
        ]),
        if (localizedField(data, 'description', context.l10n)?.isNotEmpty == true) ...[
          const SizedBox(height: 12),
          Text(localizedField(data, 'description', context.l10n)!, style: TextStyle(color: AppColors.textSecondary, fontSize: 13.5)),
        ],
        const SizedBox(height: 14),
        if (!affordable && !outOfStock) ...[
          ProgressBar(value: widget.balance / (price == 0 ? 1 : price), height: 6, color: AppColors.gold),
          const SizedBox(height: 6),
          Text(l10n.marketXpNeeded(fmtNum(context, price - widget.balance)),
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          const SizedBox(height: 10),
        ],
        FilledButton(
          onPressed: outOfStock || !affordable || !widget.emailVerified || _busy ? null : _redeem,
          child: _busy
              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
              : Text(outOfStock
                  ? l10n.marketOutOfStock
                  : (!affordable
                      ? l10n.marketNotEnoughXp
                      : (widget.emailVerified ? l10n.marketClaimButton : l10n.marketVerifyEmailFirst))),
        ),
      ]),
    );
  }
}

class _Claims extends StatelessWidget {
  final String uid;
  const _Claims({required this.uid});
  @override
  Widget build(BuildContext context) {
    return StreamBuilder(
      stream: Repo.myClaims(uid),
      builder: (context, snap) {
        if (snap.hasError) return ErrorText(snap.error!);
        if (!snap.hasData) return const LoadingView();
        final docs = snap.data!.docs;
        if (docs.isEmpty) {
          return EmptyState(
            icon: Icons.receipt_long_outlined,
            title: context.l10n.marketNoOrdersTitle,
            subtitle: context.l10n.marketNoOrdersSubtitle,
          );
        }
        // Ödül adlarının İngilizcesi için güncel ödül belgeleri; yüklenemezse özgün ad gösterilir.
        return StreamBuilder(
          stream: Repo.allRewards(),
          builder: (context, rs) {
            final rewards = {for (final d in rs.data?.docs ?? const []) d.id: d.data()};
            return ListView.separated(
              padding: const EdgeInsets.all(20),
              itemCount: docs.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (_, i) {
                final c = docs[i].data();
                return ClaimCard(data: c, reward: rewards[c['rewardId']]);
              },
            );
          },
        );
      },
    );
  }
}

class ClaimCard extends StatelessWidget {
  final Map<String, dynamic> data;

  /// Talebin ödülünün güncel belgesi (isteğe bağlı; yalnızca ad çevirisi için).
  final Map<String, dynamic>? reward;
  const ClaimCard({super.key, required this.data, this.reward});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppSession>();
    final c = data;
    final status = c['status'] as String? ?? 'pending';
    final l10n = context.l10n;
    final st = ClaimStatusStyle.of(status, l10n);
    final date = tsToDate(c['createdAt']);
    final iconKey = claimIconKey(c);
    final share = ShareContent.reward(
      l10n: l10n,
      status: status,
      rewardName: claimRewardName(c, reward, l10n),
      icon: iconKey,
      displayName: s.displayName,
      username: s.username,
      date: tsToDate(status == 'completed' ? (c['handledAt'] ?? c['createdAt']) : c['createdAt']),
    );
    return EkoCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          IconBadge(icon: rewardIcons[iconKey] ?? Icons.card_giftcard_rounded, color: AppColors.accent, size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(claimRewardName(c, reward, l10n), style: const TextStyle(fontWeight: FontWeight.w800)),
              Text(
                '${l10n.commonXp(fmtNum(context, (c['priceXp'] as num?) ?? 0))}${date != null ? ' · ${fmtDate(context, date)}' : ''}',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 12.5),
              ),
            ]),
          ),
          StatusPill(label: st.label, color: st.color, icon: st.icon),
        ]),
        if (status == 'rejected' || c['refunded'] == true) ...[
          const SizedBox(height: 10),
          Text(c['refunded'] == true ? l10n.claimRefunded : l10n.claimRejectedNote,
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
        ],
        if (status == 'pending') ...[
          const SizedBox(height: 10),
          Text(l10n.claimUnderReview, style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
        ],
        if ((c['adminNote'] as String?)?.isNotEmpty == true) ...[
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: AppColors.surfaceAlt, borderRadius: BorderRadius.circular(EkoRadius.sm)),
            child: Text(l10n.claimAdminNote('${c['adminNote']}'), style: const TextStyle(fontSize: 13)),
          ),
        ],
        if (share != null) ...[
          const SizedBox(height: 12),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(42)),
            onPressed: () => showSharePreview(context, share),
            icon: const Icon(Icons.ios_share_rounded, size: 18),
            label: Text(status == 'pending' ? l10n.claimShareMine : l10n.claimShareContribution),
          ),
        ],
      ]),
    );
  }
}
