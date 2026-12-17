import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'api.dart';
import 'constants.dart';
import 'theme.dart';
import 'l10n.dart';
import 'l10n_labels.dart';

/// Seçili dile göre intl yerel ayarı (tr_TR / en_GB). `context.l10n` üzerinden okunduğu için
/// çağıran widget dil değişiminde yeniden çizilir.
String intlLocale(BuildContext context) => context.l10n.localeName.startsWith('en') ? 'en_GB' : 'tr_TR';

/// Sayı (binlik ayırıcı seçili dile göre: 15.000 / 15,000).
String fmtNum(BuildContext context, num n) => NumberFormat.decimalPattern(intlLocale(context)).format(n);

/// Küçük kırmızı bildirim noktası (ör. bekleyen arkadaşlık isteği). Yalnızca varlık/yokluk
/// bildirir, sayı göstermez; [background] altında durduğu yüzeye göre ince bir kenarlık alır.
class NotificationDot extends StatelessWidget {
  final double size;
  final Color? background;
  const NotificationDot({super.key, this.size = 9, this.background});
  @override
  Widget build(BuildContext context) {
    AppColors.watch(context); // çoğunlukla `const` kullanılır → açık/koyu değişiminde yeniden çizilmeli
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.danger,
        shape: BoxShape.circle,
        border: Border.all(color: background ?? AppColors.card, width: size > 7 ? 2 : 1.5),
      ),
    );
  }
}

/// Temel kart: nötr yüzey, ince kenarlık, yumuşak gölge. [tone] ile anlamsal yumuşak arka plan.
class EkoCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? color;
  final Gradient? gradient;
  final Color? borderColor;
  final bool elevated;
  final double radius;
  const EkoCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(EkoSpace.lg),
    this.onTap,
    this.color,
    this.gradient,
    this.borderColor,
    this.elevated = false,
    this.radius = EkoRadius.lg,
  });

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(radius);
    return DecoratedBox(
      decoration: BoxDecoration(borderRadius: r, boxShadow: elevated ? ekoShadow() : null),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: r,
          onTap: onTap,
          child: Ink(
            decoration: BoxDecoration(
              color: gradient == null ? (color ?? AppColors.card) : null,
              gradient: gradient,
              borderRadius: r,
              border: Border.all(color: borderColor ?? AppColors.cardBorder),
            ),
            child: Padding(padding: padding, child: child),
          ),
        ),
      ),
    );
  }
}

/// Anlamsal renkli küçük ikon kutusu (her kartı renklendirmek yerine yalnızca ikon vurgulanır).
class IconBadge extends StatelessWidget {
  final IconData icon;
  final Color color;
  final Color? background;
  final double size;
  const IconBadge({super.key, required this.icon, required this.color, this.background, this.size = 44});
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: background ?? color.withValues(alpha: AppColors.palette.isDark ? 0.16 : 0.12),
          borderRadius: BorderRadius.circular(size * 0.32),
        ),
        child: Icon(icon, color: color, size: size * 0.5),
      );
}

class XpChip extends StatelessWidget {
  final int xp;
  final bool large;
  const XpChip({super.key, required this.xp, this.large = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: large ? 14 : 10, vertical: large ? 8 : 5),
      decoration: BoxDecoration(
        color: AppColors.goldSoft,
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.bolt_rounded, color: AppColors.gold, size: large ? 20 : 16),
        const SizedBox(width: 3),
        Text(
          context.l10n.commonXp(fmtNum(context, xp)),
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontSize: large ? 16 : 13,
                color: AppColors.text,
              ),
        ),
      ]),
    );
  }
}

/// Durum etiketi (Beklemede / Tamamlandı ...).
class StatusPill extends StatelessWidget {
  final String label;
  final Color color;
  final IconData? icon;
  const StatusPill({super.key, required this.label, required this.color, this.icon});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: AppColors.palette.isDark ? 0.18 : 0.12),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 14, color: color), const SizedBox(width: 4)],
          Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 12)),
        ]),
      );
}

class SectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  final String? subtitle;
  const SectionTitle(this.text, {super.key, this.trailing, this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 10),
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(text, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 18)),
            if (subtitle != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(subtitle!, style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
              ),
          ]),
        ),
        if (trailing != null) trailing!,
      ]),
    );
  }
}

/// İkon + başlık + değer içeren küçük istatistik kartı.
class StatTile extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color? color;
  final String? hint;
  const StatTile({super.key, required this.label, required this.value, required this.icon, this.color, this.hint});
  @override
  Widget build(BuildContext context) {
    final c = color ?? AppColors.accent;
    return EkoCard(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: c, size: 20),
        const SizedBox(height: 10),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(value, style: Theme.of(context).textTheme.headlineSmall),
        ),
        const SizedBox(height: 2),
        Text(label, style: TextStyle(color: AppColors.textSecondary, fontSize: 12.5, fontWeight: FontWeight.w600)),
        if (hint != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(hint!, style: TextStyle(color: AppColors.textMuted, fontSize: 11)),
          ),
      ]),
    );
  }
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? action;
  const EmptyState({super.key, required this.icon, required this.title, this.subtitle, this.action});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 24),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 76,
          height: 76,
          decoration: BoxDecoration(color: AppColors.primarySoft, shape: BoxShape.circle),
          child: Icon(icon, size: 34, color: AppColors.accent),
        ),
        const SizedBox(height: 16),
        Text(title, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
        if (subtitle != null) ...[
          const SizedBox(height: 6),
          Text(subtitle!, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
        ],
        if (action != null) ...[const SizedBox(height: 16), action!],
      ]),
    );
  }
}

class LoadingView extends StatelessWidget {
  const LoadingView({super.key});
  @override
  Widget build(BuildContext context) =>
      const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator(strokeWidth: 2.5)));
}

/// Liste/akış yükleme hatası kartı. Ham hata (`'$error'`: Firestore kodu, Console/indeks bağlantısı,
/// proje kimliği, yığın izi) kullanıcıya GÖSTERİLMEZ; [safeErrorMessage] ile seçili dilde güvenli metin
/// gösterilir. Teşhis için ayrıntı yalnızca debug derlemesinde, maskelenerek loglanır.
class ErrorText extends StatelessWidget {
  final Object error;
  const ErrorText(this.error, {super.key});
  @override
  Widget build(BuildContext context) {
    if (kDebugMode) debugPrint('ErrorText: ${redactedErrorForLog(error)}');
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.all(20),
      child: EkoCard(
        color: AppColors.dangerSoft,
        borderColor: Colors.transparent,
        child: Row(children: [
          Icon(Icons.error_outline_rounded, color: AppColors.danger),
          const SizedBox(width: 10),
          Expanded(
            child: Text(safeErrorMessage(error, l10n, fallback: l10n.errorLoadFailed),
                style: TextStyle(color: AppColors.danger)),
          ),
        ]),
      ),
    );
  }
}

class ProgressBar extends StatelessWidget {
  final double value;
  final double height;
  final Color? color;
  const ProgressBar({super.key, required this.value, this.height = 8, this.color});
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(height),
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: value.clamp(0, 1).toDouble()),
          duration: const Duration(milliseconds: 600),
          curve: Curves.easeOutCubic,
          builder: (_, v, __) => LinearProgressIndicator(
            value: v,
            minHeight: height,
            backgroundColor: AppColors.surfaceAlt,
            color: color ?? AppColors.primary,
          ),
        ),
      );
}

/// Ekrana girişte hafif yukarı kayarak beliren içerik (zarif mikro animasyon).
class FadeSlideIn extends StatelessWidget {
  final Widget child;
  final int delayMs;
  const FadeSlideIn({super.key, required this.child, this.delayMs = 0});
  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 420 + delayMs),
      curve: Interval(delayMs / (420 + delayMs), 1, curve: Curves.easeOutCubic),
      builder: (_, v, c) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, (1 - v) * 12), child: c)),
      child: child,
    );
  }
}

/// Liste satırı (profil menüsü vb.).
class EkoListTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final Color? color;
  final Widget? trailing;
  const EkoListTile({super.key, required this.icon, required this.title, this.subtitle, this.onTap, this.color, this.trailing});
  @override
  Widget build(BuildContext context) {
    final c = color ?? AppColors.text;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(EkoRadius.md),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(children: [
          Icon(icon, color: color ?? AppColors.textSecondary, size: 22),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: TextStyle(fontWeight: FontWeight.w600, color: c)),
              if (subtitle != null) Text(subtitle!, style: TextStyle(color: AppColors.textSecondary, fontSize: 12.5)),
            ]),
          ),
          trailing ?? Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
        ]),
      ),
    );
  }
}

/// Kenarlıklı grup kartı içinde ayırıcılı satırlar.
class EkoGroup extends StatelessWidget {
  final List<Widget> children;
  const EkoGroup({super.key, required this.children});
  @override
  Widget build(BuildContext context) => EkoCard(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) Divider(indent: 50, color: AppColors.cardBorder),
            children[i],
          ],
        ]),
      );
}

void showSnack(BuildContext context, String msg, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Row(children: [
        Icon(error ? Icons.error_outline_rounded : Icons.check_circle_outline_rounded,
            color: error ? AppColors.palette.danger : AppColors.palette.brand, size: 20),
        const SizedBox(width: 10),
        Expanded(child: Text(msg)),
      ]),
    ));
}

/// XP kazanımı / görev / rozet sonucunu tek bir mesajda gösterir.
void showRewardResult(BuildContext context, Map<String, dynamic> r, {String? base}) {
  final l10n = context.l10n;
  final parts = <String>[];
  if (base != null) parts.add(base);
  final quests = (r['questRewards'] as List?) ?? const [];
  for (final q in quests) {
    final m = q as Map;
    if ((m['xp'] ?? 0) > 0) parts.add(l10n.rewardQuestCompleted('${m['xp']}'));
  }
  final badges = (r['newBadges'] as List?) ?? const [];
  for (final b in badges) {
    // Rozet adı kimlikten seçili dilde gösterilir (sunucunun Türkçe başlığı yalnızca bilinmeyen kimlikte).
    final m = b as Map;
    final id = '${m['id'] ?? ''}';
    final title = l10n.badgeTitle(id);
    parts.add(l10n.rewardNewBadge(title == id ? '${m['title'] ?? id}' : title));
  }
  if (parts.isNotEmpty) showSnack(context, parts.join('\n'));
}

Future<bool> confirmDialog(BuildContext context, String title, String message,
    {String? confirm, bool danger = false}) async {
  final l10n = context.l10n;
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l10n.commonCancel)),
        FilledButton(
          style: FilledButton.styleFrom(
            minimumSize: const Size(100, 44),
            backgroundColor: danger ? AppColors.danger : AppColors.primary,
            foregroundColor: danger ? Colors.white : AppColors.onPrimary,
          ),
          onPressed: () => Navigator.pop(c, true),
          child: Text(confirm ?? l10n.commonConfirm),
        ),
      ],
    ),
  );
  return r ?? false;
}

// Tarih kalıpları değişmedi (gün ay yıl, 24 saat); yalnızca ay adları seçili dilde.
String fmtDate(BuildContext context, DateTime d) => DateFormat('d MMM y, HH:mm', intlLocale(context)).format(d);
String fmtDay(BuildContext context, DateTime d) => DateFormat('d MMMM y', intlLocale(context)).format(d);

/// Uygulama genelinde kullanılan TEK ortak avatar bileşeni (D-31). [avatarId] geçerliyse
/// (bkz. `isValidAvatarId`) ilgili yerel asset gösterilir; geçersiz/boş/null ise (eski hesap,
/// seçim yapılmamış, bozuk veri) sessizce varsayılan baş harf rozetine döner — asla çökmez,
/// hata göstermez. Firestore'a her gösterimde yeni bir okuma YAPMAZ: [avatarId] çağıran
/// tarafından (zaten elde mevcut bir profil belgesinden) verilir.
class UserAvatar extends StatelessWidget {
  final String name;
  final double size;
  final String? avatarId;
  const UserAvatar({super.key, required this.name, this.size = 48, this.avatarId});

  @override
  Widget build(BuildContext context) {
    final valid = isValidAvatarId(avatarId);
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: valid ? AppColors.surfaceAlt : null,
        gradient: valid
            ? null
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppColors.primary, Color.lerp(AppColors.primary, AppColors.info, 0.55)!],
              ),
        border: Border.all(color: AppColors.card, width: 2),
        boxShadow: ekoShadow(0.6),
      ),
      alignment: Alignment.center,
      child: valid
          ? Image.asset(
              avatarAssetPath(avatarId!),
              width: size,
              height: size,
              fit: BoxFit.cover,
              // Asset beklenmedik şekilde yüklenemezse (ör. bozuk dosya) baş harfe döner.
              errorBuilder: (_, __, ___) => _Initial(name: name, size: size),
            )
          : _Initial(name: name, size: size),
    );
  }
}

class _Initial extends StatelessWidget {
  final String name;
  final double size;
  const _Initial({required this.name, required this.size});
  @override
  Widget build(BuildContext context) {
    final initial = name.trim().isEmpty ? '?' : name.trim().characters.first.toUpperCase();
    return Text(initial, style: TextStyle(fontSize: size * 0.42, color: Colors.white, fontWeight: FontWeight.w800));
  }
}
