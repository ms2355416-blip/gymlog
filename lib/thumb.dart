import 'dart:math' as m;
import 'package:flutter/material.dart';
import 'anat.dart';
import 'data.dart';
import 'store.dart';
import 'ui.dart';

/// رسمة ثابتة للتمرين من نفس مجسم الحركة (PT / buildFrame): العضلة الأساسية بنفسجي،
/// المساعدة أغمق، ومعاها الأداة. من غير نت ومن غير صور خارجية.
class ExThumb extends StatelessWidget {
  final Ex e;
  final double w, h;
  const ExThumb(this.e, {this.w = 96, this.h = 76, super.key});
  @override
  Widget build(BuildContext c) => ExcludeSemantics(
      child: Container(
          width: w,
          height: h,
          color: c.dk ? const Color(0xFF1C1C21) : const Color(0xFFE8EBF0),
          child: CustomPaint(painter: _ThumbPainter(e, c.dk))));
}

class _S {
  final List<double> a, b;
  final double r;
  final Color col;
  _S(this.a, this.b, this.r, this.col);
  double get depth => a[2] + b[2];
}

class _ThumbPainter extends CustomPainter {
  final Ex e;
  final bool dark;
  _ThumbPainter(this.e, this.dark);

  @override
  void paint(Canvas cv, Size sz) {
    final def = PT[e.pt];
    if (def == null) return;
    // وضع الرسم لكل نوع حركة
    var k = .6, yaw = 1.15, pitch = .22;
    double? incline;
    if (e.pt == 'fly') {
      k = .45;
      yaw = .35;
      pitch = .15;
    } else if (e.pt == 'pushup') {
      k = .25;
      yaw = 1.35;
    } else if (def.bench) {
      if (e.n.contains('مائل')) incline = -58;
      if (e.n.contains('سفلي')) incline = -105;
      if (e.eq == 'chestm') incline = -20;
    }
    final pose = List<double>.generate(12, (i) => def.poses[0][i] + (def.poses[1][i] - def.poses[0][i]) * k);
    if (incline != null) pose[0] = incline;
    final fr = buildFrame(pose, false);

    final body = dark ? const Color(0xFF8B8B96) : const Color(0xFF8A93A3);
    final pri = dark ? const Color(0xFFA98AD9) : const Color(0xFF6B3FAE);
    final sec = dark ? const Color(0xFF6A5590) : const Color(0xFFA993CF);
    final eqc = dark ? const Color(0xFFE4E2DC) : const Color(0xFF2B2F36);
    const bench = Color(0xFF55555F);
    final all = e.pri == 'full' || e.pri == 'fullbody';

    final cy = m.cos(yaw), sy = m.sin(yaw), cp = m.cos(pitch), sp = m.sin(pitch);
    List<double> rot(List<double> q) {
      final x1 = q[0] * cy + q[2] * sy, z1 = -q[0] * sy + q[2] * cy;
      return [x1, -(q[1] * cp - z1 * sp), q[1] * sp + z1 * cp];
    }

    final shapes = <_S>[];
    void line(List<double> a, List<double> b, double r, Color col) => shapes.add(_S(rot(a), rot(b), r, col));

    final hands = <List<double>>[];
    Seg? torso;
    for (final s in fr.segs) {
      var col = body;
      if (all || s.tags.contains(e.pri)) {
        col = pri;
      } else if (s.tags.any(e.sec.contains)) {
        col = sec;
      }
      line(s.a, s.b, s.r, col);
      if (s.tags.contains('forearms') && s.r == .045) hands.add(s.a);
      if (s.tags.contains('back')) torso = s;
    }

    if (hands.length == 2) {
      final l = hands[0], r = hands[1];
      List<double> dx(List<double> p, double d) => [p[0] + d, p[1], p[2]];
      if (const ['bar', 'ez', 'trap', 'smith'].contains(e.eq)) {
        line(dx(l, .3), dx(r, -.3), .018, eqc);
        for (final p in [dx(l, .27), dx(r, -.27)]) {
          line([p[0], p[1] - .12, p[2]], [p[0], p[1] + .12, p[2]], .035, eqc);
        }
        if (e.eq == 'smith') {
          for (final p in [dx(l, .36), dx(r, -.36)]) {
            line([p[0], 0, p[2]], [p[0], p[1] + .35, p[2]], .014, bench);
          }
        }
      } else if (e.eq == 'db' || e.eq == 'kb') {
        for (final p in hands) {
          line(dx(p, -.11), dx(p, .11), .02, eqc);
          line(dx(p, -.11), dx(p, -.11), .065, eqc);
          line(dx(p, .11), dx(p, .11), .065, eqc);
        }
      } else if (e.eq == 'chestm') {
        for (final side in [1.0, -1.0]) {
          final p = side > 0 ? l : r;
          final o = dx(p, side * .22);
          line(p, o, .024, eqc);
          line(o, [o[0], 0, o[2] - .2], .024, eqc);
        }
      } else if (e.eq == 'cable') {
        for (final side in [1.0, -1.0]) {
          final p = side > 0 ? l : r;
          final top = <double>[side * .95, p[1] + .55, p[2] - .15];
          line(p, top, .009, eqc);
          line([top[0], 0, top[2]], top, .028, bench);
        }
      }
    }

    // البنش تحت الظهر في تمارين الاستلقاء
    if (fr.lying && def.bench && torso != null) {
      final a = torso.a, b = torso.b;
      var u = <double>[b[0] - a[0], b[1] - a[1], b[2] - a[2]];
      final len = m.sqrt(u[0] * u[0] + u[1] * u[1] + u[2] * u[2]);
      if (len > 0) u = [u[0] / len, u[1] / len, u[2] / len];
      final n = <double>[0, -u[2].abs(), u[2] < 0 ? u[1] : -u[1]];
      List<double> at(List<double> p, double t) => [p[0] + u[0] * t + n[0] * .15, p[1] + u[1] * t + n[1] * .15, p[2] + u[2] * t + n[2] * .15];
      final p0 = at(a, -.3), p1 = at(b, .3);
      line(p0, p1, .055, bench);
      line([0, 0, p0[2]], p0, .03, bench);
      line([0, 0, p1[2]], p1, .03, bench);
    }

    var x0 = 1e9, y0 = 1e9, x1 = -1e9, y1 = -1e9;
    for (final s in shapes) {
      for (final p in [s.a, s.b]) {
        x0 = m.min(x0, p[0] - s.r);
        y0 = m.min(y0, p[1] - s.r);
        x1 = m.max(x1, p[0] + s.r);
        y1 = m.max(y1, p[1] + s.r);
      }
    }
    final sc = m.min((sz.width - 8) / (x1 - x0), (sz.height - 8) / (y1 - y0));
    final ox = (sz.width - (x1 - x0) * sc) / 2 - x0 * sc, oy = (sz.height - (y1 - y0) * sc) / 2 - y0 * sc;
    shapes.sort((p, q) => q.depth.compareTo(p.depth));
    for (final s in shapes) {
      cv.drawLine(
          Offset(s.a[0] * sc + ox, s.a[1] * sc + oy),
          Offset(s.b[0] * sc + ox + .01, s.b[1] * sc + oy),
          Paint()
            ..color = s.col
            ..strokeWidth = m.max(1.2, 2 * s.r * sc)
            ..strokeCap = StrokeCap.round
            ..style = PaintingStyle.stroke);
    }
  }

  @override
  bool shouldRepaint(covariant _ThumbPainter o) => o.e.id != e.id || o.dark != dark;
}
