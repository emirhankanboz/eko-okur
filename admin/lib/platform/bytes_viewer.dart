/// Kanıt dosyasını (bayt olarak indirilmiş) tarayıcıda yeni sekmede açar. Web: yerel `blob:` adresi (yalnızca bu
/// tarayıcı oturumunda geçerli, paylaşılamaz, kısa süre sonra serbest bırakılır). Diğer platformlar: desteklenmez.
library;

export 'bytes_viewer_stub.dart' if (dart.library.js_interop) 'bytes_viewer_web.dart';
