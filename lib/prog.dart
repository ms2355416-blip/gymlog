import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'charts.dart';
import 'data.dart';
import 'foodsearch.dart' show toNum;
import 'strength.dart';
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
  String per = 'شهر', met = 'e', msel = 'waist';
  static const _pd = {'أسبوع': 7, 'شهر': 30, '3 أشهر': 90, '6 أشهر': 180, 'سنة': 365};
  static const _mn = {'e': 'تقدير 1RM', 'w': 'أعلى وزن', 'r': 'أعلى تكرارات', 'v': 'الحجم'};
  static const _mu = {'e': 'كجم', 'w': 'كجم', 'r': 'تكرار', 'v': 'كجم'};
  static const _ms = {'waist': 'وسط', 'chest': 'صدر', 'arm': 'ذراع', 'thigh': 'فخذ'};

  DateTime get _end {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day).add(const Duration(days: 1));
  }

  Widget _periodBar(BuildContext c) => SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [for (final k in _pd.keys) Padding(padding: const EdgeInsets.only(left: 6), child: pill(c, k, k == per, () => setState(() => per = k)))]));

  String _delta(double a, double b) => b == 0 ? (a == 0 ? '—' : 'جديد') : '${a >= b ? '+' : ''}${((a - b) / b * 100).round()}%';

  Widget _stat(BuildContext c, String l, String cur, String prev, String d) => Expanded(
      child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 3),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: c.c2, borderRadius: BorderRadius.circular(14)),
          child: Column(children: [
            Text(cur, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: c.tx)),
            Text(l, style: TextStyle(fontSize: 11.5, color: c.mu)),
            Text('قبلها: $prev ($d)', style: TextStyle(fontSize: 10.5, color: c.mu), textAlign: TextAlign.center)
          ])));

  // نظرة عامة على الفترة + مقارنة بالفترة السابقة المماثلة
  Widget _overview(BuildContext c) {
    final n = _pd[per]!, end = _end, from = DateTime(end.year, end.month, end.day - n);
    final cur = winStat(from, end), prev = winStat(DateTime(end.year, end.month, end.day - 2 * n), from);
    final chart = per == 'أسبوع' ? dailyVolume(from, end) : sessionsPerWeek(from, end);
    return card(
        c,
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('نظرة عامة', style: TextStyle(fontWeight: FontWeight.w700, color: c.tx)),
          gap(8),
          _periodBar(c),
          gap(10),
          Row(children: [
            _stat(c, 'أيام التمرين', '${cur.sessions}', '${prev.sessions}', _delta(cur.sessions.toDouble(), prev.sessions.toDouble())),
            _stat(c, 'المجموعات', '${cur.sets}', '${prev.sets}', _delta(cur.sets.toDouble(), prev.sets.toDouble())),
            _stat(c, 'الحجم (كجم)', '${cur.volume.round()}', '${prev.volume.round()}', _delta(cur.volume, prev.volume)),
          ]),
          gap(12),
          Text(per == 'أسبوع' ? 'الحجم اليومي' : 'أيام التمرين في كل أسبوع (الانتظام)', style: TextStyle(color: c.mu, fontSize: 12.5)),
          InteractiveChart(chart, bars: true, unit: per == 'أسبوع' ? 'كجم' : 'يوم', height: 160),
        ]));
  }

  Widget _strengthCard(BuildContext c, List<String> exs) {
    final n = _pd[per]!, end = _end, from = DateTime(end.year, end.month, end.day - n);
    List<CPoint> cur = [], prv = [];
    if (sel != null) {
      cur = exSeries(sel!, met, from, end);
      prv = exSeries(sel!, met, DateTime(end.year, end.month, end.day - 2 * n), from);
    }
    final a = seriesAgg(cur, met), b = seriesAgg(prv, met);
    final lbl = met == 'v' ? 'إجمالي' : 'أعلى';
    return card(
        c,
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('تطور القوة', style: TextStyle(fontWeight: FontWeight.w700, color: c.tx)),
          gap(8),
          if (exs.isEmpty)
            emptyState(c, Icons.show_chart, 'مفيش تمارين مسجلة', 'سجّل أول مجموعة وهيظهر تطورك هنا')
          else ...[
            row2(drop(c, sel!, {for (final e in exs) e: e}, (v) => setState(() => sel = v)), drop(c, met, _mn, (v) => setState(() => met = v))),
            gap(8),
            InteractiveChart(cur, unit: _mu[met]!),
            if (a != null)
              Text(
                  b == null
                      ? '$lbl ${_mn[met]} في الفترة: ${fmtV(a)} ${_mu[met]} (مفيش بيانات في الفترة السابقة للمقارنة)'
                      : '$lbl ${_mn[met]}: ${fmtV(a)} ${_mu[met]} • الفترة السابقة: ${fmtV(b)} (${_delta(a, b)})',
                  style: TextStyle(color: c.mu, fontSize: 13))
          ]
        ]));
  }

  Widget _bodyChart(BuildContext c) {
    final n = _pd[per]!, end = _end;
    final pts = dated(store.db['body'] as List, 'kg', DateTime(end.year, end.month, end.day - n), end);
    final diff = pts.length >= 2 ? pts.last.v - pts.first.v : null;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      InteractiveChart(pts, unit: 'كجم'),
      if (diff != null) Text('التغير خلال الفترة: ${diff >= 0 ? '+' : ''}${diff.toStringAsFixed(1)} كجم (مجرد متابعة، مش حكم على الوزن)', style: TextStyle(color: c.mu, fontSize: 12.5))
    ]);
  }

  Widget _measChart(BuildContext c) {
    final n = _pd[per]!, end = _end;
    final pts = dated(store.db['meas'] as List, msel, DateTime(end.year, end.month, end.day - n), end);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      gap(10),
      drop(c, msel, _ms, (v) => setState(() => msel = v)),
      InteractiveChart(pts, unit: 'سم', height: 150),
    ]);
  }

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
      row2(_big(c, '${ses(W)}', 'تمارين هذا الأسبوع (الماضي ${ses(P)})'), _big(c, '${vol(W)}', 'حجم التمرين كجم (الماضي ${vol(P)})')),
      gap(12),
      _overview(c),
      _sec(c, Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('الالتزام آخر 28 يوم', style: TextStyle(fontWeight: FontWeight.w700, color: c.tx)),
        gap(10),
        GridView.count(crossAxisCount: 7, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), mainAxisSpacing: 5, crossAxisSpacing: 5, children: [
          for (final d in days) Container(decoration: BoxDecoration(color: have.contains(d) ? kAc : c.c2, borderRadius: BorderRadius.circular(6)))
        ])
      ])),
      _sec(c, Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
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
      _strengthCard(c, exs),
      _sec(c, Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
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
                final v = toNum(bw.text);
                if (v == null || v < 20 || v > 400) {
                  ScaffoldMessenger.of(c).showSnackBar(const SnackBar(content: Text('الوزن لازم يكون بين 20 و 400 كجم')));
                  return;
                }
                final l = store.db['body'] as List;
                l.removeWhere((x) => x['date'] == today());
                l.add({'date': today(), 'kg': v});
                bw.clear();
                store.touch();
              }))
        ]),
        _bodyChart(c)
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
          final v = [for (final m in ms) toNum(m.text)];
          if (v.every((x) => x == null)) return;
          if (v.any((x) => x != null && (x < 10 || x > 300))) {
            ScaffoldMessenger.of(c).showSnackBar(const SnackBar(content: Text('القياسات لازم تكون بين 10 و 300 سم')));
            return;
          }
          meas.add({'date': today(), 'chest': v[0], 'waist': v[1], 'arm': v[2], 'thigh': v[3]});
          for (final m in ms) {
            m.clear();
          }
          store.touch();
        }),
        _measChart(c)
      ])),
      card(c, Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('صور التقدم', style: TextStyle(fontWeight: FontWeight.w700, color: c.tx)),
        gap(8),
        field(c, note, 'ملاحظة (اختياري)'),
        gap(8),
        row2(btn(c, 'كاميرا', () => addPhoto(ImageSource.camera), i: Icons.photo_camera), btn(c, 'المعرض', () => addPhoto(ImageSource.gallery), ghost: true, i: Icons.photo_library)),
        if (photos.length > 1) ...[
          h2(c, 'قبل وبعد'),
          row2(ClipRRect(borderRadius: BorderRadius.circular(10), child: AspectRatio(aspectRatio: .75, child: Image.file(File(photos.first['path'] as String), fit: BoxFit.cover, cacheWidth: 600))),
              ClipRRect(borderRadius: BorderRadius.circular(10), child: AspectRatio(aspectRatio: .75, child: Image.file(File(photos.last['path'] as String), fit: BoxFit.cover, cacheWidth: 600)))),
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
                          content: Column(mainAxisSize: MainAxisSize.min, children: [Image.file(File(p['path'] as String), cacheWidth: 900), Text('${p['date']} ${p['note'] ?? ''}')]),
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
                  child: ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.file(File(p['path'] as String), fit: BoxFit.cover, cacheWidth: 300)))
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
          await store.flush(); // تأكد أن آخر التعديلات اتكتبت قبل النسخ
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
                    final msg = ScaffoldMessenger.of(c);
                    try {
                      final txt = t.text.trim();
                      final o = jsonDecode(txt);
                      if (o is! Map || o['sets'] is! List || o['food'] is! List) throw const FormatException('shape');
                      // نسخة احتياطية من البيانات الحالية قبل الاستبدال
                      final cur = store.sp.getString('gymlog.v4');
                      if (cur != null) await store.sp.setString('gymlog.v4.prev', cur);
                      await store.sp.setString('gymlog.v4', txt);
                      await store.init();
                      store.touch();
                      if (c.mounted) Navigator.pop(c);
                      msg.showSnackBar(const SnackBar(content: Text('اتسترجعت البيانات (نسخة قبلها محفوظة تلقائيًا)')));
                    } catch (_) {
                      msg.showSnackBar(const SnackBar(content: Text('النص مش نسخة احتياطية صالحة، ومفيش حاجة اتغيرت')));
                    }
                  },
                  child: const Text('استرجاع'))
            ]));
  }
}

Widget _big(BuildContext c, String v, String label) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 4),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(v, style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800, color: c.tx)),
      Text(label, style: TextStyle(fontSize: 12.5, color: c.mu))
    ]));

Widget _sec(BuildContext c, Widget child) => Container(
    padding: const EdgeInsets.fromLTRB(4, 16, 4, 16),
    decoration: BoxDecoration(border: Border(top: BorderSide(color: c.ln))),
    child: child);
