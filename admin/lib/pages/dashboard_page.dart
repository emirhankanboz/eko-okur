import 'package:flutter/material.dart';

import '../core.dart';
import '../responsive.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});
  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  late Future<Map<String, dynamic>> _f = AdminApi.call('adminStats');

  @override
  Widget build(BuildContext context) {
    return AdminPage(
      title: 'Özet',
      actions: [IconButton(onPressed: () => setState(() => _f = AdminApi.call('adminStats')), icon: const Icon(Icons.refresh))],
      body: FutureBuilder<Map<String, dynamic>>(
        future: _f,
        builder: (context, s) {
          if (s.hasError) return Center(child: Text('${s.error}'));
          if (!s.hasData) return const Center(child: CircularProgressIndicator());
          final d = s.data!;
          final claims = Map<String, dynamic>.from(d['claims'] as Map);
          return DashboardGrid(tiles: [
            ('Kullanıcı', d['users'] as num, Icons.people),
            ('Bekleyen talep', claims['pending'] as num, Icons.hourglass_top),
            ('Tamamlanan talep', claims['completed'] as num, Icons.check_circle),
            ('Reddedilen talep', claims['rejected'] as num, Icons.cancel),
            ('Soru (toplam)', d['questions'] as num, Icons.quiz),
            ('Yayındaki soru', d['published'] as num, Icons.public),
            ('Eklenen kitap', d['books'] as num, Icons.menu_book),
            ('Çevre faaliyeti', d['activities'] as num, Icons.eco),
          ]);
        },
      ),
    );
  }
}

/// İstatistik kartları. Bilgisayarda önceki düzen (pencere > 1100 px → 4 sütun, değilse 2; oran 2,2). Telefon ve
/// tablette sütun sayısı KULLANILABİLİR genişlikten seçilir ve kart yüksekliği sabittir (içerik taşmaz).
class DashboardGrid extends StatelessWidget {
  final List<(String, num, IconData)> tiles;
  const DashboardGrid({super.key, required this.tiles});

  @override
  Widget build(BuildContext context) {
    final screen = screenClassOf(context);
    return LayoutBuilder(builder: (context, c) {
      final pad = screen.isCompact ? 12.0 : screen.isExpanded ? 24.0 : 16.0;
      final SliverGridDelegate delegate;
      if (screen.isExpanded) {
        delegate = SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: MediaQuery.sizeOf(context).width > 1100 ? 4 : 2,
          childAspectRatio: 2.2,
          mainAxisSpacing: 16,
          crossAxisSpacing: 16,
        );
      } else {
        final w = c.maxWidth - pad * 2;
        delegate = SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: w >= 820 ? 4 : w >= 380 ? 2 : 1,
          mainAxisExtent: w >= 380 ? 112 : 92,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
        );
      }
      final small = !screen.isExpanded;
      return GridView(
        key: const Key('dashboard-grid'),
        padding: EdgeInsets.all(pad),
        gridDelegate: delegate,
        children: [
          for (final t in tiles)
            Card(
              margin: small ? EdgeInsets.zero : null,
              child: Padding(
                padding: EdgeInsets.all(small ? 16 : 20),
                child: Row(children: [
                  Icon(t.$3, size: small ? 34 : 40, color: C.accent),
                  SizedBox(width: small ? 14 : 16),
                  Expanded(
                    child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(numFmt.format(t.$2),
                                style: small
                                    ? Theme.of(context).textTheme.headlineSmall
                                    : Theme.of(context).textTheme.headlineMedium),
                          ),
                          Text(t.$1, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.text2)),
                        ]),
                  ),
                ]),
              ),
            ),
        ],
      );
    });
  }
}
