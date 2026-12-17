import 'package:eko_okur_admin/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() async => initializeDateFormatting('tr_TR'));

  test('zaman damgası biçimlendirme', () {
    expect(fmtTs(null), '-');
    expect(fmtTs(DateTime(2026, 11, 11, 14, 5).millisecondsSinceEpoch), contains('2026'));
  });

  test('sayı biçimi Türkçe', () {
    expect(numFmt.format(15000), '15.000');
  });
}
