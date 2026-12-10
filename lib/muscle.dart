import 'package:flutter/material.dart';
import 'data.dart';
import 'prog.dart' show LineChart;
import 'store.dart';
import 'strength.dart';
import 'ui.dart';
import 'work.dart' show showEx;

const _red = Color(0xFFE5484D);

class _Part {
  final String key; // مفتاح العضلة (chest, back...) أو '' لجزء غير قابل للاختيار
  final Path path;
  const _Part(this.key, this.path);
}

Path _rr(double x, double y, double w, double h, [double r = 8]) => Path()..addRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r)));
Path _ov(double x, double y, double w, double h) => Path()..addOval(Rect.fromLTWH(x, y, w, h));

// رسم مبسط للجسم على مساحة 200×380 (متماثل حول x=100). كل جزء قابل للضغط.
List<_Part> _parts(bool back) {
  final p = <_Part>[];
  void pair(String k, double x, double y, double w, double h, {bool oval = false, double r = 8}) {
    p.add(_Part(k, oval ? _ov(x, y, w, h) : _rr(x, y, w, h, r)));
    p.add(_Part(k, oval ? _ov(200 - x - w, y, w, h) : _rr(200 - x - w, y, w, h, r)));
  }

  p.add(_Part('', _ov(80, 4, 40, 44))); // الرأس
  p.add(_Part('neck', _rr(90, 48, 20, 16, 5)));
  pair('shoulders', 52, 64, 28, 28, oval: true);
  if (!back) {
    pair('chest', 70, 68, 30, 36, r: 12);
    p.add(_Part('abs', _rr(82, 106, 36, 62, 10)));
    pair('biceps', 38, 94, 16, 44, r: 8);
  } else {
    p.add(_Part('back', _rr(72, 66, 56, 58, 14)));
    p.add(_Part('lowerback', _rr(84, 126, 32, 34, 8)));
    pair('triceps', 38, 94, 16, 44, r: 8);
  }
  pair('forearms', 34, 142, 15, 52, r: 8);
  p.add(_Part('', _rr(76, 160, 48, 14, 6))); // الحوض
  if (back) p.add(_Part('glutes', _rr(72, 168, 56, 34, 14)));
  pair(back ? 'hams' : 'quads', 70, back ? 204 : 176, 28, back ? 80 : 96, r: 12);
  pair('calves', 72, 282, 22, 84, r: 10);
  return p;
}

class MusclePage extends StatefulWidget {
  const MusclePage({super.key});
  @override
  State<MusclePage> createState() => _MS();
}

class _MS extends State<MusclePage> {
  bool back = false;
  String? sel;

  void _tap(Offset o, Size s) {
    final k = s.width / 200;
    final pt = Offset(o.dx / k, o.dy / k);
    for (final part in _parts(back).reversed) {
      if (part.key.isNotEmpty && part.path.contains(pt)) {
        setState(() => sel = part.key);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext c) {
    final parts = _parts(back);
    final w = (MediaQuery.of(c).size.width * .62).clamp(200.0, 300.0).toDouble();
    final size = Size(w, w * 1.9);
    return Scaffold(
        appBar: AppBar(title: const Text('خريطة العضلات')),
        body: ListView(padding: const EdgeInsets.all(14), children: [
          segCtl(c, ['منظر أمامي', 'منظر خلفي'], back ? 1 : 0, (i) => setState(() {
                back = i == 1;
                if (sel != null && !_parts(back).any((p) => p.key == sel)) sel = null;
              })),
          gap(10),
          Center(
              child: GestureDetector(
                  onTapUp: (d) => _tap(d.localPosition, size),
                  child: CustomPaint(
                      size: size,
                      painter: _BodyPainter(parts, sel, size.width / 200, c.c2, c.ln)))),
          gap(8),
          Center(child: Text(sel == null ? 'اضغط على أي عضلة' : gName[sel] ?? '', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: sel == null ? c.mu : _red))),
          gap(10),
          if (sel != null) ..._detail(c, sel!)
        ]));
  }

  List<Widget> _detail(BuildContext c, String m) {
    final prim = EXS.where((e) => e.pri == m && e.cat.isEmpty).toList();
    final help = EXS.where((e) => e.pri != m && e.sec.contains(m) && e.cat.isEmpty).toList();
    final vol = weeklyVolume(m);
    final hasVol = vol.any((x) => x > 0);
    final stats = {for (final e in prim) e.n: exStat(e.n)};
    final changed = stats.values.where((s) => s.changePct != null).toList()..sort((a, b) => (b.lastDate ?? '').compareTo(a.lastDate ?? ''));

    Widget row(dynamic e) {
      final st = stats[e.n] ?? exStat(e.n);
      return Row(children: [
        Expanded(
            child: itemRow(c, e.n, st.any ? '${st.lastTxt}\n${st.bestTxt}' : '${e.en} • لم تسجله بعد', [if (st.changeTxt.isNotEmpty) st.changeTxt, eqName[e.eq] ?? ''], () => showEx(c, e), i: Icons.fitness_center)),
        IconButton(
            tooltip: 'سجّل الآن',
            onPressed: () {
              store.curEx = e.n;
              store.touch();
              Navigator.pop(c);
              store.go(0);
            },
            icon: const Icon(Icons.add_circle, color: kAc))
      ]);
    }

    return [
      h2(c, 'حجم التمرين الأسبوعي (آخر 8 أسابيع)'),
      card(
          c,
          hasVol
              ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  LineChart(vol),
                  Text('الحجم = الوزن × التكرارات للتمارين التي هذه العضلة هدفها الأساسي.', style: TextStyle(color: c.mu, fontSize: 11.5))
                ])
              : emptyState(c, Icons.show_chart, 'مفيش سجل لهذه العضلة بعد', 'سجّل أي تمرين لها وهيظهر تطورك هنا')),
      h2(c, 'تحليل تطور القوة'),
      card(
          c,
          changed.isEmpty
              ? Text('سجّل نفس التمرين في يومين مختلفين على الأقل ليظهر لك التحليل.', style: TextStyle(color: c.mu))
              : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  for (final s in changed.take(5))
                    Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Text('${s.ex}: ${s.trend} (${s.changePct! >= 0 ? '+' : ''}${s.changePct!.toStringAsFixed(0)}%) مقارنة بالأسابيع السابقة', style: TextStyle(color: s.changePct! >= 3 ? kGood : (s.changePct! <= -3 ? kWarn : c.tx)))),
                  Text('تقدير تقريبي من سجلاتك (وزن × تكرارات). تذبذب بسيط طبيعي.', style: TextStyle(color: c.mu, fontSize: 11.5))
                ])),
      h2(c, 'تمارين ${gName[m]} (${prim.length})'),
      for (final e in prim.take(40)) row(e),
      if (help.isNotEmpty) ...[h2(c, 'تمارين مساعدة'), for (final e in help.take(15)) row(e)]
    ];
  }
}

class _BodyPainter extends CustomPainter {
  final List<_Part> parts;
  final String? sel;
  final double k;
  final Color base, line;
  _BodyPainter(this.parts, this.sel, this.k, this.base, this.line);
  @override
  void paint(Canvas cv, Size s) {
    cv.save();
    cv.scale(k);
    for (final p in parts) {
      final on = p.key.isNotEmpty && p.key == sel;
      cv.drawPath(p.path, Paint()..color = on ? _red : base);
      cv.drawPath(
          p.path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = on ? 2 : 1
            ..color = on ? _red : line);
    }
    cv.restore();
  }

  @override
  bool shouldRepaint(covariant _BodyPainter o) => o.sel != sel || o.parts.length != parts.length || o.base != base;
}
