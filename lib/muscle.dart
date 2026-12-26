import 'package:flutter/material.dart';
import 'data.dart';
import 'prog.dart' show LineChart;
import 'store.dart';
import 'strength.dart';
import 'ui.dart';
import 'work.dart' show showEx;

const _red = Color(0xFFE5484D);


// معلومات تشريحية مختصرة (عامة). الاسم الإنجليزي والوظيفة والحركات والعضلات المساعدة والفرق عن القريبة.
const Map<String, Map<String, String>> _info = {
  'chest': {'en': 'Pectoralis Major', 'fn': 'تقريب الذراع للداخل ورفعه للأمام ودورانه للداخل.', 'mv': 'ضغط أفقي، فلاي، ضغط مائل.', 'sy': 'الكتف الأمامي، الترايسبس.', 'df': 'الجزء العلوي (الترقوي) يشارك أكتر في الضغط المائل، والسفلي في الضغط السفلي والديبس.'},
  'back': {'en': 'Latissimus Dorsi + Trapezius + Rhomboids', 'fn': 'سحب الذراع لتحت ولورا، وتقريب لوحي الكتف.', 'mv': 'سحب علوي، عقلة، تجديف.', 'sy': 'البايسبس، الكتف الخلفي.', 'df': 'العضلة الظهرية العريضة (Lats) للسحب الرأسي، والمعينية والترابيس الأوسط للتجديف وتقريب اللوحين.'},
  'lowerback': {'en': 'Erector Spinae', 'fn': 'فرد العمود الفقري وتثبيته.', 'mv': 'ديدلفت، هايبر إكستنشن، جود مورنينج.', 'sy': 'الأرداف، الفخذ الخلفي.', 'df': 'وظيفتها تثبيت وثني للخلف، وليست عضلة تضخيم أساسية في معظم البرامج.'},
  'shoulders': {'en': 'Deltoid (Anterior / Lateral / Posterior)', 'fn': 'رفع الذراع للأمام (أمامي)، وللجنب (جانبي)، ولورا (خلفي).', 'mv': 'ضغط أكتاف، رفرفة جانبي، رفرفة خلفية.', 'sy': 'الترايسبس، الترابيس العلوي.', 'df': 'الأمامي بيشتغل كتير في الضغط، فالجانبي والخلفي بيحتاجوا عزل أكتر.'},
  'biceps': {'en': 'Biceps Brachii', 'fn': 'ثني الكوع وتدوير الساعد لفوق (supination).', 'mv': 'كيرل، سحب بقبضة عكسية.', 'sy': 'العضلة العضدية (Brachialis) والعضدية الكعبرية.', 'df': 'الهامر كيرل بيركز أكتر على العضدية والساعد من البايسبس.'},
  'triceps': {'en': 'Triceps Brachii', 'fn': 'فرد الكوع. الرأس الطويل بيشارك كمان في مد الكتف.', 'mv': 'بوش داون، فرنش برس، ديبس، ضغط ضيق.', 'sy': 'الصدر والكتف الأمامي في الضغط.', 'df': 'التمارين فوق الرأس بتشد الرأس الطويل أكتر.'},
  'forearms': {'en': 'Wrist Flexors & Extensors', 'fn': 'ثني ومد الرسغ وقوة القبضة.', 'mv': 'كيرل رسغ، كيرل عكسي، حمل ثقيل.', 'sy': 'البايسبس (العضدية الكعبرية).', 'df': 'الباسطات (ظهر الساعد) بتحتاج تمارين مستقلة عن القابضات.'},
  'abs': {'en': 'Rectus Abdominis + Obliques + Transversus', 'fn': 'ثني الجذع، ومقاومة الدوران والتقوس، وتثبيت البطن.', 'mv': 'كرانش، رفع أرجل، بلانك، روسيان تويست.', 'sy': 'عضلات الحوض والفخذ الأمامي (رفع الأرجل).', 'df': 'المستقيمة للثني، والمائلة للدوران والانحناء الجانبي، والعرضية للتثبيت.'},
  'glutes': {'en': 'Gluteus Maximus / Medius / Minimus', 'fn': 'مد الورك، وإبعاد الرجل، ودورانها للخارج.', 'mv': 'هيب ثراست، سكوات، ديدلفت، جلوت بريدج.', 'sy': 'الفخذ الخلفي، الفخذ الأمامي.', 'df': 'الكبرى للقوة والمد، والوسطى والصغرى لثبات الحوض والإبعاد.'},
  'quads': {'en': 'Quadriceps (Rectus Femoris + 3 Vasti)', 'fn': 'فرد الركبة. المستقيمة الفخذية بتشارك كمان في ثني الورك.', 'mv': 'سكوات، ليج برس، ليج إكستنشن، لانجز.', 'sy': 'الأرداف، الفخذ الخلفي.', 'df': 'ليج إكستنشن بيركز على المستقيمة أكتر من سكوات عميق.'},
  'hams': {'en': 'Hamstrings (Biceps Femoris, Semitendinosus, Semimembranosus)', 'fn': 'ثني الركبة ومد الورك.', 'mv': 'رومانيان ديدلفت، ليج كيرل.', 'sy': 'الأرداف، السمانة.', 'df': 'الديدلفت للورك (مد)، وليج كيرل للركبة (ثني)، ومحتاجين الاتنين.'},
  'calves': {'en': 'Gastrocnemius + Soleus', 'fn': 'ثني القدم لتحت (رفع الكعب).', 'mv': 'رفع سمانة واقف وجالس.', 'sy': '—', 'df': 'الغاستروكنيميوس بتشتغل أكتر والركبة مفرودة (واقف)، والسولياس أكتر والركبة مثنية (جالس).'},
  'neck': {'en': 'Sternocleidomastoid + Neck Extensors', 'fn': 'ثني ودوران وفرد الرقبة.', 'mv': 'تمارين رقبة خفيفة وتحكم.', 'sy': 'الترابيس العلوي.', 'df': 'منطقة حساسة: أي تمرين ليها بوزن خفيف جدًا وتحكم كامل.'},
};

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
  bool back = false, heat = true;
  String? sel;

  // عدد المجموعات لكل عضلة (أساسية) في آخر 7 أيام، مقيّس 0..1
  Map<String, double> _heat() {
    final from = iso(DateTime.now().subtract(const Duration(days: 6)));
    final cnt = <String, int>{};
    for (final x in store.sets) {
      if ('${x['date']}'.compareTo(from) < 0) continue;
      final e = BY['${x['ex']}'];
      if (e != null) cnt[e.pri] = (cnt[e.pri] ?? 0) + 1;
    }
    var mx = 0;
    for (final v in cnt.values) {
      if (v > mx) mx = v;
    }
    return {for (final e in cnt.entries) e.key: e.value / (mx < 6 ? 6 : mx)};
  }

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
    final hm = heat ? _heat() : <String, double>{};
    final keys = <String>[];
    for (final p in parts) {
      if (p.key.isNotEmpty && !keys.contains(p.key)) keys.add(p.key);
    }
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
                      painter: _BodyPainter(parts, sel, size.width / 200, c.c2, c.ln, hm)))),
          gap(6),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            pill(c, heat ? 'خريطة التدريب (آخر 7 أيام): شغّالة' : 'خريطة التدريب: مقفولة', heat, () => setState(() => heat = !heat))
          ]),
          if (heat) Padding(padding: const EdgeInsets.only(top: 4), child: Center(child: Text('اللون الأغمق = مجموعات أكتر آخر 7 أيام (حسب العضلة الأساسية للتمرين)', style: TextStyle(color: c.mu, fontSize: 11.5)))),
          gap(8),
          chipsWrap([for (final k in keys) pill(c, gName[k] ?? k, sel == k, () => setState(() => sel = k))]),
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

    final inf = _info[m];
    String? last;
    var wk = 0;
    final from7 = iso(DateTime.now().subtract(const Duration(days: 6)));
    for (final x in store.sets) {
      final e = BY['${x['ex']}'];
      if (e == null || e.pri != m) continue;
      final d = '${x['date']}';
      if (last == null || d.compareTo(last) > 0) last = d;
      if (d.compareTo(from7) >= 0) wk++;
    }
    String ago(String d) {
      final dd = DateTime.parse(d), n = DateTime.now();
      final k = DateTime(n.year, n.month, n.day).difference(DateTime(dd.year, dd.month, dd.day)).inDays;
      return k <= 0 ? 'النهاردة' : k == 1 ? 'امبارح' : 'من $k يوم';
    }

    return [
      if (inf != null)
        card(
            c,
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(inf['en']!, style: TextStyle(fontWeight: FontWeight.w800, color: c.tx)),
              gap(6),
              Text('الوظيفة: ${inf['fn']}', style: TextStyle(color: c.tx, height: 1.6, fontSize: 13.5)),
              Text('الحركات: ${inf['mv']}', style: TextStyle(color: c.mu, height: 1.6, fontSize: 13)),
              Text('عضلات مساعدة: ${inf['sy']}', style: TextStyle(color: c.mu, height: 1.6, fontSize: 13)),
              gap(4),
              Text('الفرق بين المتقاربة: ${inf['df']}', style: TextStyle(color: c.ac, height: 1.6, fontSize: 12.5)),
              gap(4),
              Text('معلومة تشريحية عامة مبسطة، والرسم تخطيطي مش دقيق تشريحيًا.', style: TextStyle(color: c.mu, fontSize: 11))
            ])),
      card(
          c,
          Row(children: [
            Expanded(child: statBox(c, last == null ? '—' : ago(last), 'آخر تدريب')),
            const SizedBox(width: 8),
            Expanded(child: statBox(c, '$wk', 'مجموعات آخر 7 أيام'))
          ])),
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
  final Map<String, double> heat;
  _BodyPainter(this.parts, this.sel, this.k, this.base, this.line, this.heat);
  @override
  void paint(Canvas cv, Size s) {
    cv.save();
    cv.scale(k);
    for (final p in parts) {
      final on = p.key.isNotEmpty && p.key == sel;
      final h = heat[p.key] ?? 0.0;
      cv.drawPath(p.path, Paint()..color = on ? _red : (h > 0 ? Color.lerp(base, kAc, .3 + .7 * h)! : base));
      cv.drawPath(
          p.path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = on ? 2 : 1
            ..color = on ? _red : line);
    }
    // اسم العضلة المختارة فوقها
    if (sel != null) {
      for (final p in parts) {
        if (p.key != sel) continue;
        final r = p.path.getBounds();
        final tp = TextPainter(text: TextSpan(text: gName[sel] ?? '', style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800)), textDirection: TextDirection.rtl)..layout();
        tp.paint(cv, Offset(r.center.dx - tp.width / 2, r.center.dy - tp.height / 2));
        break;
      }
    }
    cv.restore();
  }

  @override
  bool shouldRepaint(covariant _BodyPainter o) => true;
}

/// خريطة عضلات مصغّرة لرأس قسم في مكتبة التمارين (نفس رسم خريطة العضلات).
class BodyThumb extends StatelessWidget {
  final Set<String> keys;
  final bool back;
  const BodyThumb(this.keys, {this.back = false, super.key});
  @override
  Widget build(BuildContext c) => ExcludeSemantics(
      child: CustomPaint(size: const Size(52, 99), painter: _ThumbBody(_parts(back), keys, c.dk ? const Color(0xFF45454F) : const Color(0xFFCBD1DA))));
}

class _ThumbBody extends CustomPainter {
  final List<_Part> parts;
  final Set<String> keys;
  final Color base;
  _ThumbBody(this.parts, this.keys, this.base);
  @override
  void paint(Canvas cv, Size s) {
    cv.scale(s.width / 200);
    for (final p in parts) {
      cv.drawPath(p.path, Paint()..color = keys.contains(p.key) ? const Color(0xFFA98AD9) : base);
    }
  }

  @override
  bool shouldRepaint(covariant _ThumbBody o) => true;
}
