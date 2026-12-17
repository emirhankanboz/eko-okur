import 'package:flutter/foundation.dart';
import 'package:gal/gal.dart';
import '../../core/api.dart' show redactedErrorForLog;
import '../../core/l10n.dart';
import 'share_failure.dart';

/// Android / iOS: PNG'yi cihazın galerisine (Fotoğraflar) kaydeder.
///
/// Hatalar kullanıcıya yalnızca yerelleştirilmiş [ShareFailure] olarak döner (2026-11-28): galeri izni verilmediyse
/// izin yönlendirmesi, diğer HER durumda (yer yok, desteklenmeyen biçim, beklenmeyen eklenti/platform hatası)
/// "Görsel kaydedilemedi. Lütfen tekrar deneyin." Galeri paketinin teknik hata metni arayüze yazılmaz; yalnızca
/// debug derlemesinde maskelenerek loglanır.
Future<String> savePngToDevice(Uint8List bytes, String fileName, AppLocalizations l10n) async {
  try {
    if (!await Gal.hasPermission()) {
      if (!await Gal.requestPermission()) throw ShareFailure(l10n.shareGalleryPermissionDenied);
    }
    await Gal.putImageBytes(bytes, name: fileName.replaceAll('.png', ''));
    return l10n.shareSavedToGallery;
  } on ShareFailure {
    rethrow;
  } on GalException catch (e) {
    if (kDebugMode) debugPrint('Galeriye kaydetme hatası: ${redactedErrorForLog(e)}');
    throw ShareFailure(
        e.type == GalExceptionType.permissionDenied ? l10n.shareGalleryPermissionDenied : l10n.shareSaveFailed);
  } catch (e) {
    if (kDebugMode) debugPrint('Galeriye kaydetme hatası: ${redactedErrorForLog(e)}');
    throw ShareFailure(l10n.shareSaveFailed);
  }
}
