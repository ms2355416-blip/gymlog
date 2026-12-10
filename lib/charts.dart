import 'package:flutter/material.dart';
import 'strength.dart';
import 'ui.dart';

String fmtV(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

/// رسم بياني تفاعلي: اضغط أو اسحب لعرض التاريخ والقيمة. يدعم خطًا أو أعمدة.
class InteractiveChart extends StatefulWidget {
  final List<CPoint> pts;
  final String unit;
  final bool bars;
  final double height;
  const InteractiveChart(this.pts, {this.unit = '', this.bars = false, this.height = 190, super.key});
  @override
  State<InteractiveChart> createState() => _ICS();
}

class _ICS extends State<InteractiveChart> {
  int? sel;

  double _x(int i, double w, double l, double r) {
    final p = widget.pts;
    if (p.length == 1) return (l + w - r) / 2;
    if (widget.bars) return l + (w - l - r) * (i + .5) / p.length;
    final t0 = p.first.d.millisecondsSinceEpoch, t1 = p.last.d.millisecondsSinceEpoch;
    if (t1 == t0) return l + (w - l - r) * i / (p.length - 1);
    return l + (w - l - r) * (p[i].d.millisecondsSinceEpoch - t0) / (t1 - t0);
  }

  void _pick(double dx, double w) {
    var best = 0;
    var bd = double.infinity;
    for (var i = 0; i < widget.pts.length; i++) {
      final d = (_x(i, w, 36, 12) - dx).abs();
      if (d < bd) {
        bd = d;
        best = i;
      }
    }
    setState(() => sel = best);
  }

  @override
  void didUpdateWidget(covariant InteractiveChart o) {
    super.didUpdateWidget(o);
    if (sel != null && sel! >= widget.pts.length) sel = null;
  }

  @override
  Widget build(BuildContext c) {
    if (widget.pts.isEmpty) {
      return SizedBox(height: 90, child: Center(child: Text('مفيش بيانات في الفترة دي', style: TextStyle(color: c.mu))));
    }
    return SizedBox(
        height: widget.height,
        width: double.infinity,
        child: LayoutBuilder(
            builder: (ctx, cs) => GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (d) => _pick(d.localPosition.dx, cs.maxWidth),
                onHorizontalDragUpdate: (d) => _pick(d.localPosition.dx, cs.maxWidth),
                child: CustomPaint(painter: _CP(widget.pts, widget.unit, widget.bars, sel, c.tx, c.mu, c.ln, c.c2)))));
  }
}

class _CP extends CustomPainter {
  final List<CPoint> p;
  final String unit;
  final bool bars;
  final int? sel;
  final Color ink, mut, grid, surf;
  _CP(this.p, this.unit, this.bars, this.sel, this.ink, this.mut, this.grid, this.surf);

  TextPainter _t(String s, Color col, double sz, {bool bold = false}) =>
      TextPainter(text: TextSpan(text: s, style: TextStyle(color: col, fontSize: sz, fontWeight: bold ? FontWeight.w700 : FontWeight.w400)), textDirection: TextDirection.ltr)..layout();

  String _d(DateTime d, bool yr) => yr ? '${d.day}/${d.month}/${d.year % 100}' : '${d.day}/${d.month}';

  @override
  void paint(Canvas cv, Size s) {
    const l = 36.0, r = 12.0, tp = 14.0, bt = 24.0;
    final h = s.height - tp - bt;
    var mn = p.map((e) => e.v).reduce((a, b) => a < b ? a : b), mx = p.map((e) => e.v).reduce((a, b) => a > b ? a : b);
    if (bars) mn = 0;
    if (mx == mn) {
      mx = mn + 1;
      if (!bars) mn = mn - 1;
    }
    final pad = bars ? 0.0 : (mx - mn) * .1;
    final lo = bars ? 0.0 : mn - pad, hi = mx + pad;
    double y(double v) => tp + h - h * (v - lo) / (hi - lo);
    final yr = p.last.d.difference(p.first.d).inDays > 200;
    double x(int i) {
      if (p.length == 1) return (l + s.width - r) / 2;
      if (bars) return l + (s.width - l - r) * (i + .5) / p.length;
      final t0 = p.first.d.millisecondsSinceEpoch, t1 = p.last.d.millisecondsSinceEpoch;
      return t1 == t0 ? l + (s.width - l - r) * i / (p.length - 1) : l + (s.width - l - r) * (p[i].d.millisecondsSinceEpoch - t0) / (t1 - t0);
    }

    // شبكة وقيم المحور الرأسي
    for (var i = 0; i <= 3; i++) {
      final v = lo + (hi - lo) * i / 3, yy = y(v);
      cv.drawLine(Offset(l, yy), Offset(s.width - r, yy), Paint()..color = grid..strokeWidth = 1);
      final t = _t(fmtV(v), mut, 10.5);
      t.paint(cv, Offset(l - t.width - 4, yy - t.height / 2));
    }
    if (bars) {
      final bw = ((s.width - l - r) / p.length * .6).clamp(3.0, 28.0).toDouble();
      for (var i = 0; i < p.length; i++) {
        final on = sel == i;
        final rr = RRect.fromRectAndRadius(Rect.fromLTRB(x(i) - bw / 2, y(p[i].v), x(i) + bw / 2, y(0)), const Radius.circular(4));
        cv.drawRRect(rr, Paint()..color = on ? ink : kAc.withOpacity(.85));
      }
    } else {
      final path = Path();
      for (var i = 0; i < p.length; i++) {
        i == 0 ? path.moveTo(x(i), y(p[i].v)) : path.lineTo(x(i), y(p[i].v));
      }
      if (p.length > 1) {
        final area = Path.from(path)
          ..lineTo(x(p.length - 1), tp + h)
          ..lineTo(x(0), tp + h)
          ..close();
        cv.drawPath(area, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [kAc.withOpacity(.28), kAc.withOpacity(0)]).createShader(Rect.fromLTWH(0, tp, s.width, h)));
      }
      cv.drawPath(path, Paint()..color = kAc..style = PaintingStyle.stroke..strokeWidth = 3..strokeJoin = StrokeJoin.round..strokeCap = StrokeCap.round);
      for (var i = 0; i < p.length; i++) {
        if (p.length <= 40 || i == sel) cv.drawCircle(Offset(x(i), y(p[i].v)), i == sel ? 5.5 : 3, Paint()..color = i == sel ? ink : kAc);
      }
    }
    // تواريخ البداية والنهاية
    final a = _t(_d(p.first.d, yr), mut, 10.5), b = _t(_d(p.last.d, yr), mut, 10.5);
    a.paint(cv, Offset(l, s.height - bt + 6));
    if (p.length > 1) b.paint(cv, Offset(s.width - r - b.width, s.height - bt + 6));
    // التلميح
    if (sel != null && sel! < p.length) {
      final i = sel!, px = x(i), py = y(p[i].v);
      if (!bars) cv.drawLine(Offset(px, tp), Offset(px, tp + h), Paint()..color = mut.withOpacity(.5)..strokeWidth = 1);
      final t1 = _t('${fmtV(p[i].v)}${unit.isEmpty ? '' : ' $unit'}', ink, 12.5, bold: true), t2 = _t(_d(p[i].d, true), mut, 10.5);
      final bw = (t1.width > t2.width ? t1.width : t2.width) + 16, bh = t1.height + t2.height + 10;
      var bx = px - bw / 2;
      bx = bx.clamp(2.0, s.width - bw - 2).toDouble();
      var by = py - bh - 10;
      if (by < 0) by = py + 12;
      cv.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(bx, by, bw, bh), const Radius.circular(10)), Paint()..color = surf);
      cv.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(bx, by, bw, bh), const Radius.circular(10)), Paint()..color = grid..style = PaintingStyle.stroke);
      t1.paint(cv, Offset(bx + (bw - t1.width) / 2, by + 4));
      t2.paint(cv, Offset(bx + (bw - t2.width) / 2, by + 6 + t1.height));
    }
  }

  @override
  bool shouldRepaint(covariant _CP o) => o.p != p || o.sel != sel || o.bars != bars || o.ink != ink;
}
