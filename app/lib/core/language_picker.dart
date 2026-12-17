import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'l10n.dart';
import 'locale_controller.dart';
import 'theme.dart';

/// Dairesel dil seçici: üstte seçili dilin bayrağı, altında kısa kodu (TR / EN).
/// Ana sayfadaki [ThemeToggleButton] ile aynı görünüm (46 px daire, kart zemini, ince kenar).
/// Görünen daire [size] kadardır; dokunma alanı ise erişilebilirlik için en az 48×48'dir
/// (dairenin çevresindeki şeffaf halka da dokunmaya tepki verir).
/// Dokununca bayraklı küçük bir menü açılır; aktif dil onay işaretiyle gösterilir. Seçim anında
/// uygulanır (internet gerekmez) ve [LocaleController] ile cihazda kalıcı olarak saklanır.
class LanguagePickerButton extends StatefulWidget {
  final double size;
  const LanguagePickerButton({super.key, this.size = 46});

  /// Erişilebilir en küçük dokunma alanı (Material/Android yönergesi).
  static const double minTapTarget = 48;

  @override
  State<LanguagePickerButton> createState() => _LanguagePickerButtonState();
}

class _LanguagePickerButtonState extends State<LanguagePickerButton> {
  final _circleKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    AppColors.watch(context); // açık/koyu değişiminde yeniden çizilir (önbellekli sayfa / const)
    final controller = context.watch<LocaleController?>();
    final current = controller?.language ?? LocaleController.turkish;
    final l10n = context.l10n;
    final size = widget.size;
    final hit = math.max(size, LanguagePickerButton.minTapTarget);
    final onTap = controller == null ? null : () => _openMenu(controller);
    final fontSize = (size * 0.22).clamp(10.0, 12.0);
    final flagHeight = size * 0.3;
    // Kullanıcının yazı boyutu KÜÇÜLTÜLMEZ. Normal boyutta görünüm aynıdır (bayrak + kod). Kod etiketi tek satırda
    // kalır (×2.0'da 40 px dairede "TR" iki satıra kırılıp 14 px taşıyordu). Çok büyük ölçeklerde (ör. iOS
    // erişilebilirlik boyutları) bayrak + kod daireye dikey sığmıyorsa yalnızca bayrak gizlenir; dilin adı zaten
    // ekran okuyucu etiketinde.
    final showFlag = flagHeight + 2 + MediaQuery.textScalerOf(context).scale(fontSize) <= size;
    return Semantics(
      button: true,
      label: l10n.languagePickerSemantics(current.nativeName),
      excludeSemantics: true,
      onTap: onTap,
      child: Tooltip(
        message: l10n.languagePickerTooltip,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: SizedBox(
            width: hit,
            height: hit,
            child: Center(
              child: Material(
                key: _circleKey,
                color: AppColors.card,
                shape: CircleBorder(side: BorderSide(color: AppColors.cardBorder)),
                child: InkWell(
                  key: const Key('language-picker'),
                  customBorder: const CircleBorder(),
                  onTap: onTap,
                  child: SizedBox(
                    width: size,
                    height: size,
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      if (showFlag) ...[
                        FlagImage(language: current, height: flagHeight),
                        const SizedBox(height: 2),
                      ],
                      Text(
                        current.shortLabel,
                        key: const Key('language-picker-code'),
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.visible,
                        style: TextStyle(
                          color: AppColors.text,
                          fontSize: fontSize,
                          fontWeight: FontWeight.w800,
                          height: 1.0,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openMenu(LocaleController controller) async {
    final circleContext = _circleKey.currentContext;
    if (circleContext == null) return;
    final box = circleContext.findRenderObject() as RenderBox;
    final overlay = Navigator.of(context).overlay!.context.findRenderObject() as RenderBox;
    final topLeft = box.localToGlobal(Offset(0, box.size.height + 6), ancestor: overlay);
    final bottomRight = box.localToGlobal(box.size.bottomRight(const Offset(0, 6)), ancestor: overlay);
    final picked = await showMenu<AppLanguage>(
      context: context,
      position: RelativeRect.fromRect(Rect.fromPoints(topLeft, bottomRight), Offset.zero & overlay.size),
      color: AppColors.card,
      surfaceTintColor: Colors.transparent,
      elevation: 3,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: AppColors.cardBorder),
      ),
      items: [
        for (final lang in LocaleController.supported)
          PopupMenuItem<AppLanguage>(
            key: Key('language-option-${lang.code}'),
            value: lang,
            height: 48,
            child: _LanguageOption(language: lang, selected: lang == controller.language),
          ),
      ],
    );
    if (picked != null) await controller.setLanguage(picked);
  }
}

class _LanguageOption extends StatelessWidget {
  final AppLanguage language;
  final bool selected;
  const _LanguageOption({required this.language, required this.selected});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      child: SizedBox(
        width: 160,
        child: Row(children: [
          // Sabit genişlikli bayrak yuvası: farklı oranlı bayraklarda (3:2, 2:1) dil adları aynı hizada başlar.
          SizedBox(
            width: 32,
            child: Align(alignment: AlignmentDirectional.centerStart, child: FlagImage(language: language, height: 16)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              language.nativeName,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: AppColors.text,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
              ),
            ),
          ),
          SizedBox(
            width: 24,
            child: selected
                ? Icon(Icons.check_rounded, key: Key('language-check-${language.code}'), color: AppColors.primary, size: 20)
                : null,
          ),
        ]),
      ),
    );
  }
}

/// Bayrak görseli: oran korunur (yalnızca yükseklik verilir), açık temada beyaz kısımlar
/// kaybolmasın diye ince bir kenarlık çizilir. Görsel yüklenemezse dil kodu gösterilir.
class FlagImage extends StatelessWidget {
  final AppLanguage language;
  final double height;
  const FlagImage({super.key, required this.language, required this.height});

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(height * 0.12);
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        borderRadius: radius,
        border: Border.all(color: AppColors.cardBorder, width: 0.6),
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Image.asset(
          language.flagAsset,
          height: height,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.medium,
          excludeFromSemantics: true,
          errorBuilder: (_, __, ___) => SizedBox(
            height: height,
            child: Center(child: Text(language.shortLabel, style: TextStyle(fontSize: height * 0.7))),
          ),
        ),
      ),
    );
  }
}
