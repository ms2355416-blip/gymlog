import 'dart:math' as m;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'rig.dart';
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
  final String eq, name;
  const Viewer(this.pt, this.pri, this.sec, {this.eq = '', this.name = '', super.key});
  @override
  State<Viewer> createState() => _VS();
}

class _VS extends State<Viewer> with SingleTickerProviderStateMixin {
  late final Rig rig;
  late final Ticker tk;
  double t = 0, yaw = .7, pitch = .15, speed = 1;
  bool paused = false;
  Duration last = Duration.zero;
  late V ce;
  late double rad;

  @override
  void initState() {
    super.initState();
    rig = Rig(widget.pt, eq: widget.eq, name: widget.name);
    // إطار الكاميرا بيغطي الحركة كلها، فمفيش طرف بيخرج بره الصورة في أي زاوية
    final all = <V>[];
    for (var i = 0; i < 8; i++) {
      final s = buildScene(rig, i / 8);
      for (final tri in s.t) {
        if (tri.tag == 'cable') continue;
        all..add(s.v[tri.a])..add(s.v[tri.b])..add(s.v[tri.c]);
      }
    }
    var lo = all.first, hi = all.first;
    for (final q in all) {
      lo = V(m.min(lo.x, q.x), m.min(lo.y, q.y), m.min(lo.z, q.z));
      hi = V(m.max(hi.x, q.x), m.max(hi.y, q.y), m.max(hi.z, q.z));
    }
    ce = (lo + hi) * .5;
    rad = all.fold<double>(0, (r, q) => m.max(r, (q - ce).len)) + .03;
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
    final scene = buildScene(rig, t);
    return Column(children: [
      GestureDetector(
          onPanUpdate: (d) {
            yaw += d.delta.dx * .012;
            pitch = (pitch + d.delta.dy * .006).clamp(-.2, .9).toDouble();
          },
          child: Container(
              height: 290,
              width: double.infinity,
              decoration: BoxDecoration(color: c.c2, borderRadius: BorderRadius.circular(14)),
              child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: CustomPaint(painter: _Pt(scene, yaw, pitch, ce, rad, c.dk, widget.pri, widget.sec))))),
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

class _Pt extends CustomPainter {
  final Mesh msh;
  final double yaw, pitch, rad;
  final V ce;
  final bool dark;
  final List<String> pri, sec;
  _Pt(this.msh, this.yaw, this.pitch, this.ce, this.rad, this.dark, this.pri, this.sec);

  @override
  void paint(Canvas cv, Size sz) {
    final w = sz.width, h = sz.height;
    final cy = m.cos(yaw), sy = m.sin(yaw), cp = m.cos(pitch), sp = m.sin(pitch);
    final d = rad * 5, sc = m.min(w, h) * .49 / rad;
    V view(V q) {
      final p = q - ce;
      final x1 = p.x * cy + p.z * sy, z1 = -p.x * sy + p.z * cy;
      return V(x1, p.y * cp - z1 * sp, p.y * sp + z1 * cp);
    }

    Offset proj(V q) {
      final f = d / (d + q.z);
      return Offset(w / 2 + q.x * sc * f, h / 2 - q.y * sc * f);
    }

    final floor = Path();
    for (var i = 0; i < 24; i++) {
      final a = i / 24 * 6.2832;
      final q = proj(view(V(ce.x + m.cos(a) * rad * .9, 0, ce.z + m.sin(a) * rad * .9)));
      i == 0 ? floor.moveTo(q.dx, q.dy) : floor.lineTo(q.dx, q.dy);
    }
    cv.drawPath(floor, Paint()..color = dark ? const Color(0xFF1C2330) : const Color(0xFFE1E6EE));

    final vv = [for (final q in msh.v) view(q)];
    final pp = [for (final q in vv) proj(q)];
    final order = List<int>.generate(msh.t.length, (i) => i);
    final depth = [for (final t in msh.t) vv[t.a].z + vv[t.b].z + vv[t.c].z];
    order.sort((a, b) => depth[b].compareTo(depth[a]));

    final light = const V(-.4, .7, -.6).unit;
    final pulse = .88 + .12 * m.sin(DateTime.now().millisecondsSinceEpoch / 180);
    final all = pri.contains('full') || pri.contains('fullbody');
    final base = dark ? const Color(0xFF969CAC) : const Color(0xFFA5ADBE);
    final pos = <Offset>[], col = <Color>[];
    for (final i in order) {
      final t = msh.t[i];
      var n = (vv[t.b] - vv[t.a]).cross(vv[t.c] - vv[t.a]).unit;
      if (n.z > 0) n = n * -1;
      var k = .45 + .55 * m.max(0.0, n.dot(light));
      var c = base;
      if (t.tag == 'eq') {
        c = dark ? const Color(0xFFE4E2DC) : const Color(0xFF3A3F48);
      } else if (t.tag == 'bench' || t.tag == 'cable') {
        c = dark ? const Color(0xFF5F5F6C) : const Color(0xFF8A909C);
      } else if (pri.contains(t.tag) || all) {
        c = const Color(0xFFFF4D6D);
        k *= pulse;
      } else if (sec.contains(t.tag)) {
        c = const Color(0xFFFFB020);
      }
      final shade = Color.fromARGB(255, (c.red * k).round(), (c.green * k).round(), (c.blue * k).round());
      pos..add(pp[t.a])..add(pp[t.b])..add(pp[t.c]);
      col..add(shade)..add(shade)..add(shade);
    }
    cv.drawVertices(ui.Vertices(ui.VertexMode.triangles, pos, colors: col), BlendMode.dst, Paint());
  }

  @override
  bool shouldRepaint(covariant CustomPainter o) => true;
}
