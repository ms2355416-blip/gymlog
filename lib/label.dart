import 'package:flutter/material.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';
import 'bulk.dart';
import 'foodsearch.dart' show toNum;
import 'store.dart';
import 'ui.dart';

/// قراءة الملصق الغذائي: بتصوّر الجدول → قراءة نصوص على الجهاز (ML Kit، بدون إنترنت) → بتتعبّى الخانات → إنت بتراجع → حفظ.
/// مهم: قارئ النصوص الجاهز بيقرا الحروف اللاتينية والأرقام (English) فقط، مش العربي.
/// القراءة تقدير: مفيش حاجة بتتحفظ قبل ما تراجعها وتضغط حفظ.

class LabelData {
  final Map<String, List<double>> v = {};
  final List<String> notes = [];
  String raw = '';
  bool? firstIs100; // هل العمود الأول لكل 100 جم؟ (null = مش معروف)
  double? serving;
}

String _norm(String s) {
  var t = s.toLowerCase();
  const ind = '٠١٢٣٤٥٦٧٨٩';
  for (var i = 0; i < 10; i++) {
    t = t.replaceAll(ind[i], '$i');
  }
  t = t.replaceAll('٫', '.');
  t = t.replaceAllMapped(RegExp(r'(\d),(\d{1,2})(?!\d)'), (m) => '${m[1]}.${m[2]}');
  return t;
}

/// تجميع أسطر OCR في صفوف حسب الإحداثي الرأسي (الجدول بيتقرا صف صف)
List<String> groupRows(RecognizedText t) {
  final ls = <TextLine>[];
  for (final b in t.blocks) {
    ls.addAll(b.lines);
  }
  ls.sort((a, b) => a.boundingBox.center.dy.compareTo(b.boundingBox.center.dy));
  final rows = <List<TextLine>>[];
  for (final l in ls) {
    final cy = l.boundingBox.center.dy, h = l.boundingBox.height;
    if (rows.isNotEmpty) {
      final r = rows.last;
      final rcy = r.fold(0.0, (a, x) => a + x.boundingBox.center.dy) / r.length;
      final rh = r.fold(0.0, (a, x) => a + x.boundingBox.height) / r.length;
      if ((cy - rcy).abs() < 0.6 * (h < rh ? h : rh)) {
        r.add(l);
        continue;
      }
    }
    rows.add([l]);
  }
  return [
    for (final r in rows) (r..sort((a, b) => a.boundingBox.left.compareTo(b.boundingBox.left))).map((x) => x.text).join(' ')
  ];
}

List<double> _nums(String r, {bool energy = false, LabelData? d}) {
  var t = r.replaceAll(RegExp(r'\d+(?:\.\d+)?\s*%'), ' ');
  if (energy) {
    final kc = [for (final m in RegExp(r'(\d+(?:\.\d+)?)\s*kcal').allMatches(t)) double.parse(m.group(1)!)];
    if (kc.isNotEmpty) return kc;
    final kj = [for (final m in RegExp(r'(\d+(?:\.\d+)?)\s*kj').allMatches(t)) double.parse(m.group(1)!)];
    if (kj.isNotEmpty) {
      d?.notes.add('السعرات مكتوبة بالكيلوجول فقط واتحوّلت (÷ 4.184). راجعها.');
      return [for (final x in kj) (x / 4.184).roundToDouble()];
    }
  }
  t = t.replaceAll(RegExp(r'\d+(?:\.\d+)?\s*(?:mg|mcg|µg)'), ' ');
  return [for (final m in RegExp(r'\d+(?:\.\d+)?').allMatches(t)) double.parse(m.group(0)!)];
}

LabelData parseLabel(List<String> rows) {
  final d = LabelData();
  d.raw = rows.join('\n');
  for (final raw in rows) {
    final r = _norm(raw);
    String? key;
    if (RegExp(r'saturat|trans|mono|poly|cholest|sodium|salt').hasMatch(r)) {
      continue;
    } else if (r.contains('sugar')) {
      key = 'su';
    } else if (RegExp(r'energy|calorie|kcal').hasMatch(r)) {
      key = 'k';
    } else if (r.contains('protein')) {
      key = 'p';
    } else if (RegExp(r'carbohydrat|carbs|carbohy').hasMatch(r)) {
      key = 'c';
    } else if (RegExp(r'fibre|fiber').hasMatch(r)) {
      key = 'fi';
    } else if (RegExp(r'\bfat').hasMatch(r)) {
      key = 'f';
    }
    if (key == null || d.v.containsKey(key)) continue;
    var n = _nums(r, energy: key == 'k', d: d);
    n = [for (final x in n) if (key == 'k' ? x <= 1000 : x <= 200) x];
    if (n.isNotEmpty) d.v[key] = n;
  }
  final all = _norm(d.raw);
  final i100 = RegExp(r'per\s*100|100\s*(?:g|ml)').firstMatch(all)?.start;
  final iSrv = RegExp(r'per\s*serving|per\s*portion|serving').firstMatch(all)?.start;
  if (i100 != null && iSrv != null) d.firstIs100 = i100 < iSrv;
  if (i100 != null && iSrv == null) d.firstIs100 = true;
  final sm = RegExp(r'serving\s*size[^\d]{0,12}(\d+(?:\.\d+)?)\s*g').firstMatch(all) ?? RegExp(r'per\s*serving[^\d]{0,12}(\d+(?:\.\d+)?)\s*g').firstMatch(all);
  if (sm != null) d.serving = double.tryParse(sm.group(1)!);
  return d;
}

class LabelPage extends StatefulWidget {
  const LabelPage({super.key});
  @override
  State<LabelPage> createState() => _LPS();
}

class _LPS extends State<LabelPage> {
  final name = TextEditingController(), basis = TextEditingController(text: '100');
  final k = TextEditingController(), p = TextEditingController(), c = TextEditingController(), f = TextEditingController(), fi = TextEditingController(), su = TextEditingController();
  LabelData? data;
  bool busy = false;
  String err = '';
  int col = 0;
  bool showRaw = false;

  @override
  void dispose() {
    for (final x in [name, basis, k, p, c, f, fi, su]) {
      x.dispose();
    }
    super.dispose();
  }

  String _fmt(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

  void _fill() {
    final d = data;
    if (d == null) return;
    String pick(String key) {
      final l = d.v[key];
      if (l == null || l.isEmpty) return '';
      return _fmt(l[col < l.length ? col : 0]);
    }

    k.text = pick('k');
    p.text = pick('p');
    c.text = pick('c');
    f.text = pick('f');
    fi.text = pick('fi');
    su.text = pick('su');
  }

  Future<void> _scan(ImageSource src) async {
    setState(() {
      busy = true;
      err = '';
    });
    TextRecognizer? rec;
    try {
      final x = await ImagePicker().pickImage(source: src, imageQuality: 92, maxWidth: 2400);
      if (x == null) {
        setState(() => busy = false);
        return;
      }
      rec = TextRecognizer(script: TextRecognitionScript.latin);
      final res = await rec.processImage(InputImage.fromFilePath(x.path));
      final d = parseLabel(groupRows(res));
      if (!mounted) return;
      setState(() {
        data = d;
        busy = false;
        // لو عرفنا إن العمود الأول مش لكل 100 جم، نبدأ بالتاني
        col = d.firstIs100 == false ? 1 : 0;
        basis.text = '100';
        _fill();
        if (d.v.isEmpty) err = 'ما قدرتش ألاقي قيم غذائية في الصورة. جرّب تصوير أقرب ومستقيم وإضاءة أحسن، أو اكتب القيم يدويًا تحت.';
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          err = 'حصلت مشكلة في الكاميرا أو القراءة. تأكد من صلاحية الكاميرا وجرّب تاني، أو اكتب القيم يدويًا.';
        });
      }
    } finally {
      await rec?.close();
    }
  }

  void _save() {
    final nm = name.text.trim();
    if (nm.isEmpty) {
      setState(() => err = 'اكتب اسم المنتج الأول.');
      return;
    }
    final b = toNum(basis.text) ?? 100;
    if (b <= 0 || b > 2000) {
      setState(() => err = 'الأساس (لكل كام جرام) لازم يكون بين 1 و2000.');
      return;
    }
    final pf = ParsedFood(nm, guessCat(nm), b)
      ..k = toNum(k.text)
      ..p = toNum(p.text)
      ..c = toNum(c.text)
      ..f = toNum(f.text)
      ..fi = toNum(fi.text)
      ..su = toNum(su.text)
      ..src = 'ملصق (قراءة ضوئية وراجعتها بنفسك)';
    finalizeParsed(pf);
    if (!pf.ok) {
      setState(() => err = pf.error!);
      return;
    }
    final r = saveParsed([pf]);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${r.$2 > 0 ? 'اتحدّث' : 'اتضاف'} «$nm». هتلاقيه في البحث.${pf.notes.isEmpty ? '' : '\n${pf.notes.join('\n')}'}')));
    Navigator.pop(context);
  }

  Widget _f(BuildContext c0, String l, TextEditingController ctl) => Expanded(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(padding: const EdgeInsets.only(bottom: 3), child: Text(l, style: TextStyle(color: c0.mu, fontSize: 11.5))),
        field(c0, ctl, '—', nm: true)
      ]));

  @override
  Widget build(BuildContext ctx) {
    final d = data;
    return Scaffold(
        appBar: AppBar(title: const Text('قراءة ملصق غذائي')),
        body: ListView(padding: const EdgeInsets.all(14), children: [
          Text('صوّر جدول القيم الغذائية بشكل مستقيم وقريب وإضاءة كويسة. القراءة على الموبايل نفسه، من غير إنترنت.\nملاحظة: القارئ بيفهم الأرقام والكلمات الإنجليزي (Protein, Fat, Carbohydrate…) مش العربي. وأي رقم لازم تراجعه قبل الحفظ.', style: TextStyle(color: ctx.mu, fontSize: 12.5, height: 1.6)),
          gap(10),
          Row(children: [
            Expanded(child: btn(ctx, 'صوّر الملصق', busy ? () {} : () => _scan(ImageSource.camera), i: Icons.photo_camera)),
            const SizedBox(width: 8),
            Expanded(child: btn(ctx, 'من المعرض', busy ? () {} : () => _scan(ImageSource.gallery), ghost: true, i: Icons.photo_library))
          ]),
          if (busy) const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator())),
          if (err.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text(err, style: const TextStyle(color: kBad, height: 1.5))),
          if (d != null && !busy) ...[
            if (d.v.values.any((l) => l.length > 1)) ...[
              h2(ctx, 'الجدول فيه عمودين'),
              Text(d.firstIs100 == null ? 'مش متأكد أنهي عمود لكل 100 جم. اختار وظبط «لكل كام جرام».' : (d.firstIs100! ? 'الأول غالبًا لكل 100 جم والتاني لكل حصة.' : 'الأول غالبًا لكل حصة والتاني لكل 100 جم.'), style: TextStyle(color: ctx.mu, fontSize: 12.5)),
              gap(6),
              Row(children: [
                Expanded(
                    child: pill(ctx, 'العمود الأول', col == 0, () {
                  setState(() => col = 0);
                  _fill();
                })),
                const SizedBox(width: 8),
                Expanded(
                    child: pill(ctx, 'العمود التاني', col == 1, () {
                  setState(() => col = 1);
                  _fill();
                }))
              ]),
              if (d.serving != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text('الحصة المكتوبة: ${_fmt(d.serving!)} جم (لو اخترت عمود الحصة، اكتبها في «لكل كام جرام»).', style: TextStyle(color: ctx.mu, fontSize: 12)))
            ],
            for (final n in d.notes) Text('• $n', style: const TextStyle(color: kWarn, fontSize: 12.5)),
            h2(ctx, 'راجع القيم'),
            field(ctx, name, 'اسم المنتج (مطلوب)'),
            gap(8),
            Row(children: [_f(ctx, 'القيم لكل كام جرام؟', basis), const SizedBox(width: 8), _f(ctx, 'سعرات', k)]),
            gap(8),
            Row(children: [_f(ctx, 'بروتين', p), const SizedBox(width: 8), _f(ctx, 'كارب', c), const SizedBox(width: 8), _f(ctx, 'دهون', f)]),
            gap(8),
            Row(children: [_f(ctx, 'ألياف', fi), const SizedBox(width: 8), _f(ctx, 'سكر', su)]),
            gap(12),
            btn(ctx, 'احفظ في أطعمتي', _save, i: Icons.check),
            gap(8),
            GestureDetector(
                onTap: () => setState(() => showRaw = !showRaw),
                child: Text(showRaw ? 'إخفاء النص المقروء ▴' : 'اعرض النص اللي اتقرا من الصورة ▾', style: TextStyle(color: ctx.ac, fontSize: 12.5))),
            if (showRaw) Padding(padding: const EdgeInsets.only(top: 6), child: Text(d.raw, style: TextStyle(color: ctx.mu, fontSize: 12.5, height: 1.5)))
          ]
        ]));
  }
}
