import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/theme.dart';

/// Paylaşım kartlarının ortak veri modeli (rozet ve market ödülü aynı altyapıyı kullanır).
/// Kart cihaz temasından BAĞIMSIZDIR: kendi renkleriyle her zaman aynı görünür.
class ShareCardData {
  /// Üst etiket, ör. "YENİ ROZET" / "ÖDÜL TALEBİ".
  final String eyebrow;
  final String headline;
  final String message;
  final String displayName;
  final String? username;
  final String? dateText;
  final String? statusText;
  final String emoji;
  final IconData icon;
  final ShareStyle style;
  final String fileName;

  /// Paylaşım menüsünde görselle birlikte gönderilen kısa metin.
  final String shareText;

  const ShareCardData({
    required this.eyebrow,
    required this.headline,
    required this.message,
    required this.displayName,
    this.username,
    this.dateText,
    this.statusText,
    required this.emoji,
    required this.icon,
    required this.style,
    required this.fileName,
    required this.shareText,
  });
}

/// Karta özel renk kompozisyonu (koyu, zarif zemin + tek vurgu rengi).
///
/// [ornament] (0–1) kartın "gösterişlilik" seviyesini belirler: defne yaprağı sayısı/boyutu,
/// parıltı (glow) şiddeti ve madalyon boyutu bununla ölçeklenir. 1. sıra kartı (altın) en
/// gösterişli, 3. sıra (bronz) en sadedir — bkz. DECISIONS.md D-30.
@immutable
class ShareStyle {
  final Color bgTop;
  final Color bgBottom;
  final Color accent;
  final Color accentSoft;
  final double ornament;
  const ShareStyle(this.bgTop, this.bgBottom, this.accent, this.accentSoft, {this.ornament = 0.5});

  static const emerald = ShareStyle(Color(0xFF0F2A21), Color(0xFF071510), Color(0xFF5FD39C), Color(0xFFE7C873));
  static const forest = ShareStyle(Color(0xFF16301F), Color(0xFF0A1A10), Color(0xFF9BD67A), Color(0xFFF2D58A));
  static const indigo = ShareStyle(Color(0xFF1A2247), Color(0xFF0C1028), Color(0xFF8FA8FF), Color(0xFFF0C878));
  static const teal = ShareStyle(Color(0xFF0E2D33), Color(0xFF06171B), Color(0xFF58D0C9), Color(0xFFF2CF7C));
  static const ember = ShareStyle(Color(0xFF35190F), Color(0xFF1A0B06), Color(0xFFFF9466), Color(0xFFF7D27A));
  static const sand = ShareStyle(Color(0xFF2E2416), Color(0xFF16110A), Color(0xFFE6B36A), Color(0xFF9FD8B4));
  static const amber = ShareStyle(Color(0xFF332512), Color(0xFF181107), Color(0xFFFFC266), Color(0xFFA6DDB8));

  /// Liderlik tablosu 1. sıra: prestijli altın — en gösterişli (büyük parıltı, dolu defne çelengi).
  static const gold = ShareStyle(Color(0xFF3D2E0A), Color(0xFF191204), Color(0xFFFFD36A), Color(0xFFFFF0C2), ornament: 1);
  /// 2. sıra: gümüş — orta seviyede gösterişli.
  static const silver = ShareStyle(Color(0xFF262B32), Color(0xFF101317), Color(0xFFD7DEE6), Color(0xFFF1F4F7), ornament: 0.55);
  /// 3. sıra: bronz — daha sade ve şık.
  static const bronze = ShareStyle(Color(0xFF2E1D12), Color(0xFF150C07), Color(0xFFD08A5B), Color(0xFFF0C9A6), ornament: 0.28);
}

/// 4:5 oranlı (Instagram akışı için uygun) paylaşım kartı. Mantıksal boyut 360×450;
/// 3x piksel oranıyla 1080×1350 PNG üretilir.
class ShareCard extends StatelessWidget {
  static const size = Size(360, 450);
  final ShareCardData data;
  const ShareCard({super.key, required this.data});

  TextStyle _t(double size, FontWeight w, Color c, {double spacing = 0, double? height}) {
    final base = TextStyle(fontSize: size, fontWeight: w, color: c, letterSpacing: spacing, height: height);
    if (!AppTheme.useGoogleFonts) return base;
    AppTheme.lockBundledFonts(); // gömülü Manrope; ağdan indirme yok
    return GoogleFonts.manrope(textStyle: base);
  }

  @override
  Widget build(BuildContext context) {
    final s = data.style;
    return SizedBox.fromSize(
      size: size,
      child: MediaQuery(
        // Kullanıcının yazı boyutu ayarı kart yerleşimini bozmasın.
        data: MediaQuery.maybeOf(context)?.copyWith(textScaler: TextScaler.noScaling) ?? const MediaQueryData(),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [s.bgTop, s.bgBottom],
                ),
              ),
              child: Stack(children: [
                Positioned.fill(child: CustomPaint(painter: _BackdropPainter(s))),
                Padding(
                  padding: const EdgeInsets.fromLTRB(26, 24, 26, 22),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      _Logo(color: s.accent),
                      const SizedBox(width: 8),
                      Text('Eko Okur', style: _t(15, FontWeight.w800, Colors.white, spacing: -0.2)),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: s.accent.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: s.accent.withValues(alpha: 0.35)),
                        ),
                        child: Text(data.eyebrow, style: _t(10, FontWeight.w800, s.accent, spacing: 1.2)),
                      ),
                    ]),
                    const Spacer(flex: 2),
                    Center(child: _Medallion(style: s, emoji: data.emoji, icon: data.icon)),
                    const Spacer(flex: 2),
                    Text(
                      data.headline,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: _t(25, FontWeight.w800, Colors.white, spacing: -0.6, height: 1.15),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      data.message,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: _t(13.5, FontWeight.w500, Colors.white.withValues(alpha: 0.78), height: 1.4),
                    ),
                    const Spacer(),
                    Container(height: 1, color: Colors.white.withValues(alpha: 0.12)),
                    const SizedBox(height: 12),
                    Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(
                            data.displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: _t(14, FontWeight.w800, Colors.white),
                          ),
                          if (data.username != null && data.username!.isNotEmpty)
                            Text('@${data.username}',
                                maxLines: 1, style: _t(11.5, FontWeight.w600, Colors.white.withValues(alpha: 0.6))),
                        ]),
                      ),
                      Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                        if (data.statusText != null)
                          Text(data.statusText!, style: _t(11.5, FontWeight.w800, s.accentSoft)),
                        if (data.dateText != null)
                          Text(data.dateText!, style: _t(11.5, FontWeight.w600, Colors.white.withValues(alpha: 0.6))),
                      ]),
                    ]),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _Logo extends StatelessWidget {
  final Color color;
  const _Logo({required this.color});
  @override
  Widget build(BuildContext context) => Container(
        width: 26,
        height: 26,
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(8)),
        child: const Icon(Icons.menu_book_rounded, size: 16, color: Color(0xFF0B1A12)),
      );
}

/// Rozet/ödül madalyonu: halka + defne yaprakları + merkezde simge.
/// Boyut ve parıltı [ShareStyle.ornament] ile ölçeklenir (1. sıra altın en gösterişli).
class _Medallion extends StatelessWidget {
  final ShareStyle style;
  final String emoji;
  final IconData icon;
  const _Medallion({required this.style, required this.emoji, required this.icon});
  @override
  Widget build(BuildContext context) {
    final o = style.ornament;
    final outer = 160 + 24 * o; // 160–184
    final inner = 96 + 20 * o; // 96–116
    return SizedBox(
      width: outer,
      height: outer,
      child: CustomPaint(
        painter: _LaurelPainter(style),
        child: Center(
          child: Container(
            width: inner,
            height: inner,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(colors: [
                Color.lerp(style.bgTop, style.accent, 0.35)!,
                Color.lerp(style.bgBottom, style.accent, 0.12)!,
              ]),
              border: Border.all(color: style.accentSoft.withValues(alpha: 0.6 + 0.35 * o), width: 1.5 + 1.5 * o),
              boxShadow: [BoxShadow(color: style.accent.withValues(alpha: 0.2 + 0.25 * o), blurRadius: 16 + 24 * o)],
            ),
            alignment: Alignment.center,
            child: Text(emoji, style: TextStyle(fontSize: 42 + 10 * o, height: 1)),
          ),
        ),
      ),
    );
  }
}

class _LaurelPainter extends CustomPainter {
  final ShareStyle s;
  _LaurelPainter(this.s);
  @override
  void paint(Canvas canvas, Size size) {
    final o = s.ornament;
    final c = size.center(Offset.zero);
    final r = size.width / 2 - 6;
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1 + 0.6 * o
      ..color = s.accentSoft.withValues(alpha: 0.2 + 0.25 * o);
    canvas.drawCircle(c, r, ring);
    final leaf = Paint()..color = s.accent.withValues(alpha: 0.85);
    // İki yanda simetrik defne yaprakları: sayı ve boyut gösterişlilikle artar (en sade/az yaprak bronzda).
    final leafCount = (3 + 4 * o).round(); // bronz ~4, altın ~7
    for (final side in [-1.0, 1.0]) {
      for (var i = 0; i < leafCount; i++) {
        final a = math.pi / 2 + side * (0.35 + i * (0.29 / (0.5 + 0.5 * o)));
        final p = c + Offset(math.cos(a), math.sin(a)) * (r - 8);
        canvas.save();
        canvas.translate(p.dx, p.dy);
        canvas.rotate(a + side * 0.9);
        final rect = Rect.fromCenter(center: Offset.zero, width: (13 + 6 * o) - i * 0.6, height: 5.5 + 2 * o);
        canvas.drawOval(rect, leaf..color = s.accent.withValues(alpha: 0.9 - i * 0.07));
        canvas.restore();
      }
    }
    // Üstte küçük parıltı noktaları (yalnızca gösterişli kartlarda belirgin).
    if (o > 0.4) {
      final dot = Paint()..color = s.accentSoft.withValues(alpha: 0.5 + 0.5 * o);
      for (final dx in [-14.0, 0.0, 14.0]) {
        canvas.drawCircle(c + Offset(dx, -r + 2 + (dx == 0 ? -3 : 0)), (dx == 0 ? 3 : 2) * (0.6 + 0.4 * o), dot);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _LaurelPainter old) => old.s != s;
}

class _BackdropPainter extends CustomPainter {
  final ShareStyle s;
  _BackdropPainter(this.s);
  @override
  void paint(Canvas canvas, Size size) {
    final o = s.ornament;
    final glow = Paint()
      ..shader = RadialGradient(colors: [s.accent.withValues(alpha: 0.12 + 0.18 * o), s.accent.withValues(alpha: 0)])
          .createShader(Rect.fromCircle(center: Offset(size.width * 0.5, size.height * 0.36), radius: 150 + 80 * o));
    canvas.drawRect(Offset.zero & size, glow);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Colors.white.withValues(alpha: 0.03 + 0.04 * o);
    for (var i = 1; i <= 4; i++) {
      canvas.drawCircle(Offset(size.width * 1.05, -size.height * 0.05), 70.0 * i, line);
    }
  }

  @override
  bool shouldRepaint(covariant _BackdropPainter old) => old.s != s;
}
