import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'data.dart';
import 'theme.dart';

Map<String, Offset> poseOf(String s) {
  final out = <String, Offset>{};
  for (final t in s.trim().split(RegExp(r'\s+'))) {
    final m = RegExp(r'^([A-Za-z])(-?[\d.]+),(-?[\d.]+)$').firstMatch(t);
    if (m == null) continue;
    out[m.group(1)!] = Offset(double.parse(m.group(2)!), double.parse(m.group(3)!));
  }
  return out;
}

String? _attr(String tag, String name) {
  final m = RegExp('\\b$name="([^"]*)"').firstMatch(tag);
  return m?.group(1);
}

/// Animated exercise figure. [g] is one entry of the FIGURES data:
/// {a: "start pose", b: "end pose", x: "<svg scene>", tool: "bar|db|cable:x,y|pad|plate", front: 0/1, lp: 0/1}
class HowFigure extends StatefulWidget {
  final String exKey;
  final Map<String, dynamic> g;
  final double height;
  const HowFigure({super.key, required this.exKey, required this.g, this.height = 200});

  @override
  State<HowFigure> createState() => _HowFigureState();
}

class _HowFigureState extends State<HowFigure> with TickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = palOf(context);
    return SizedBox(
      height: widget.height,
      width: double.infinity,
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, __) => CustomPaint(
          painter: _FigurePainter(
            a: poseOf((widget.g['a'] ?? '') as String),
            b: poseOf((widget.g['b'] ?? '') as String),
            t: (1 - math.cos(_c.value * 2 * math.pi)) / 2,
            scene: (widget.g['x'] ?? '') as String,
            tool: (widget.g['tool'] ?? '') as String,
            front: (widget.g['front'] as num?)?.toInt() == 1,
            isLegPress: widget.exKey == 'legpress' || (widget.g['lp'] as num?)?.toInt() == 1,
            pal: p,
          ),
        ),
      ),
    );
  }
}

class _FigurePainter extends CustomPainter {
  final Map<String, Offset> a, b;
  final double t;
  final String scene, tool;
  final bool front, isLegPress;
  final Pal pal;
  _FigurePainter({required this.a, required this.b, required this.t, required this.scene, required this.tool, required this.front, required this.isLegPress, required this.pal});

  @override
  void paint(Canvas canvas, Size size) {
    final sc = math.min(size.width / 220, size.height / 160);
    final ox = (size.width - 220 * sc) / 2;
    final oy = (size.height - 160 * sc) / 2;
    Offset o(double x, double y) => Offset(ox + x * sc, oy + y * sc);

    Color col(String? s) {
      if (s == null) return pal.ink;
      if (s.contains('mute')) return pal.mute;
      if (s.contains('line')) return pal.line;
      if (s.contains('--ink')) return pal.ink;
      if (s.contains('--bg')) return pal.bg;
      if (s.contains('--red')) return Red;
      if (s.contains('--blue')) return Blue;
      if (s.contains('--yel')) return Yel;
      return pal.ink;
    }

    final pp = <String, Offset>{};
    a.forEach((k, va) {
      final vb = b[k] ?? va;
      pp[k] = Offset(va.dx + (vb.dx - va.dx) * t, va.dy + (vb.dy - va.dy) * t);
    });

    void L(String x, String y, [double w = 7, Color? c]) {
      final pa = pp[x], pb = pp[y];
      if (pa == null || pb == null) return;
      canvas.drawLine(o(pa.dx, pa.dy), o(pb.dx, pb.dy), Paint()
        ..color = c ?? pal.ink
        ..strokeWidth = w * sc
        ..strokeCap = StrokeCap.round);
    }

    // floor
    canvas.drawLine(o(0, 150), o(220, 150), Paint()
      ..color = pal.line
      ..strokeWidth = 2 * sc);

    // scene shapes
    for (final m in RegExp(r'<(rect|polygon)[^>]*/>').allMatches(scene)) {
      final tag = m.group(0)!;
      if (m.group(1) == 'rect') {
        final x = double.tryParse(_attr(tag, 'x') ?? '') ?? 0;
        final y = double.tryParse(_attr(tag, 'y') ?? '') ?? 0;
        final w = double.tryParse(_attr(tag, 'width') ?? '') ?? 0;
        final h = double.tryParse(_attr(tag, 'height') ?? '') ?? 0;
        final rx = double.tryParse(_attr(tag, 'rx') ?? '') ?? 0;
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(ox + x * sc, oy + y * sc, w * sc, h * sc), Radius.circular(rx * sc)),
          Paint()..color = col(_attr(tag, 'fill')),
        );
      } else {
        final pts = (_attr(tag, 'points') ?? '').trim().split(RegExp(r'\s+')).map((q) {
          final xy = q.split(',');
          return o(double.parse(xy[0]), double.parse(xy[1]));
        }).toList();
        if (pts.isEmpty) continue;
        final path = Path()..moveTo(pts[0].dx, pts[0].dy);
        for (final pt in pts.skip(1)) {
          path.lineTo(pt.dx, pt.dy);
        }
        path.close();
        canvas.drawPath(path, Paint()..color = col(_attr(tag, 'fill')));
      }
    }

    final W = pp['W'] ?? Offset.zero;
    if (tool.startsWith('cable:')) {
      final parts = tool.substring(6).split(',');
      final cx = double.tryParse(parts[0]) ?? 0;
      final cy = double.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0;
      canvas.drawLine(o(cx, cy), o(W.dx, W.dy), Paint()
        ..color = pal.mute
        ..strokeWidth = 1.5 * sc);
    }

    L('N', 'e', 6, pal.mute);
    L('e', 'w', 6, pal.mute);
    L('P', 'k', 7, pal.mute);
    L('k', 'a', 7, pal.mute);
    L('N', 'P', 9);
    L('P', 'K');
    L('K', 'A');
    final pa = pp['A'];
    if (!front && pa != null) {
      canvas.drawLine(
          o(pa.dx, pa.dy),
          o(pa.dx + (isLegPress ? 6 : 10), pa.dy - (isLegPress ? 4 : 0)),
          Paint()
            ..color = pal.ink
            ..strokeWidth = 6 * sc
            ..strokeCap = StrokeCap.round);
    }
    L('N', 'E', 6);
    L('E', 'W', 6);
    final h = pp['H'];
    if (h != null) canvas.drawCircle(o(h.dx, h.dy), 9 * sc, Paint()..color = pal.ink);

    if (tool == 'bar') {
      canvas.drawCircle(o(W.dx, W.dy), 13 * sc, Paint()..color = Red);
      canvas.drawCircle(o(W.dx, W.dy), 3 * sc, Paint()..color = pal.bg);
    } else if (tool == 'db') {
      canvas.drawRect(Rect.fromLTWH(ox + (W.dx - 9) * sc, oy + (W.dy - 2) * sc, 18 * sc, 4 * sc), Paint()..color = pal.ink);
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(ox + (W.dx - 12) * sc, oy + (W.dy - 6) * sc, 5 * sc, 12 * sc), Radius.circular(sc)), Paint()..color = Blue);
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(ox + (W.dx + 7) * sc, oy + (W.dy - 6) * sc, 5 * sc, 12 * sc), Radius.circular(sc)), Paint()..color = Blue);
      final w2 = pp['w'];
      if (w2 != null) {
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(ox + (w2.dx - 6) * sc, oy + (w2.dy - 6) * sc, 12 * sc, 12 * sc), Radius.circular(2 * sc)), Paint()..color = Blue);
      }
    } else if (tool.startsWith('cable:')) {
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(ox + (W.dx - 10) * sc, oy + (W.dy - 3) * sc, 20 * sc, 6 * sc), Radius.circular(3 * sc)), Paint()..color = Yel);
    } else if (tool == 'pad' && pa != null) {
      canvas.drawCircle(o(pa.dx, pa.dy - 8), 7 * sc, Paint()..color = Yel);
    } else if (tool == 'plate' && pa != null) {
      canvas.drawLine(o(pa.dx - 8, pa.dy - 16), o(pa.dx + 12, pa.dy + 12), Paint()
        ..color = Yel
        ..strokeWidth = 7 * sc
        ..strokeCap = StrokeCap.round);
    }
  }

  @override
  bool shouldRepaint(covariant _FigurePainter old) => old.t != t || old.pal.dark != pal.dark;
}

/// Barbell with [n] plates, the first [d] of them filled (completed exercises).
class BarbellView extends StatelessWidget {
  final int n;
  final int d;
  const BarbellView({super.key, required this.n, required this.d});
  @override
  Widget build(BuildContext context) {
    final p = palOf(context);
    return SizedBox(
      height: 170,
      width: double.infinity,
      child: Stack(children: [
        Positioned.fill(child: CustomPaint(painter: _BarbellPainter(n: n, d: d, pal: p))),
        Positioned(top: 30, left: 0, right: 0, child: Center(child: TC('${fmt(d.toDouble())} من ${fmt(n.toDouble())}', size: 34))),
        Positioned(bottom: 2, left: 0, right: 0, child: Center(child: T(d == n ? 'جلسة كاملة، احفظها' : 'كل تمرين تخلّصه = طارة على البار', size: 14, c: p.mute))),
      ]),
    );
  }
}

class _BarbellPainter extends CustomPainter {
  final int n, d;
  final Pal pal;
  _BarbellPainter({required this.n, required this.d, required this.pal});
  @override
  void paint(Canvas canvas, Size size) {
    final dens = 1.0;
    final W = size.width, H = size.height, cy = H * 0.46;
    final sl = math.max(70.0, W * 0.3);
    final pw = math.min(22.0, (sl - 30) / math.max(1, n) - 3);
    final ph = H * 0.7;
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(6, cy - 4, W - 12, 8), const Radius.circular(4)), Paint()..color = pal.mute);
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(sl - 8, cy - 18, 8, 36), const Radius.circular(2)), Paint()..color = pal.ink);
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(W - sl, cy - 18, 8, 36), const Radius.circular(2)), Paint()..color = pal.ink);
    for (var i = 0; i < n; i++) {
      final on = i < d;
      final h = ph - i * 2 * dens;
      final xr = W - sl + 12 + i * (pw + 3);
      final xl = sl - 12 - pw - i * (pw + 3);
      for (final x in [xl, xr]) {
        final rect = Rect.fromLTWH(x, cy - h / 2, pw, h);
        if (on) {
          canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(4)), Paint()..color = PCol[i % 4]);
        } else {
          canvas.drawRRect(
            RRect.fromRectAndRadius(rect, const Radius.circular(4)),
            Paint()
              ..color = pal.line
              ..style = PaintingStyle.stroke
              ..strokeWidth = dens,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BarbellPainter old) => old.d != d || old.n != n || old.pal.dark != pal.dark;
}

/// Line chart: pts[0] sits at the right edge, like the website.
class LineChart extends StatelessWidget {
  final List<double> pts;
  final Color color;
  final List<double>? avgLine;
  final bool dots;
  final String Function(double)? valueLabel;
  final double padLo, padHi;
  final double height;
  const LineChart(this.pts,
      {super.key,
      required this.color,
      this.avgLine,
      this.dots = true,
      this.valueLabel,
      this.padLo = 5,
      this.padHi = 5,
      this.height = 150});

  @override
  Widget build(BuildContext context) {
    final p = palOf(context);
    if (pts.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(painter: _LinePainter(pts: pts, color: color, avg: avgLine, dots: dots, label: valueLabel, padLo: padLo, padHi: padHi, pal: p)),
    );
  }
}

class _LinePainter extends CustomPainter {
  final List<double> pts;
  final Color color;
  final List<double>? avg;
  final bool dots;
  final String Function(double)? label;
  final double padLo, padHi;
  final Pal pal;
  _LinePainter({required this.pts, required this.color, required this.avg, required this.dots, required this.label, required this.padLo, required this.padHi, required this.pal});

  @override
  void paint(Canvas canvas, Size size) {
    final W = size.width, H = size.height;
    const ml = 14.0, mr = 46.0, mt = 20.0, mb = 24.0;
    final src = avg ?? pts;
    var lo = (pts.reduce(math.min) - padLo);
    if (lo < 0) lo = 0;
    final hi = pts.reduce(math.max) + padHi;
    final span = (hi - lo) == 0 ? 1.0 : (hi - lo);
    double X(int i) => pts.length < 2 ? W - mr : W - mr - i / (pts.length - 1) * (W - ml - mr);
    double Y(double v) => mt + (1 - (v - lo) / span) * (H - mt - mb);

    for (final v in [lo, hi]) {
      canvas.drawLine(Offset(ml, Y(v)), Offset(W - mr, Y(v)), Paint()
        ..color = pal.line
        ..strokeWidth = 1);
      final tp = TextPainter(
        text: TextSpan(text: n1(v), style: TextStyle(color: pal.mute, fontSize: 13, fontFamily: PlexF)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(W - mr + 6, Y(v) - 8));
    }
    for (var i = 0; i < src.length - 1; i++) {
      canvas.drawLine(Offset(X(i), Y(src[i])), Offset(X(i + 1), Y(src[i + 1])), Paint()
        ..color = color
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round);
    }
    if (avg != null) {
      for (var i = 0; i < pts.length; i++) {
        canvas.drawCircle(Offset(X(i), Y(pts[i])), 3, Paint()..color = pal.mute);
      }
    } else if (dots) {
      for (var i = 0; i < pts.length; i++) {
        canvas.drawCircle(Offset(X(i), Y(pts[i])), 4.5, Paint()..color = color);
      }
    }
    if (label != null) {
      final L = pts.length - 1;
      final tp = TextPainter(
        text: TextSpan(text: label!(pts[L]), style: TextStyle(color: pal.ink, fontSize: 15, fontWeight: FontWeight.w800, fontFamily: CairoF)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(math.max(X(L), ml + 30) - tp.width / 2, Y(pts[L]) - 10 - tp.height));
    }
  }

  @override
  bool shouldRepaint(covariant _LinePainter old) => true;
}
