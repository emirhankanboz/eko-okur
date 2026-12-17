import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// Bayt → yerel `blob:` adresi → yeni sekme. Adres paylaşılabilir bir indirme bağlantısı DEĞİLDİR (başka cihaz
/// veya oturumda açılmaz) ve 60 sn sonra serbest bırakılır.
Future<void> openBytesInNewTab(Uint8List bytes, String contentType) async {
  final blob = web.Blob([bytes.toJS].toJS, web.BlobPropertyBag(type: contentType));
  final url = web.URL.createObjectURL(blob);
  web.window.open(url, '_blank');
  Future<void>.delayed(const Duration(seconds: 60), () => web.URL.revokeObjectURL(url));
}
