/// هيكل ومجسم ثلاثي الأبعاد لشخصية رياضية بدون ملامح. حساب فقط (من غير واجهة) عشان يتختبر.
/// المحاور: y لأعلى، z للأمام، x للجنب (الموجب = الطرف L).
import 'dart:math' as m;
import 'data.dart';

class V {
  final double x, y, z;
  const V(this.x, this.y, this.z);
  V operator +(V o) => V(x + o.x, y + o.y, z + o.z);
  V operator -(V o) => V(x - o.x, y - o.y, z - o.z);
  V operator *(double k) => V(x * k, y * k, z * k);
  double dot(V o) => x * o.x + y * o.y + z * o.z;
  V cross(V o) => V(y * o.z - z * o.y, z * o.x - x * o.z, x * o.y - y * o.x);
  double get len => m.sqrt(dot(this));
  V get unit {
    final l = len;
    return l > 1e-9 ? this * (1 / l) : const V(0, 1, 0);
  }
}

const double kUpperArm = .30, kForeArm = .28, kHand = .07, kThigh = .44, kShin = .44, kFoot = .17;
const double _rd = m.pi / 180;
const V _x = V(1, 0, 0);

/// حدود حركة المفاصل بالدرجات، بترتيب معاملات الوضع:
/// الجسم، الجذع، ورك L، ركبة L، كتف L، إبعاد الذراع، كوع، ورك R، ركبة R، كتف R، القدم، إبعاد الرجل.
const List<List<double>> kJointLimits = [
  [-120, 120], [-35, 85], [-30, 130], [0, 150], [-90, 180], [0, 95],
  [0, 150], [-30, 130], [0, 150], [-90, 180], [-20, 55], [0, 45],
];

typedef Joints = Map<String, V>;

/// سينماتيكا أمامية: من زوايا المفاصل لمواضعها. أطوال العظام ثابتة دايمًا.
Joints forwardKinematics(List<double> p, double extraL, double extraR) {
  final t = p[1] * _rd;
  final up = V(0, m.cos(t), m.sin(t));
  const o = V(0, 0, 0);
  final j = <String, V>{'pelvis': o, 'mid': up * .3, 'neck': up * .6, 'head': up * .82};
  for (var i = 0; i < 2; i++) {
    final s = i == 0 ? 1.0 : -1.0, n = i == 0 ? 'L' : 'R';
    final sa = i == 0 ? p[4] : p[9], la = i == 0 ? p[2] : p[7], lk = i == 0 ? p[3] : p[8];
    final ab = m.min(95.0, p[5] + (i == 0 ? extraL : extraR)) * _rd, el0 = p[6];
    final sh = V(s * .2, up.y * .56, up.z * .56);
    final v = V(0, -m.cos(sa * _rd), m.sin(sa * _rd));
    final u = V(s * m.sin(ab) * m.max(v.y.abs(), .35), v.y * m.cos(ab), v.z).unit;
    final el = sh + u * kUpperArm;
    final th = (sa + el0) * _rd;
    final w = V(0, -m.cos(th), m.sin(th));
    final fx = s * m.sin(ab) * m.max(0.0, -w.y) * (1 - m.min(el0, 180.0) / 180);
    final d = V(fx, w.y, w.z).unit;
    final wr = el + d * kForeArm;
    final hp = V(s * .1, 0, 0);
    final lar = p[11] * _rd, h = la * _rd;
    final tv = V(0, -m.cos(h), m.sin(h));
    final kn = hp + V(s * m.sin(lar) * tv.y.abs(), tv.y * m.cos(lar), tv.z).unit * kThigh;
    final q = (la - lk) * _rd;
    final sv = V(0, -m.cos(q), m.sin(q));
    final an = kn + V(s * m.sin(lar) * sv.y.abs(), sv.y * m.cos(lar), sv.z).unit * kShin;
    final fa = q - p[10] * _rd;
    j['sh$n'] = sh;
    j['el$n'] = el;
    j['wr$n'] = wr;
    j['hand$n'] = wr + d * kHand;
    j['hip$n'] = hp;
    j['kn$n'] = kn;
    j['an$n'] = an;
    j['toe$n'] = an + V(0, m.sin(fa), m.cos(fa)) * kFoot;
  }
  final r = p[0] * _rd, c = m.cos(r), sn = m.sin(r);
  return j.map((k, q) => MapEntry(k, V(q.x, q.y * c - q.z * sn, q.y * sn + q.z * c)));
}

/// سينماتيكا عكسية بعظمتين. [pole] اتجاه انثناء المفصل الأوسط.
List<V> solveIk(V root, V target, double l1, double l2, V pole) {
  final d = target - root;
  final dist = d.len.clamp((l1 - l2).abs() + .02, l1 + l2 - .001).toDouble();
  final a = d.unit;
  final ca = ((l1 * l1 + dist * dist - l2 * l2) / (2 * l1 * dist)).clamp(-1.0, 1.0).toDouble();
  final pp = (pole - a * pole.dot(a)).unit;
  return [root + a * (l1 * ca) + pp * (l1 * m.sqrt(1 - ca * ca)), root + a * dist];
}

void _move(Joints j, V d) {
  for (final k in j.keys.toList()) {
    j[k] = j[k]! + d;
  }
}

void _plantLeg(Joints j, String n, V target) {
  final hp = j['hip$n']!, kn = j['kn$n']!, an = j['an$n']!;
  var pole = kn - (hp + an) * .5;
  if (pole.len < .02) pole = const V(0, 0, 1);
  final r = solveIk(hp, target, kThigh, kShin, pole);
  j['kn$n'] = r[0];
  j['an$n'] = r[1];
  j['toe$n'] = j['toe$n']! + (r[1] - an);
}

void _reachArm(Joints j, String n, V hand, V pole) {
  final r = solveIk(j['sh$n']!, hand, kUpperArm, kForeArm + kHand, pole);
  j['el$n'] = r[0];
  j['wr$n'] = r[0] + (r[1] - r[0]).unit * kForeArm;
  j['hand$n'] = r[1];
}

/// محاور الجذع: لأعلى، للجنب، للأمام.
List<V> torsoFrame(Joints j) {
  final up = (j['neck']! - j['pelvis']!).unit, lat = (j['shL']! - j['shR']!).unit;
  return [up, lat, lat.cross(up).unit];
}

/// هل الساعد أو الإيد داخلين جوه الجذع؟
bool armHitsTorso(Joints j, String n) {
  final f = torsoFrame(j);
  final el = j['el$n']!, wr = j['wr$n']!;
  for (final p in [el, (el + wr) * .5, wr, j['hand$n']!]) {
    final d = p - j['pelvis']!;
    final a = d.dot(f[0]), x = d.dot(f[1]) / .185, z = d.dot(f[2]) / .135;
    if (a > -.08 && a < .58 && x * x + z * z < 1) return true;
  }
  return false;
}

/// طريقة تثبيت الجسم حسب نوع الحركة (إيه اللي بيفضل ثابت في مكانه).
String _modeOf(String pt, String eq) {
  switch (pt) {
    case 'press':
    case 'fly':
      return 'bench';
    case 'pushup':
    case 'climber':
      return 'prone';
    case 'bridge':
    case 'hambr':
      return 'bridge';
    case 'legext':
    case 'kneeiso':
      return 'seat';
    case 'legcurl':
      return 'table';
    case 'hang':
      return 'bar';
    case 'pull':
      return eq == 'pullbar' || eq == 'dip' || eq.isEmpty ? 'bar' : 'feet';
    case 'crunch':
    case 'legraise':
    case 'deadbug':
    case 'plank':
    case 'hyper':
      return 'floor';
    case 'run':
    case 'jack':
    case 'carry':
    case 'balance':
      return 'ground';
    case 'lunge':
      return 'foot';
    case 'calf':
    case 'heeldrop':
    case 'calfiso':
      return 'toe';
    default:
      return 'feet';
  }
}

class Rig {
  final String pt, eq, name;
  final Pat def;
  late final String mode;
  double? _incline;
  double _extraL = 0, _extraR = 0, _lift = 0;
  Joints? _ref;

  Rig(this.pt, {this.eq = '', this.name = ''}) : def = PT[pt]! {
    mode = _modeOf(pt, eq);
    if (pt == 'press') {
      if (name.contains('مائل')) _incline = -58;
      if (name.contains('سفلي')) _incline = -105;
    }
    if (mode == 'floor') {
      var lo = 1e9;
      for (var i = 0; i < 16; i++) {
        for (final q in forwardKinematics(params(i / 16), 0, 0).values) {
          lo = m.min(lo, q.y - .09);
        }
      }
      _lift = -lo;
    }
    _ref = mode == 'prone' ? _prone(0, null) : _solve(0, null);
    if (const ['feet', 'toe', 'foot', 'ground', 'bar', 'bench', 'seat'].contains(mode)) _clearTorso();
  }

  /// أوزان البار على الضهر أو الأكتاف في السكوات والطعنات.
  bool get wearsBar => (pt == 'squat' || pt == 'lunge') && (eq == 'bar' || eq == 'smith' || eq == 'trap');

  /// زوايا المفاصل في اللحظة [t] (0..1) بتسارع ناعم ومن غير ما تعدي حدود المفاصل.
  List<double> params(double t) {
    final k = (1 - m.cos(t * 2 * m.pi)) / 2;
    final p = List<double>.generate(12, (i) => (def.poses[0][i] + (def.poses[1][i] - def.poses[0][i]) * k).clamp(kJointLimits[i][0], kJointLimits[i][1]).toDouble());
    if (_incline != null) p[0] = _incline!;
    return p;
  }

  // أقل إبعاد إضافي للذراع يمنع دخولها في الجذع طول الحركة (ثابت، فمفيش اهتزاز).
  void _clearTorso() {
    var best = [0.0, 0.0];
    for (var side = 0; side < 2; side++) {
      for (var d = 0.0; d <= 48; d += 3) {
        _extraL = side == 0 ? d : 0;
        _extraR = side == 1 ? d : 0;
        best[side] = d;
        var hit = false;
        for (var i = 0; i < 16 && !hit; i++) {
          hit = armHitsTorso(_solve(i / 16, _ref), side == 0 ? 'L' : 'R');
        }
        if (!hit) break;
      }
    }
    _extraL = best[0];
    _extraR = best[1];
  }

  // الضغط والتسلق: المشطين والإيدين ثابتين على الأرض والجسم بيطلع وينزل.
  Joints _prone(double t, Joints? ref) {
    final p = params(t);
    final climb = pt == 'climber';
    const arm = kForeArm + kHand;
    final reach = climb
        ? (kUpperArm + arm) * .99
        : m.sqrt(kUpperArm * kUpperArm + arm * arm + 2 * kUpperArm * arm * m.cos(m.min(p[6], 125.0) * _rd)) * .99;
    final base = List<double>.of(p);
    if (!climb) base[2] = base[3] = base[7] = base[8] = 0;
    final straight = List<double>.of(base)..[2] = 0..[3] = 0..[7] = 0..[8] = 0;
    var lo = 45.0, hi = 100.0;
    late Joints j;
    late V toe;
    for (var i = 0; i < 24; i++) {
      final r = (lo + hi) / 2;
      base[0] = straight[0] = r;
      j = forwardKinematics(base, _extraL, _extraR);
      toe = climb ? forwardKinematics(straight, _extraL, _extraR)['toeL']! : j['toeL']!;
      if (j['shL']!.y - toe.y - .02 > reach) {
        lo = r;
      } else {
        hi = r;
      }
    }
    _move(j, V(0, .02 - toe.y, -.75 - toe.z));
    for (var i = 0; i < 2; i++) {
      final n = i == 0 ? 'L' : 'R', sh = j['sh$n']!;
      final hand = ref == null ? V(sh.x * 1.15, .04, sh.z + .02) : ref['hand$n']!;
      _reachArm(j, n, hand, V((i == 0 ? 1 : -1) * .7, .1, -1));
    }
    return j;
  }

  Joints _solve(double t, Joints? ref) {
    final j = forwardKinematics(params(t), _extraL, _extraR);
    double low() => [j['anL']!.y, j['anR']!.y, j['toeL']!.y, j['toeR']!.y].reduce(m.min);
    V mid(Joints q, String k) => (q['${k}L']! + q['${k}R']!) * .5;
    if (mode == 'feet' || mode == 'ground' || mode == 'foot' || mode == 'toe') _move(j, V(0, .045 - low(), 0));
    if (mode == 'feet' && ref != null) {
      _move(j, mid(ref, 'an') - mid(j, 'an'));
      _plantLeg(j, 'L', ref['anL']!);
      _plantLeg(j, 'R', ref['anR']!);
    }
    if (mode == 'foot' && ref != null) {
      final a = j['anR']!, b = ref['anR']!;
      _move(j, V(b.x - a.x, 0, b.z - a.z));
    }
    if (mode == 'toe' && ref != null) _move(j, mid(ref, 'toe') - mid(j, 'toe'));
    if (mode == 'bar') _move(j, const V(0, 2.1, 0) - mid(j, 'hand'));
    if (mode == 'floor') _move(j, V(0, _lift, 0));
    if (mode == 'seat') _move(j, const V(0, .6, 0) - j['pelvis']!);
    if (mode == 'table') _move(j, const V(0, .62, 0) - j['pelvis']!);
    if (mode == 'bench') {
      _move(j, const V(0, .56, .1) - j['pelvis']!);
      final z = j['pelvis']!.z + .5;
      _plantLeg(j, 'L', V(.24, .07, z));
      _plantLeg(j, 'R', V(-.24, .07, z));
      _flatFeet(j);
    }
    if (mode == 'bridge') {
      _move(j, const V(0, .13, -.55) - mid(j, 'sh'));
      for (var i = 0; i < 2; i++) {
        final n = i == 0 ? 'L' : 'R';
        _plantLeg(j, n, ref == null ? V((i == 0 ? 1 : -1) * .14, .07, j['hip$n']!.z + .52) : ref['an$n']!);
      }
      _flatFeet(j);
    }
    return j;
  }

  void _flatFeet(Joints j) {
    for (final n in ['L', 'R']) {
      final a = j['an$n']!;
      j['toe$n'] = V(a.x, .04, a.z + .16);
    }
  }

  /// مواضع المفاصل في اللحظة [t].
  Joints pose(double t) {
    final j = mode == 'prone' ? _prone(t, _ref) : _solve(t, _ref);
    if (wearsBar) {
      final f = torsoFrame(j), front = name.contains('أمامي'), c = barRack(j);
      for (var i = 0; i < 2; i++) {
        final s = i == 0 ? 1.0 : -1.0;
        _reachArm(j, i == 0 ? 'L' : 'R', c + f[1] * (s * (front ? .24 : .36)), const V(0, -1, 0) + f[2] * (front ? 1.0 : -.5));
      }
    }
    return j;
  }

  V barRack(Joints j) {
    final f = torsoFrame(j);
    return j['neck']! + f[0] * -.04 + f[2] * (name.contains('أمامي') ? .13 : -.12);
  }
}

// ---------------------------------------------------------------- المجسم

class Tri {
  final int a, b, c;
  final String tag;
  const Tri(this.a, this.b, this.c, this.tag);
}

class Mesh {
  final List<V> v = [];
  final List<Tri> t = [];

  /// أنبوب ناعم متصل بيمر بالنقط [pts]؛ كل حلقة بتشارك رؤوسها مع اللي بعدها فمفيش انفصال عند المفاصل.
  void tube(List<V> pts, List<double> rx, List<double> rz, V u0, String Function(int, bool) tag, int sides, {bool cap = true, double capK = .6}) {
    final n = pts.length, rings = <int>[];
    var u = u0;
    for (var i = 0; i < n; i++) {
      final d = (pts[m.min(i + 1, n - 1)] - pts[m.max(i - 1, 0)]).unit;
      var uu = u - d * u.dot(d);
      if (uu.len < 1e-4) uu = const V(0, 0, 1) - d * d.z;
      u = uu.unit;
      final w = d.cross(u);
      rings.add(v.length);
      for (var k = 0; k < sides; k++) {
        final a = 2 * m.pi * k / sides;
        v.add(pts[i] + u * (m.cos(a) * rx[i]) + w * (m.sin(a) * rz[i]));
      }
    }
    for (var i = 0; i < n - 1; i++) {
      for (var k = 0; k < sides; k++) {
        final a = rings[i] + k, b = rings[i] + (k + 1) % sides, c = a + sides, d = b + sides;
        final g = tag(i, m.sin(2 * m.pi * (k + .5) / sides) > 0);
        t
          ..add(Tri(a, b, d, g))
          ..add(Tri(a, d, c, g));
      }
    }
    if (!cap) return;
    for (final end in [0, n - 1]) {
      final sg = end == 0 ? -1.0 : 1.0;
      final d = (pts[m.min(end + 1, n - 1)] - pts[m.max(end - 1, 0)]).unit;
      final ci = v.length;
      v.add(pts[end] + d * (sg * m.min(rx[end], rz[end]) * capK));
      final g = tag(m.min(end, n - 2), true);
      for (var k = 0; k < sides; k++) {
        final a = rings[end] + k, b = rings[end] + (k + 1) % sides;
        t.add(sg > 0 ? Tri(a, b, ci, g) : Tri(b, a, ci, g));
      }
    }
  }

  void rod(V a, V b, double r, String tag, {int sides = 8}) {
    final d = (b - a).unit;
    tube([a, b], [r, r], [r, r], d.z.abs() < .9 ? const V(0, 0, 1) : _x, (i, f) => tag, sides, capK: 0);
  }

  void disc(V c, V axis, double r, double w) => rod(c - axis * (w / 2), c + axis * (w / 2), r, 'eq', sides: 12);
}

// (نسبة على طول الطرف، نصف القطر)
const List<List<double>> _armR = [[0, .060], [.10, .068], [.28, .056], [.42, .046], [.5, .040], [.60, .046], [.72, .040], [.88, .028], [1, .025]];
const List<List<double>> _legR = [[0, .090], [.14, .092], [.32, .072], [.46, .051], [.52, .052], [.64, .062], [.76, .047], [.90, .031], [1, .032]];

double _prof(List<List<double>> tab, double f) {
  for (var i = 0; i + 1 < tab.length; i++) {
    final a = tab[i], b = tab[i + 1];
    if (f <= b[0]) return a[1] + (b[1] - a[1]) * (f - a[0]) / (b[0] - a[0]);
  }
  return tab.last[1];
}

// خط منتصف الطرف مع استدارة ناعمة عند المفصل (الوزن متوزع على العظمتين).
List<V> _limb(V a, V j, V b, List<double> fr) {
  const nn = 9, blend = .09;
  final l1 = (j - a).len, l = l1 + (b - j).len;
  final p0 = j + (a - j).unit * blend, p2 = j + (b - j).unit * blend;
  return [
    for (var i = 0; i <= 2 * nn; i++)
      () {
        final f = i / (2 * nn), d = f * l;
        fr.add(f);
        if ((d - l1).abs() < blend) {
          final k = (d - (l1 - blend)) / (2 * blend);
          return p0 * ((1 - k) * (1 - k)) + j * (2 * k * (1 - k)) + p2 * (k * k);
        }
        return d < l1 ? a + (j - a).unit * d : j + (b - j).unit * (d - l1);
      }()
  ];
}

// الجذع: (ارتفاع، نصف العرض، نصف العمق، إزاحة للأمام)
const List<List<double>> _torso = [
  [-.085, .050, .040, -.004], [-.055, .108, .074, -.008], [-.01, .138, .094, -.012], [.06, .130, .092, -.008], [.15, .108, .078, 0],
  [.23, .105, .076, .004], [.32, .125, .088, .008], [.42, .158, .104, .010], [.49, .176, .098, .002], [.545, .170, .078, -.008],
  [.595, .105, .060, -.008], [.625, .050, .045, 0],
];
// الرأس: بيضاوي أملس من غير أي ملامح.
const List<List<double>> _head = [[-.105, .035, .040], [-.08, .066, .072], [-.04, .082, .090], [.01, .088, .098], [.06, .080, .088], [.095, .055, .062], [.113, .022, .026]];

Mesh buildBody(Joints j) {
  final msh = Mesh();
  final f = torsoFrame(j), up = f[0], lat = f[1], fw = f[2];
  final p = j['pelvis']!;
  msh.tube([for (final r in _torso) p + up * r[0] + fw * r[3]], [for (final r in _torso) r[1]], [for (final r in _torso) r[2]], lat, (i, front) {
    final h = (_torso[i][0] + _torso[i + 1][0]) / 2;
    if (h < .08) return front && h > 0 ? 'abs' : (!front ? 'glutes' : 'base');
    if (h < .30) return front ? 'abs' : 'lowerback';
    if (front && h < .55) return 'chest';
    return !front ? 'back' : 'base';
  }, 16);
  final nk = p + up * .60, hd = j['head']!;
  msh.tube([for (final k in [0.0, .35, .7]) nk + (hd - nk) * k], [.052, .045, .044], [.052, .045, .046], lat, (i, x) => 'neck', 10, cap: false);
  final hu = (hd - nk).unit;
  msh.tube([for (final r in _head) hd + hu * r[0]], [for (final r in _head) r[1]], [for (final r in _head) r[2]], lat, (i, x) => 'base', 14);
  for (var side = 0; side < 2; side++) {
    final sd = side == 0 ? 1.0 : -1.0, n = side == 0 ? 'L' : 'R';
    final sh = j['sh$n']!, el = j['el$n']!, wr = j['wr$n']!, hand = j['hand$n']!;
    final fr = <double>[];
    var pts = _limb(sh, el, wr, fr);
    var rr = [for (final k in fr) _prof(_armR, k)];
    msh.tube(pts, rr, rr, lat, (i, front) => fr[i] < .16 ? 'shoulders' : (fr[i] < .48 ? (front ? 'biceps' : 'triceps') : 'forearms'), 10);
    // الدالية: بتغطي مفصل الكتف وتتبع اتجاه العضد
    final a = (el - sh).unit;
    const dh = [-.055, -.025, .015, .065, .12], dr = [.030, .062, .074, .064, .050];
    msh.tube([for (final h in dh) sh + a * h], dr, dr, lat, (i, x) => 'shoulders', 10);
    msh.tube([p + up * .585 + lat * (sd * .03), p + up * .555 + lat * (sd * .13), sh], [.035, .045, .055], [.035, .045, .055], fw, (i, x) => i == 1 ? 'shoulders' : 'back', 8);
    final d = (hand - wr).unit;
    msh.tube([wr, wr + d * .035, wr + d * .07, wr + d * .10], [.024, .038, .035, .016], [.018, .022, .020, .012], fw, (i, x) => 'base', 8);
    final hp = j['hip$n']!, kn = j['kn$n']!, an = j['an$n']!, toe = j['toe$n']!;
    final lf = <double>[];
    pts = _limb(hp, kn, an, lf);
    rr = [for (final k in lf) _prof(_legR, k)];
    msh.tube(pts, rr, rr, lat, (i, front) => lf[i] < .48 ? (front ? 'quads' : 'hams') : (!front && lf[i] < .82 ? 'calves' : 'base'), 12);
    final ft = (toe - an).unit;
    msh.tube([an + ft * -.05, an + ft * .02, an + ft * .10, toe], [.028, .045, .048, .030], [.028, .038, .026, .016], lat, (i, x) => 'base', 8);
  }
  return msh;
}

/// الأوزان والأجهزة. الوسوم: eq (وزن)، bench (جهاز)، cable.
void addEquipment(Mesh msh, Rig r, Joints j) {
  final f = torsoFrame(j), up = f[0], fw = f[2];
  final eq = r.eq, hl = j['handL']!, hr = j['handR']!;
  final mid = (hl + hr) * .5;
  void barbell(V c, double plate) {
    msh.rod(c - _x * .62, c + _x * .62, .014, 'eq');
    msh.disc(c - _x * .56, _x, plate, .045);
    msh.disc(c + _x * .56, _x, plate, .045);
  }

  if (r.wearsBar) {
    barbell(r.barRack(j), .15);
  } else if (eq == 'bar' || eq == 'ez' || eq == 'smith' || eq == 'trap') {
    barbell(mid, .12);
  } else if (eq == 'db') {
    for (final h in [hl, hr]) {
      msh.rod(h - _x * .07, h + _x * .07, .013, 'eq');
      msh.disc(h - _x * .08, _x, .048, .035);
      msh.disc(h + _x * .08, _x, .048, .035);
    }
  } else if (eq == 'kb') {
    for (final h in r.pt == 'swing' ? [mid] : [hl, hr]) {
      msh.rod(h - _x * .04, h + _x * .04, .012, 'eq');
      final c = h + const V(0, -.085, 0);
      const ys = [.07, .04, 0.0, -.04, -.065], rs = [.02, .058, .072, .058, .025];
      msh.tube([for (final y in ys) c + V(0, y, 0)], rs, rs, _x, (i, x) => 'eq', 10);
    }
  } else if (eq == 'plate') {
    msh.disc(mid + fw * .02, fw, .13, .04);
  } else if (eq == 'cable' || eq == 'band') {
    for (var i = 0; i < 2; i++) {
      final s = i == 0 ? 1.0 : -1.0;
      final V anchor;
      if (r.pt == 'triover') {
        anchor = V(s * .3, .15, -.5);
      } else if (r.pt == 'pull' || r.pt == 'tri') {
        anchor = V(s * .3, 2.45, .55);
      } else if (r.pt == 'row') {
        anchor = V(s * .1, .75, 1.2);
      } else if (r.pt == 'curl' || r.pt == 'front') {
        anchor = V(s * .2, .05, .45);
      } else if (r.pt == 'hinge') {
        anchor = V(s * .1, .08, -.6);
      } else {
        anchor = V(s * 1.05, 1.3, 0);
      }
      msh.rod(i == 0 ? hl : hr, anchor, .006, 'cable', sides: 4);
    }
  }
  if (r.mode == 'bar') {
    msh.rod(mid - _x * .62, mid + _x * .62, .022, 'eq');
    for (final s in [1.0, -1.0]) {
      msh.rod(V(s * .62, 0, mid.z), V(s * .62, mid.y, mid.z), .022, 'bench');
    }
  }
  final p = j['pelvis']!;
  if (r.mode == 'bench') {
    final a = p + up * -.1 + fw * -.155, b = p + up * .9 + fw * -.155;
    msh.tube([a, b], [.15, .15], [.035, .035], _x, (i, x) => 'bench', 8);
    for (final q in [p + up * .05 + fw * -.17, p + up * .72 + fw * -.17]) {
      msh.rod(V(0, 0, q.z), q, .03, 'bench');
    }
  } else if (r.mode == 'table') {
    msh.tube([V(0, p.y - .15, -.35), V(0, p.y - .15, .7)], [.16, .16], [.035, .035], _x, (i, x) => 'bench', 8);
    for (final z in [-.25, .6]) {
      msh.rod(V(0, 0, z), V(0, p.y - .17, z), .03, 'bench');
    }
  } else if (r.mode == 'seat') {
    msh.tube([V(0, p.y - .13, -.16), V(0, p.y - .13, .26)], [.17, .17], [.035, .035], _x, (i, x) => 'bench', 8);
    msh.rod(const V(0, 0, .03), V(0, p.y - .15, .03), .035, 'bench');
    msh.tube([V(0, p.y - .08, -.17), V(0, p.y + .55, -.17)], [.14, .14], [.03, .03], _x, (i, x) => 'bench', 8);
  }
}

/// المشهد الكامل (الجسم + المعدات) في اللحظة [t].
Mesh buildScene(Rig r, double t) {
  final j = r.pose(t);
  final msh = buildBody(j);
  addEquipment(msh, r, j);
  return msh;
}
