import 'dart:math' as m;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'data.dart';
import 'ui.dart';

class Seg {
  List<double> a, b;
  double r;
  List<String> tags;
  Seg(this.a, this.b, this.r, this.tags);
}

class Frame {
  final List<Seg> segs;
  final bool lying;
  Frame(this.segs, this.lying);
}

List<double> _ad(List<double> a, List<double> b, double k) => [a[0] + b[0] * k, a[1] + b[1] * k, a[2] + b[2] * k];
List<double> _nm(List<double> v) {
  final l = m.sqrt(v[0] * v[0] + v[1] * v[1] + v[2] * v[2]);
  final d = l == 0 ? 1.0 : l;
  return [v[0] / d, v[1] / d, v[2] / d];
}

List<double> mixPose(List<List<double>> p, double t) {
  final k = (1 - m.cos(t * 2 * m.pi)) / 2;
  return List<double>.generate(12, (i) => p[0][i] + (p[1][i] - p[0][i]) * k);
}

Frame buildFrame(List<double> P, bool bench) {
  const rd = m.pi / 180;
  final R = P[0], Tt = P[1], H = P[2], K = P[3], S = P[4], A = P[5], E = P[6];
  final H2 = P[7], K2 = P[8], S2 = P[9], F = P[10], LA = P[11];
  final T = Tt * rd;
  final up = <double>[0, m.cos(T), m.sin(T)], nf = <double>[0, -m.sin(T), m.cos(T)];
  final O = <double>[0, 0, 0];
  final mid = _ad(O, up, .3), nb = _ad(O, up, .6), hd = _ad(nb, up, .22);
  final sg = <Seg>[];
  void add(List<double> a, List<double> b, double r, List<String> t) => sg.add(Seg(a, b, r, t));
  add(O, mid, .1, ['abs']);
  add(_ad(mid, nf, -.07), _ad(nb, nf, -.07), .11, ['back']);
  add(_ad(mid, nf, .03), _ad(nb, nf, .03), .12, ['chest']);
  add(hd, hd, .1, []);
  add(nb, hd, .05, ['neck']);
  add(_ad(O, nf, -.07), _ad(mid, nf, -.07), .11, ['lowerback']);
  final gl = _ad(O, nf, -.08);
  add(gl, gl, .1, ['glutes']);
  for (final s in [1.0, -1.0]) {
    final sh = <double>[s * .2, nb[1], nb[2]];
    final sa = s > 0 ? S : S2, la = s > 0 ? H : H2, lk = s > 0 ? K : K2, Ar = A * rd;
    final v = <double>[0, -m.cos(sa * rd), m.sin(sa * rd)];
    final u = _nm(<double>[s * m.sin(Ar) * v[1].abs(), v[1] * m.cos(Ar), v[2]]);
    final el = _ad(sh, u, .3);
    final th = (sa + E) * rd;
    final w = <double>[0, -m.cos(th), m.sin(th)];
    final fx = s * m.sin(Ar) * m.max(0.0, -w[1]) * (1 - m.min(E, 180.0) / 180);
    final wr = _ad(el, _nm(<double>[fx, w[1], w[2]]), .28);
    add(sh, sh, .075, ['shoulders']);
    add(sh, el, .052, ['biceps', 'triceps']);
    add(el, wr, .042, ['forearms']);
    add(wr, wr, .045, ['forearms']);
    final hp = <double>[s * .1, 0, 0];
    final lar = LA * rd, h = la * rd;
    final tv = <double>[0, -m.cos(h), m.sin(h)];
    final tu = _nm(<double>[s * m.sin(lar) * tv[1].abs(), tv[1] * m.cos(lar), tv[2]]);
    final kn = _ad(hp, tu, .44);
    final q = (la - lk) * rd;
    final sv = <double>[0, -m.cos(q), m.sin(q)];
    final su = _nm(<double>[s * m.sin(lar) * sv[1].abs(), sv[1] * m.cos(lar), sv[2]]);
    final an = _ad(kn, su, .44);
    final fa = q - F * rd;
    final toe = _ad(an, <double>[0, m.sin(fa), m.cos(fa)], .17);
    add(hp, kn, .082, ['quads', 'hams']);
    add(kn, an, .062, ['calves']);
    add(an, toe, .04, ['calves']);
  }
  final rr = R * rd, cs = m.cos(rr), sn = m.sin(rr);
  List<double> tr(List<double> q) => <double>[q[0], q[1] * cs - q[2] * sn, q[1] * sn + q[2] * cs];
  for (final x in sg) {
    x.a = tr(x.a);
    x.b = tr(x.b);
  }
  final lying = R < -45;
  final src = (lying && bench) ? sg.where((x) => x.tags.contains('calves')).toList() : sg;
  var g = 1e9;
  for (final x in src) {
    g = m.min(g, m.min(x.a[1] - x.r, x.b[1] - x.r));
  }
  for (final x in sg) {
    x.a[1] -= g;
    x.b[1] -= g;
  }
  return Frame(sg, lying);
}

class Viewer extends StatefulWidget {
  final String pt;
  final List<String> pri, sec;
  const Viewer(this.pt, this.pri, this.sec, {super.key});
  @override
  State<Viewer> createState() => _VS();
}

class _VS extends State<Viewer> with SingleTickerProviderStateMixin {
  late final Pat def;
  late final Ticker tk;
  double t = 0, yaw = .7, pitch = .15, speed = 1;
  bool paused = false;
  Duration last = Duration.zero;
  late List<double> ce;
  late double rad;

  @override
  void initState() {
    super.initState();
    def = PT[widget.pt]!;
    final mn = <double>[1e9, 1e9, 1e9], mx = <double>[-1e9, -1e9, -1e9];
    for (var i = 0; i < 12; i++) {
      for (final s in buildFrame(mixPose(def.poses, i / 12), def.bench).segs) {
        for (final q in [s.a, s.b]) {
          for (var j = 0; j < 3; j++) {
            mn[j] = m.min(mn[j], q[j]);
            mx[j] = m.max(mx[j], q[j]);
          }
        }
      }
    }
    ce = [for (var j = 0; j < 3; j++) (mn[j] + mx[j]) / 2];
    rad = m.max(mx[0] - mn[0], m.max(mx[1] - mn[1], mx[2] - mn[2])) / 2 + .2;
    tk = createTicker((d) {
      final dt = m.min(.05, (d - last).inMicroseconds / 1e6);
      last = d;
      if (!paused) t = (t + dt * speed / 2.6) % 1;
      setState(() {});
    })..start();
  }

  @override
  void dispose() {
    tk.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) {
    final fr = buildFrame(mixPose(def.poses, t), def.bench);
    return Column(children: [
      GestureDetector(
          onPanUpdate: (d) {
            yaw += d.delta.dx * .012;
            pitch = (pitch + d.delta.dy * .006).clamp(-.2, .9).toDouble();
          },
          child: Container(
              height: 290,
              width: double.infinity,
              decoration: BoxDecoration(color: c.c2, borderRadius: BorderRadius.circular(16)),
              child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: CustomPaint(painter: _Pt(fr, yaw, pitch, ce, rad, c.dk, widget.pri, widget.sec, def.bench))))),
      const SizedBox(height: 8),
      Row(children: [
        Expanded(
            child: btn(c, paused ? 'تشغيل' : 'إيقاف', () => setState(() => paused = !paused),
                ghost: true, i: paused ? Icons.play_arrow : Icons.pause)),
        const SizedBox(width: 8),
        Expanded(
            child: btn(c, speed < 1 ? 'عادي' : 'بطيء', () => setState(() => speed = speed < 1 ? 1 : .4),
                ghost: true, i: Icons.slow_motion_video)),
        const SizedBox(width: 8),
        Expanded(
            child: btn(c, 'إعادة', () => setState(() {
                  yaw = .7;
                  pitch = .15;
                }), ghost: true, i: Icons.refresh)),
      ]),
      const SizedBox(height: 4),
      Text('اسحب بإصبعك على المجسم لتدويره', style: TextStyle(fontSize: 12, color: c.mu)),
    ]);
  }
}

class _L {
  final List<double> a, b;
  final double r;
  final List<String> tags;
  _L(this.a, this.b, this.r, this.tags);
}

class _Pt extends CustomPainter {
  final Frame fr;
  final double yaw, pitch, rad;
  final List<double> ce;
  final bool dark, bench;
  final List<String> pri, sec;
  _Pt(this.fr, this.yaw, this.pitch, this.ce, this.rad, this.dark, this.pri, this.sec, this.bench);

  @override
  void paint(Canvas cv, Size sz) {
    final W = sz.width, Hh = sz.height;
    final cy = m.cos(yaw), sy = m.sin(yaw), cp = m.cos(pitch), sp = m.sin(pitch);
    final d = rad * 4, sc0 = m.min(W, Hh) * .44 / rad;
    List<double> pj(List<double> q) {
      final x = q[0] - ce[0], y = q[1] - ce[1], z = q[2] - ce[2];
      final x1 = x * cy + z * sy, z1 = -x * sy + z * cy;
      final y2 = y * cp - z1 * sp, z2 = y * sp + z1 * cp;
      final f = d / (d + z2);
      return [W / 2 + x1 * sc0 * f, Hh * .5 - y2 * sc0 * f, z2, sc0 * f];
    }

    final base = dark ? const Color(0xFF5F6D86) : const Color(0xFFA5B0C2);
    final floor = dark ? const Color(0xFF1C2330) : const Color(0xFFE1E6EE);
    final path = Path();
    for (var i = 0; i < 24; i++) {
      final a = i / 24 * 6.2832;
      final q = pj([ce[0] + m.cos(a) * rad * 1.3, 0, ce[2] + m.sin(a) * rad * 1.3]);
      i == 0 ? path.moveTo(q[0], q[1]) : path.lineTo(q[0], q[1]);
    }
    cv.drawPath(path, Paint()..color = floor);
    final L = <_L>[for (final s in fr.segs) _L(pj(s.a), pj(s.b), s.r, s.tags)];
    if (bench && fr.lying) {
      final tor = fr.segs.firstWhere((s) => s.tags.contains('back'));
      final by = m.min(tor.a[1], tor.b[1]) - .18;
      final zs = <double>[];
      for (final s in fr.segs.where((s) => s.tags.contains('abs') || s.tags.contains('back'))) {
        zs..add(s.a[2])..add(s.b[2]);
      }
      var zmin = zs.first, zmax = zs.first;
      for (final z in zs) {
        if (z < zmin) zmin = z;
        if (z > zmax) zmax = z;
      }
      final z0 = zmin - .25, z1 = zmax + .1;
      L.add(_L(pj([0, by, z0]), pj([0, by, z1]), .07, ['bench']));
    }
    L.sort((p, q) => (q.a[2] + q.b[2]).compareTo(p.a[2] + p.b[2]));
    final pulse = .78 + .22 * m.sin(DateTime.now().millisecondsSinceEpoch / 180);
    for (final s in L) {
      var col = s.tags.isNotEmpty && s.tags[0] == 'bench'
          ? (dark ? const Color(0xFF3A4254) : const Color(0xFFC3CBD8))
          : base;
      var al = 1.0;
      final isP = pri.contains('full') || pri.contains('fullbody') || s.tags.any((x) => pri.contains(x));
      final isS = !isP && s.tags.any((x) => sec.contains(x));
      if (isP) {
        col = const Color(0xFFFF4D6D);
        al = pulse;
      } else if (isS) {
        col = const Color(0xFFFFB020);
        al = .9;
      }
      final p = Paint()
        ..color = col.withOpacity(al)
        ..strokeWidth = m.max(2.0, s.r * 2 * (s.a[3] + s.b[3]) / 2)
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      cv.drawLine(Offset(s.a[0], s.a[1]), Offset(s.b[0], s.b[1]), p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter o) => true;
}
