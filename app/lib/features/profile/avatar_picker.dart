import 'package:flutter/material.dart';

import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../core/l10n.dart';

/// Avatar seçim arayüzü (DECISIONS.md D-31). Kayıt ekranında ("Avatarını Seç" bölümü) ve
/// profil düzenlemede (alt sayfa olarak) aynı bileşen kullanılır. Bu widget yalnızca bir
/// SEÇİM arayüzüdür — hiçbir ağ çağrısı yapmaz; ne yapılacağına (yerel durum güncelleme mi,
/// sunucuya kaydetme mi) çağıran taraf karar verir.
///
/// "Onayla"ya basınca seçili kimliği, "Vazgeç"e basınca (veya geri tuşuyla) `null` döner.
Future<String?> showAvatarPickerSheet(BuildContext context, {required String? currentAvatarId, String? name}) {
  return showModalBottomSheet<String?>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => AvatarPickerSheet(initialAvatarId: currentAvatarId, name: name ?? ''),
  );
}

class AvatarPickerSheet extends StatefulWidget {
  final String? initialAvatarId;
  final String name;
  const AvatarPickerSheet({super.key, required this.initialAvatarId, required this.name});

  @override
  State<AvatarPickerSheet> createState() => _AvatarPickerSheetState();
}

class _AvatarPickerSheetState extends State<AvatarPickerSheet> {
  String? _selected;

  @override
  void initState() {
    super.initState();
    _selected = isValidAvatarId(widget.initialAvatarId) ? widget.initialAvatarId : null;
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.86,
      maxChildSize: 0.95,
      builder: (context, scrollController) {
        // 2026-12-03: başlık + önizleme + 25 avatarlık ızgara TEK kaydırılabilir alanda (CustomScrollView); düğmeler altta sabit.
        // Önceden sabit üst bölüm (~270 px) ile düğmeler, sayfa kısaldığında (klavye açık, küçük ekran, büyük yazı) sığmıyor ve
        // RenderFlex taşması oluşuyordu (gerçek cihazda 251,5 px). Görünüm, boyutlar ve avatar sayısı DEĞİŞMEDİ.
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(
              child: CustomScrollView(
                key: const Key('avatar-picker-scroll'),
                controller: scrollController,
                slivers: [
                  SliverToBoxAdapter(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          margin: const EdgeInsets.only(bottom: 16),
                          decoration: BoxDecoration(color: AppColors.cardBorder, borderRadius: BorderRadius.circular(2)),
                        ),
                      ),
                      Text(context.l10n.avatarChoiceTitle, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleLarge),
                      const SizedBox(height: 4),
                      Text(
                        context.l10n.avatarPickerSubtitle,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                      ),
                      const SizedBox(height: 16),
                      UserAvatar(name: widget.name, avatarId: _selected, size: 96),
                      const SizedBox(height: 18),
                    ]),
                  ),
                  SliverGrid.builder(
                    itemCount: kAvatarIds.length,
                    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 110,
                      mainAxisSpacing: 14,
                      crossAxisSpacing: 14,
                      childAspectRatio: 1,
                    ),
                    itemBuilder: (context, i) {
                      final id = kAvatarIds[i];
                      final selected = id == _selected;
                      return _AvatarTile(
                        avatarId: id,
                        selected: selected,
                        onTap: () => setState(() => _selected = selected ? null : id),
                      );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context, null),
                  child: Text(context.l10n.commonCancel),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: () => Navigator.pop(context, _selected ?? ''),
                  child: Text(context.l10n.commonConfirm),
                ),
              ),
            ]),
          ]),
        );
      },
    );
  }
}

class _AvatarTile extends StatelessWidget {
  final String avatarId;
  final bool selected;
  final VoidCallback onTap;
  const _AvatarTile({required this.avatarId, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return AnimatedScale(
      scale: selected ? 1.06 : 1.0,
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOut,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: selected ? AppColors.primary : Colors.transparent, width: 3),
            boxShadow: selected ? ekoShadow(0.8) : null,
          ),
          padding: const EdgeInsets.all(3),
          child: ClipOval(
            child: Image.asset(
              avatarAssetPath(avatarId),
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Container(
                color: AppColors.surfaceAlt,
                alignment: Alignment.center,
                child: Icon(Icons.image_not_supported_outlined, color: AppColors.textMuted),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
