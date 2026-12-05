import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'data.dart';
import 'store.dart';
import 'tools.dart';
import 'ui.dart';

class LineChart extends StatelessWidget {
  final List<double> v;
  const LineChart(this.v, {super.key});
  @override
  Widget build(BuildContext c) => SizedBox(height: 170, width: double.infinity, child: CustomPaint(painter: _LP(v, c.tx, c.mu)));
}

class _LP extends CustomPainter {
  final List<double> v;
  final Color ink, mut;
  _LP(this.v, this.ink, this.mut);
  @override
  void paint(Canvas cv, Size s) {
    if (v.isEmpty) {
      final tp = TextPainter(text: TextSpan(text: 'مفيش بيانات كفاية', style: TextStyle(color: mut, fontSize: 14)), textDirection: TextDirection.rtl)..layout();
      tp.paint(cv, Offset((s.width - tp.width) / 2, s.height / 2 - 8));
      return;
    }
    var mn = v.reduce((a, b) => a < b ? a : b), mx = v.reduce((a, b) => a > b ? a : b);
    final rg = (mx - mn) == 0 ? 1.0 : mx - mn;
    const pd = 26.0;
    double x(int i) => v.length == 1 ? s.width / 2 : pd + (s.width - 2 * pd) * i / (v.length - 1);
    double y(double a) => s.height - pd - (s.height - 2 * pd) * (a - mn) / rg;
    final path = Path();
    for (var i = 0; i < v.length; i++) {
      i == 0 ? path.moveTo(x(i), y(v[i])) : path.lineTo(x(i), y(v[i]));
    }
    cv.drawPath(path, Paint()..color = kAc..style = PaintingStyle.stroke..strokeWidth = 3..strokeJoin = StrokeJoin.round);
    for (var i = 0; i < v.length; i++) {
      cv.drawCircle(Offset(x(i), y(v[i])), 4, Paint()..color = ink);
      if (v.length <= 8 || i % (v.length / 6).ceil() == 0) {
        final tp = TextPainter(text: TextSpan(text: v[i] == v[i].roundToDouble() ? v[i].toStringAsFixed(0) : v[i].toStringAsFixed(1), style: TextStyle(color: ink, fontSize: 12)), textDirection: TextDirection.rtl)..layout();
        tp.paint(cv, Offset(x(i) - tp.width / 2, y(v[i]) - 22));
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter o) => true;
}

class ProgPage extends StatefulWidget {
  const ProgPage({super.key});
  @override
  State<ProgPage> createState() => _PS();
}

class _PS extends State<ProgPage> {
  final bw = TextEditingController(), note = TextEditingController();
  final ms = List.generate(4, (_) => TextEditingController());
  final pt = TextEditingController(), pb = TextEditingController(text: '20');
  String plateMsg = '';
  String? sel;

  void plates() {
    final t = double.tryParse(pt.text), b = double.tryParse(pb.text) ?? 20;
    if (t == null || t <= b) {
      setState(() => plateMsg = 'الوزن لازم يكون أكبر من وزن البار');
      return;
    }
    var rest = (t - b) / 2;
    final out = <String>[];
    for (final pl in [25.0, 20.0, 15.0, 10.0, 5.0, 2.5, 1.25]) {
      final n = (rest / pl + 1e-9).floor();
      if (n > 0) {
        out.add('$n×${pl % 1 == 0 ? pl.toStringAsFixed(0) : pl}');
        rest -= n * pl;
      }
    }
    setState(() => plateMsg = 'على كل جانب: ${out.join(' + ')}${rest > .01 ? ' (باقي ${rest.toStringAsFixed(2)} كجم مش متاح)' : ''}');
  }

  Future<void> addPhoto(ImageSource src) async {
    final x = await ImagePicker().pickImage(source: src, maxWidth: 1000, imageQuality: 75);
    if (x == null) return;
    final dir = await getApplicationDocumentsDirectory();
    final f = await File(x.path).copy('${dir.path}/ph_${DateTime.now().millisecondsSinceEpoch}.jpg');
    (store.db['photos'] as List).add({'path': f.path, 'date': today(), 'note': note.text});
    note.clear();
    store.touch();
  }

  @override
  Widget build(BuildContext c) {
    DateTime wk(int n) {
      final d = DateTime.now();
      return d.subtract(Duration(days: d.weekday % 7 + 7 * n));
    }

    final a = iso(wk(0)), b = iso(wk(1));
    final all = store.sets;
    final W = all.where((s) => (s['date'] as String).compareTo(a) >= 0).toList();
    final P = all.where((s) => (s['date'] as String).compareTo(b) >= 0 && (s['date'] as String).compareTo(a) < 0).toList();
    int ses(List l) => l.map((s) => s['date']).toSet().length;
    int vol(List l) => l.fold(0.0, (t, s) => t + num0(s['w']) * num0(s['r'])).round();
    final mc = <String, int>{};
    for (final s in W) {
      final e = BY[s['ex']];
      if (e != null) mc[e.pri] = (mc[e.pri] ?? 0) + 1;
    }
    final mcl = mc.entries.toList()..sort((x, y) => y.value.compareTo(x.value));
    final mcMax = mcl.isEmpty ? 1 : mcl.first.value;
    final pr = <String, Map>{};
    for (final s in all) {
      final e = s['ex'] as String, o = pr[e];
      if (o == null || num0(s['w']) > num0(o['w']) || (num0(s['w']) == num0(o['w']) && num0(s['r']) > num0(o['r']))) pr[e] = s;
    }
    final prs = pr.values.toList()..sort((x, y) => (y['date'] as String).compareTo(x['date'] as String));
    final have = all.map((s) => s['date']).toSet();
    final days = [for (var i = 27; i >= 0; i--) iso(DateTime.now().subtract(Duration(days: i)))];
    final exs = all.map((s) => s['ex'] as String).toSet().toList();
    if (exs.isNotEmpty && (sel == null || !exs.contains(sel))) sel = exs.first;
    final by = <String, double>{};
    for (final s in all.where((s) => s['ex'] == sel)) {
      final d = s['date'] as String;
      final cur = by[d], wv = num0(s['w']);
      by[d] = (cur == null || cur < wv) ? wv : cur;
    }
    final keys = by.keys.toList()..sort();
    final sx = all.where((s) => s['ex'] == sel).toList();
    final body = (store.db['body'] as List).toList()..sort((x, y) => (x['date'] as String).compareTo(y['date'] as String));
    final meas = store.db['meas'] as List;
    final lm = meas.isEmpty ? null : meas.last as Map, pm = meas.length < 2 ? null : meas[meas.length - 2] as Map;
    String ds(String k) => (lm != null && pm != null && lm[k] != null && pm[k] != null) ? ' (${(num0(lm[k]) - num0(pm[k])) >= 0 ? '+' : ''}${(num0(lm[k]) - num0(pm[k])).toStringAsFixed(1)})' : '';
    final photos = (store.db['photos'] as List).where((p) => File(p['path'] as String).existsSync()).toList();
    final byMonth = <String, List<Map>>{};
    for (final p in photos) {
      (byMonth[(p['date'] as String).substring(0, 7)] ??= []).add(p as Map);
    }
    return ListView(padding: const EdgeInsets.all(14), children: [
      hdr(c, 'التقدم', trailing: IconButton(onPressed: () => Navigator.push(c, MaterialPageRoute(builder: (_) => const HistoryPage())), icon: Icon(Icons.history, color: c.mu))),
      row2(statBox(c, '${ses(W)}', 'تمارين هذا الأسبوع (الماضي ${ses(P)})'), statBox(c, '${vol(W)}', 'حجم التمرين كجم (الماضي ${vol(P)})')),
      gap(12),
      card(c, Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('الالتزام آخر 28 يوم', style: TextStyle(fontWeight: FontWeight.w700, color: c.tx)),
        gap(10),
        GridView.count(crossAxisCount: 7, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), mainAxisSpacing: 5, crossAxisSpacing: 5, children: [
          for (final d in days) Container(decoration: BoxDecoration(color: have.contains(d) ? kAc : c.c2, borderRadius: BorderRadius.circular(6)))
        ])
      ])),
      card(c, Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('توزيع المجموعات على العضلات (الأسبوع ده)', style: TextStyle(fontWeight: FontWeight.w700, color: c.tx)),
        gap(8),
        if (mcl.isEmpty) Text('سجّل تمارينك وهتظهر هنا.', style: TextStyle(color: c.mu)),
        for (final k in mcl)
          Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [
                SizedBox(width: 96, child: Text('${gName[k.key]}', style: TextStyle(color: c.tx, fontSize: 13))),
                Expanded(child: ClipRRect(borderRadius: BorderRadius.circular(4), child: LinearProgressIndicator(value: (k.value / mcMax).clamp(0.0, 1.0).toDouble(), minHeight: 8, backgroundColor: c.c2, color: kAc))),
                SizedBox(width: 34, child: Text('${k.value}', textAlign: TextAlign.end, style: TextStyle(fontWeight: FontWeight.w700, color: c.tx)))
              ])),
        if (mcl.isNotEmpty) Text('مدى شائع للتضخيم: حوالي 10–20 مجموعة أسبوعيًا للعضلة (تقدير عام).', style: TextStyle(color: c.mu, fontSize: 12))
      ])),
      card(c, Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('تطور القوة', style: TextStyle(fontWeight: FontWeight.w700, color: c.tx)),
        gap(8),
        if (exs.isEmpty) Text('سجّل تمارينك وهتظهر هنا.', style: TextStyle(color: c.mu)) else drop(c, sel!, {for (final e in exs) e: e}, (v) => setState(() => sel = v)),
        LineChart([for (final k in keys) by[k]!]),
        if (sx.isNotEmpty)
          Text('أعلى وزن: ${sx.map((s) => num0(s['w'])).reduce((p, q) => p > q ? p : q).toStringAsFixed(1)} كجم • أقصى وزن تقديري لمرة: ${sx.map((s) => num0(s['w']) * (1 + num0(s['r']) / 30)).reduce((p, q) => p > q ? p : q).round()} كجم',
              style: TextStyle(color: c.mu, fontSize: 13))
      ])),
      card(c, Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('أرقامك القياسية', style: TextStyle(fontWeight: FontWeight.w700, color: c.tx)),
        if (prs.isEmpty) Text('سجّل تمارينك وهتظهر هنا.', style: TextStyle(color: c.mu)),
        for (final s in prs.take(8))
          Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text('${s['ex']}', style: TextStyle(color: c.tx)), Text('${s['w']} كجم × ${s['r']}', style: TextStyle(fontWeight: FontWeight.w700, color: c.tx))]))
      ])),
      card(c, Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('وزن الجسم', style: TextStyle(fontWeight: FontWeight.w700, color: c.tx)),
        gap(8),
        Row(children: [
          Expanded(child: field(c, bw, 'وزنك كجم', nm: true)),
          const SizedBox(width: 8),
          SizedBox(
              width: 70,
              child: btn(c, 'حفظ', () {
                final v = double.tryParse(bw.text);
                if (v == null) return;
                final l = store.db['body'] as List;
                l.removeWhere((x) => x['date'] == today());
                l.add({'date': today(), 'kg': v});
                bw.clear();
                store.touch();
              }))
        ]),
        LineChart([for (final x in body) num0(x['kg'])])
      ])),
      card(c, Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('قياسات الجسم (سم)', style: TextStyle(fontWeight: FontWeight.w700, color: c.tx)),
        if (lm != null) Text('آخر قياس: صدر ${lm['chest'] ?? '—'}${ds('chest')} • وسط ${lm['waist'] ?? '—'}${ds('waist')} • ذراع ${lm['arm'] ?? '—'}${ds('arm')} • فخذ ${lm['thigh'] ?? '—'}${ds('thigh')}', style: TextStyle(color: c.mu, fontSize: 13)),
        gap(8),
        row2(field(c, ms[0], 'صدر', nm: true), field(c, ms[1], 'وسط', nm: true)),
        gap(8),
        row2(field(c, ms[2], 'ذراع', nm: true), field(c, ms[3], 'فخذ', nm: true)),
        gap(8),
        btn(c, 'حفظ القياسات', () {
          final v = [for (final m in ms) double.tryParse(m.text)];
          if (v.every((x) => x == null)) return;
          meas.add({'date': today(), 'chest': v[0], 'waist': v[1], 'arm': v[2], 'thigh': v[3]});
          for (final m in ms) {
            m.clear();
          }
          store.touch();
        })
      ])),
      card(c, Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('صور التقدم', style: TextStyle(fontWeight: FontWeight.w700, color: c.tx)),
        gap(8),
        field(c, note, 'ملاحظة (اختياري)'),
        gap(8),
        row2(btn(c, 'كاميرا', () => addPhoto(ImageSource.camera), i: Icons.photo_camera), btn(c, 'المعرض', () => addPhoto(ImageSource.gallery), ghost: true, i: Icons.photo_library)),
        if (photos.length > 1) ...[
          h2(c, 'قبل وبعد'),
          row2(ClipRRect(borderRadius: BorderRadius.circular(10), child: AspectRatio(aspectRatio: .75, child: Image.file(File(photos.first['path'] as String), fit: BoxFit.cover))),
              ClipRRect(borderRadius: BorderRadius.circular(10), child: AspectRatio(aspectRatio: .75, child: Image.file(File(photos.last['path'] as String), fit: BoxFit.cover)))),
          Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [Text('${photos.first['date']}', style: TextStyle(color: c.mu, fontSize: 12)), Text('${photos.last['date']}', style: TextStyle(color: c.mu, fontSize: 12))])
        ],
        for (final k in (byMonth.keys.toList()..sort()).reversed) ...[
          h2(c, k),
          GridView.count(crossAxisCount: 3, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), mainAxisSpacing: 6, crossAxisSpacing: 6, childAspectRatio: .75, children: [
            for (final p in byMonth[k]!)
              GestureDetector(
                  onTap: () => showDialog(
                      context: c,
                      builder: (_) => AlertDialog(
                          content: Column(mainAxisSize: MainAxisSize.min, children: [Image.file(File(p['path'] as String)), Text('${p['date']} ${p['note'] ?? ''}')]),
                          actions: [
                            TextButton(
                                onPressed: () {
                                  try {
                                    File(p['path'] as String).deleteSync();
                                  } catch (_) {}
                                  (store.db['photos'] as List).remove(p);
                                  store.touch();
                                  Navigator.pop(c);
                                },
                                child: const Text('حذف')),
                            TextButton(onPressed: () => Navigator.pop(c), child: const Text('إغلاق'))
                          ])),
                  child: ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.file(File(p['path'] as String), fit: BoxFit.cover)))
          ])
        ]
      ])),
      achievements(c),
      card(c, Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('حاسبة الأقراص', style: TextStyle(fontWeight: FontWeight.w700, color: c.tx)),
        gap(8),
        row2(field(c, pt, 'الوزن المطلوب كجم', nm: true), field(c, pb, 'وزن البار', nm: true)),
        gap(8),
        btn(c, 'احسب', plates),
        if (plateMsg.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(plateMsg, style: TextStyle(color: c.mu)))
      ])),
      card(c, Row(children: [
        Expanded(child: btn(c, 'نسخ البيانات', () async {
          await Clipboard.setData(ClipboardData(text: store.sp.getString('gymlog.v4') ?? ''));
          if (c.mounted) ScaffoldMessenger.of(c).showSnackBar(const SnackBar(content: Text('اتنسخت البيانات')));
        }, ghost: true, i: Icons.copy)),
        const SizedBox(width: 8),
        Expanded(child: btn(c, 'استرجاع', () => _import(c), ghost: true, i: Icons.restore))
      ]))
    ]);
  }

  void _import(BuildContext c) {
    final t = TextEditingController();
    showDialog(
        context: c,
        builder: (_) => AlertDialog(title: const Text('الصق النسخة الاحتياطية'), content: TextField(controller: t), actions: [
              TextButton(
                  onPressed: () async {
                    try {
                      await store.sp.setString('gymlog.v4', t.text);
                      await store.init();
                      store.touch();
                      if (c.mounted) Navigator.pop(c);
                    } catch (_) {}
                  },
                  child: const Text('استرجاع'))
            ]));
  }
}
