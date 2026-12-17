import 'dart:js_interop';

import 'package:flutter/foundation.dart';
import 'package:web/web.dart' as web;
import '../../core/api.dart' show redactedErrorForLog;
import '../../core/l10n.dart';
import 'share_failure.dart';

/// Web: PNG'yi tarayıcının indirme klasörüne indirir. Hata olursa kullanıcıya yalnızca yerelleştirilmiş
/// "Görsel kaydedilemedi. Lütfen tekrar deneyin." gösterilir (teknik ayrıntı yalnızca debug logunda).
Future<String> savePngToDevice(Uint8List bytes, String fileName, AppLocalizations l10n) async {
  try {
    final blob = web.Blob([bytes.toJS].toJS, web.BlobPropertyBag(type: 'image/png'));
    final url = web.URL.createObjectURL(blob);
    final a = web.HTMLAnchorElement()
      ..href = url
      ..download = fileName
      ..style.display = 'none';
    web.document.body?.append(a);
    a.click();
    a.remove();
    // İndirme başladıktan sonra bellekteki bağlantıyı serbest bırak.
    Future<void>.delayed(const Duration(seconds: 5), () => web.URL.revokeObjectURL(url));
    return l10n.sharePngDownloaded(fileName);
  } catch (e) {
    if (kDebugMode) debugPrint('PNG indirme hatası: ${redactedErrorForLog(e)}');
    throw ShareFailure(l10n.shareSaveFailed);
  }
}
