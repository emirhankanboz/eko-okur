/// Türkiye saatine (UTC+3, yaz saati uygulaması yok) göre dönem anahtarları.
/// Sunucu anahtarları esastır (dailyCheckIn yanıtı); bunlar yalnızca yedek/gösterim içindir.
class Periods {
  static DateTime _trNow([DateTime? now]) => (now ?? DateTime.now()).toUtc().add(const Duration(hours: 3));

  static String _p(int n) => n.toString().padLeft(2, '0');

  static String dayKey([DateTime? now]) {
    final d = _trNow(now);
    return '${d.year}-${_p(d.month)}-${_p(d.day)}';
  }

  static String weekKey([DateTime? now]) {
    final t = _trNow(now);
    var d = DateTime.utc(t.year, t.month, t.day);
    final dow = d.weekday; // pazartesi=1
    d = d.add(Duration(days: 4 - dow));
    final yearStart = DateTime.utc(d.year, 1, 1);
    final week = ((d.difference(yearStart).inDays + 1) / 7).ceil();
    return '${d.year}-W${_p(week)}';
  }
}
