import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/api.dart' show redactedErrorForLog;
import '../../core/theme.dart';
import 'png_saver_io.dart' if (dart.library.js_interop) 'png_saver_web.dart';
import 'share_card.dart';
import 'share_failure.dart';
import '../../core/l10n.dart';

/// Paylaşım kartını PNG'ye çevirir ve paylaşır / kaydeder.
class ShareService {
  ShareService._();

  /// [RepaintBoundary] içindeki kartı 1080×1350 PNG'ye dönüştürür.
  static Future<Uint8List> capture(GlobalKey boundaryKey, {double pixelRatio = 3, AppLocalizations? l10n}) async {
    final l = l10n ?? templateL10n;
    final boundary = boundaryKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) throw ShareFailure(l.shareImageFailed);
    final image = await boundary.toImage(pixelRatio: pixelRatio);
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw ShareFailure(l.shareImageFailed);
      return data.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  }

  /// Yerel paylaşım menüsü (Android/iOS: Instagram, WhatsApp vb.; Web: Web Share API,
  /// desteklenmiyorsa share_plus dosyayı indirir).
  static Future<ShareResult> share(Uint8List png, ShareCardData data, {Rect? origin}) {
    return SharePlus.instance.share(ShareParams(
      files: [XFile.fromData(png, mimeType: 'image/png', name: data.fileName)],
      fileNameOverrides: [data.fileName],
      text: data.shareText,
      subject: data.headline,
      sharePositionOrigin: origin,
      downloadFallbackEnabled: true,
    ));
  }

  static Future<String> save(Uint8List png, ShareCardData data, [AppLocalizations? l10n]) =>
      (debugSaveOverride ?? savePngToDevice)(png, data.fileName, l10n ?? templateL10n);

  /// Yalnızca testler: cihaz kaydetme işlemini (galeri/indirme) değiştirmek için. Uygulamada atanmaz.
  @visibleForTesting
  static Future<String> Function(Uint8List png, String fileName, AppLocalizations l10n)? debugSaveOverride;
}

/// Önizleme + Paylaş + PNG Kaydet alt sayfası.
Future<void> showSharePreview(BuildContext context, ShareCardData data) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => SharePreviewSheet(data: data),
  );
}

class SharePreviewSheet extends StatefulWidget {
  final ShareCardData data;
  const SharePreviewSheet({super.key, required this.data});
  @override
  State<SharePreviewSheet> createState() => _SharePreviewSheetState();
}

class _SharePreviewSheetState extends State<SharePreviewSheet> {
  final _key = GlobalKey();
  final _shareBtnKey = GlobalKey();
  bool _busy = false;
  String? _status;
  bool _statusError = false;

  Rect? _origin() {
    final box = _shareBtnKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  /// [fallback]: beklenmeyen bir hatada gösterilecek yerelleştirilmiş mesaj. Ham hata metni (`'$e'`, eklenti/platform
  /// hata türü) arayüzde HİÇBİR ZAMAN gösterilmez; yalnızca [ShareFailure] mesajı aynen gösterilir.
  Future<void> _run(Future<String?> Function(Uint8List png) action, {required String fallback}) async {
    setState(() {
      _busy = true;
      _status = null;
    });
    try {
      final png = await ShareService.capture(_key, l10n: context.l10n);
      final msg = await action(png);
      if (mounted) {
        setState(() {
          _status = msg;
          _statusError = false;
        });
      }
    } catch (e) {
      if (e is! ShareFailure && kDebugMode) debugPrint('Paylaşım kartı hatası: ${redactedErrorForLog(e)}');
      if (mounted) {
        setState(() {
          _status = e is ShareFailure ? e.message : fallback;
          _statusError = true;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(l10n.shareSheetTitle, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 4),
        Text(
          kIsWeb ? l10n.shareSheetHintWeb : l10n.shareSheetHintDevice,
          style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
        ),
        const SizedBox(height: 16),
        Flexible(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 460),
            child: FittedBox(
              child: Container(
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(28), boxShadow: ekoShadow(1.6)),
                child: RepaintBoundary(key: _key, child: ShareCard(data: widget.data)),
              ),
            ),
          ),
        ),
        const SizedBox(height: 18),
        Row(children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: _busy
                  ? null
                  : () => _run((png) => ShareService.save(png, widget.data, l10n), fallback: l10n.shareSaveFailed),
              icon: Icon(kIsWeb ? Icons.download_rounded : Icons.save_alt_rounded, size: 20),
              label: Text(l10n.shareSavePng),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: FilledButton.icon(
              key: _shareBtnKey,
              onPressed: _busy
                  ? null
                  : () => _run((png) async {
                        final r = await ShareService.share(png, widget.data, origin: _origin());
                        return switch (r.status) {
                          ShareResultStatus.success => l10n.shareDone,
                          ShareResultStatus.dismissed => null,
                          ShareResultStatus.unavailable => kIsWeb ? l10n.shareUnsupportedDownloaded : null,
                        };
                      }, fallback: l10n.errorUnexpected),
              icon: _busy
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.ios_share_rounded, size: 20),
              label: Text(l10n.commonShare),
            ),
          ),
        ]),
        if (_status != null) ...[
          const SizedBox(height: 12),
          Row(children: [
            Icon(_statusError ? Icons.error_outline_rounded : Icons.check_circle_outline_rounded,
                size: 18, color: _statusError ? AppColors.danger : AppColors.accent),
            const SizedBox(width: 8),
            Expanded(child: Text(_status!, style: TextStyle(color: _statusError ? AppColors.danger : AppColors.textSecondary))),
          ]),
        ],
      ]),
    );
  }
}
