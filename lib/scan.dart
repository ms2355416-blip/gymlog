import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'foodsearch.dart';
import 'nut.dart';
import 'sources.dart';
import 'store.dart';
import 'ui.dart';

class ScanPage extends StatefulWidget {
  final BuildContext parent;
  const ScanPage(this.parent, {super.key});
  @override
  State<ScanPage> createState() => _SP();
}

class _SP extends State<ScanPage> with SingleTickerProviderStateMixin {
  final man = TextEditingController();
  final ctl = MobileScannerController(facing: CameraFacing.back, detectionSpeed: DetectionSpeed.noDuplicates);
  late final AnimationController anim = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))..repeat(reverse: true);
  bool busy = false, torch = false;
  String msg = 'وجّه الكاميرا للباركود داخل الإطار';
  String? missGtin; // باركود صالح لم نجد له بيانات
  Map<String, dynamic>? missFood; // بيانات ناقصة من المصدر (اسم/صورة بلا قيم غذائية)
  bool netErr = false;
  String _lastBad = '';
  int _lastBadAt = 0;

  @override
  void dispose() {
    anim.dispose();
    ctl.dispose();
    man.dispose();
    super.dispose();
  }

  Future<void> find(String raw) async {
    if (busy || raw.trim().isEmpty) return;
    final gtin = gtinNorm(raw);
    if (gtin == null) {
      // لا نبحث عن رقم غير صالح (QR أو قراءة خاطئة)؛ ونتجنب تكرار الرسالة مع كل إطار
      final now = DateTime.now().millisecondsSinceEpoch;
      if (raw == _lastBad && now - _lastBadAt < 2500) return;
      _lastBad = raw;
      _lastBadAt = now;
      if (mounted) setState(() => msg = 'الرقم ده مش باركود منتج صالح (EAN/UPC). راجع الأرقام أو صوّر تاني.');
      return;
    }
    HapticFeedback.mediumImpact();
    setState(() {
      busy = true;
      missGtin = null;
      missFood = null;
      netErr = false;
      msg = 'جاري البحث عن $gtin...';
    });
    final r = await resolveBarcode(gtin, onStep: (s) {
      if (mounted) setState(() => msg = s);
    });
    if (!mounted) return;
    if (r.status == 'found' && r.food != null) {
      Navigator.pop(context);
      if (widget.parent.mounted) showFood(widget.parent, r.food!);
      return;
    }
    setState(() {
      busy = false;
      missGtin = gtin;
      missFood = r.status == 'partial' ? r.food : null;
      netErr = r.status == 'error';
      msg = r.status == 'partial'
          ? 'المنتج موجود لكن بدون قيم غذائية. أكمل البيانات من الملصق.'
          : netErr
              ? 'تعذّر الاتصال ببعض المصادر. تأكد من الإنترنت أو أدخل البيانات يدويًا.'
              : 'المنتج مش موجود في المصادر المتاحة. أدخل بياناته من الملصق وهيتحفظ للمرة الجاية.';
    });
  }

  Future<void> _enter() async {
    final g = missGtin;
    if (g == null) return;
    final f = await editProduct(context, gtin: g, init: missFood);
    if (f == null || !mounted) return;
    Navigator.pop(context);
    if (widget.parent.mounted) showFood(widget.parent, f);
  }

  @override
  Widget build(BuildContext c) => Scaffold(
      backgroundColor: Colors.black,
      body: Stack(fit: StackFit.expand, children: [
        MobileScanner(
            controller: ctl,
            onDetect: (cap) {
              if (cap.barcodes.isNotEmpty) {
                final v = cap.barcodes.first.rawValue;
                if (v != null) find(v);
              }
            }),
        // خطأ الكاميرا (صلاحية مرفوضة / كاميرا غير متاحة)
        ValueListenableBuilder<MobileScannerState>(
            valueListenable: ctl,
            builder: (ctx, st, _) => st.error == null
                ? const SizedBox.shrink()
                : Container(
                    color: const Color(0xF2000000),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.all(24),
                    child: const Text('تعذّر تشغيل الكاميرا.\nتأكد من السماح بصلاحية الكاميرا من إعدادات الهاتف، أو اكتب رقم الباركود يدويًا بالأسفل.',
                        textAlign: TextAlign.center, style: TextStyle(color: Colors.white70, height: 1.6)))),
        AnimatedBuilder(animation: anim, builder: (_, __) => CustomPaint(size: Size.infinite, painter: _Ov(anim.value))),
        SafeArea(
            child: Column(children: [
          Padding(
              padding: const EdgeInsets.all(8),
              child: Row(children: [
                IconButton(onPressed: () => Navigator.pop(c), icon: const Icon(Icons.arrow_forward, color: Colors.white)),
                const Expanded(child: Text('مسح الباركود', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700))),
                IconButton(
                    onPressed: () async {
                      await ctl.toggleTorch();
                      if (mounted) setState(() => torch = !torch);
                    },
                    icon: Icon(torch ? Icons.flash_on : Icons.flash_off, color: torch ? kAc : Colors.white)),
                IconButton(
                    onPressed: () async {
                      final x = await ImagePicker().pickImage(source: ImageSource.gallery);
                      if (x == null) return;
                      final cap = await ctl.analyzeImage(x.path);
                      if (cap != null && cap.barcodes.isNotEmpty && cap.barcodes.first.rawValue != null) {
                        find(cap.barcodes.first.rawValue!);
                      } else if (mounted) {
                        setState(() => msg = 'ماقدرتش أقرا باركود من الصورة دي');
                      }
                    },
                    icon: const Icon(Icons.photo_library, color: Colors.white)),
                IconButton(onPressed: () => ctl.switchCamera(), icon: const Icon(Icons.cameraswitch, color: Colors.white))
              ])),
          const Spacer(),
          Container(
              margin: const EdgeInsets.all(14),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: const Color(0xE6161B22), borderRadius: BorderRadius.circular(18)),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                if (busy) const Padding(padding: EdgeInsets.only(bottom: 8), child: LinearProgressIndicator(color: kAc)),
                Text(msg, style: const TextStyle(color: Colors.white70), textAlign: TextAlign.center),
                if (missGtin != null) ...[
                  gap(10),
                  Row(children: [
                    Expanded(child: btn(c, 'أدخل بيانات المنتج', _enter, i: Icons.edit_note)),
                    if (netErr) ...[const SizedBox(width: 8), Expanded(child: btn(c, 'أعد المحاولة', () => find(missGtin!), ghost: true, i: Icons.refresh))]
                  ])
                ],
                gap(10),
                Row(children: [
                  Expanded(child: field(c, man, 'أو اكتب رقم الباركود', nm: true)),
                  const SizedBox(width: 8),
                  SizedBox(width: 90, child: btn(c, 'بحث', () => find(man.text.trim())))
                ])
              ]))
        ]))
      ]));
}

class _Ov extends CustomPainter {
  final double t;
  _Ov(this.t);
  @override
  void paint(Canvas cv, Size s) {
    final w = s.width * .78, h = w * .62;
    final rect = Rect.fromCenter(center: Offset(s.width / 2, s.height * .4), width: w, height: h);
    final rr = RRect.fromRectAndRadius(rect, const Radius.circular(18));
    final dim = Path.combine(PathOperation.difference, Path()..addRect(Offset.zero & s), Path()..addRRect(rr));
    cv.drawPath(dim, Paint()..color = const Color(0x99000000));
    final cp = Paint()
      ..color = kAc
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    const L = 28.0;
    for (final sx in [0, 1]) {
      for (final sy in [0, 1]) {
        final x = sx == 0 ? rect.left : rect.right, y = sy == 0 ? rect.top : rect.bottom;
        final dx = sx == 0 ? L : -L, dy = sy == 0 ? L : -L;
        cv.drawLine(Offset(x, y), Offset(x + dx, y), cp);
        cv.drawLine(Offset(x, y), Offset(x, y + dy), cp);
      }
    }
    final ly = rect.top + 10 + (rect.height - 20) * t;
    cv.drawLine(Offset(rect.left + 12, ly), Offset(rect.right - 12, ly), Paint()..color = const Color(0xCCFF4D6D)..strokeWidth = 2.5);
  }

  @override
  bool shouldRepaint(covariant CustomPainter o) => true;
}

/// إدخال/تصحيح بيانات منتج (القيم لكل 100 جم/مل). يحفظ محليًا ويعيد المنتج أو null.
Future<Map<String, dynamic>?> editProduct(BuildContext c, {required String gtin, Map<String, dynamic>? init, bool correction = false}) {
  return showModalBottomSheet<Map<String, dynamic>>(
      context: c,
      isScrollControlled: true,
      backgroundColor: c.bg,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (_) => _Editor(gtin, init, correction));
}

class _Editor extends StatefulWidget {
  final String gtin;
  final Map<String, dynamic>? init;
  final bool correction;
  const _Editor(this.gtin, this.init, this.correction);
  @override
  State<_Editor> createState() => _ES();
}

class _ES extends State<_Editor> {
  final Map<String, TextEditingController> t = {};
  String err = '', warn = '';
  bool saved = false;

  static const _labels = {
    'k': 'السعرات (kcal)',
    'p': 'بروتين (جم)',
    'c': 'كربوهيدرات (جم)',
    'f': 'دهون (جم)',
    'su': 'سكريات (جم)',
    'fi': 'ألياف (جم)',
    'sat': 'دهون مشبعة (جم)',
    'na': 'صوديوم (مجم)',
  };

  @override
  void initState() {
    super.initState();
    final i = widget.init ?? {};
    String v(dynamic x) => x is num ? (x == x.roundToDouble() ? x.toStringAsFixed(0) : x.toStringAsFixed(1)) : '';
    t['n'] = TextEditingController(text: '${i['n'] ?? ''}');
    for (final k in _labels.keys) {
      t[k] = TextEditingController(text: v(i[k]));
    }
    final u = i['units'];
    t['sv'] = TextEditingController(text: u is Map ? v(u['حصة']) : '');
    t['pk'] = TextEditingController(text: u is Map ? v(u['العبوة كاملة']) : '');
  }

  @override
  void dispose() {
    for (final x in t.values) {
      x.dispose();
    }
    super.dispose();
  }

  void save() {
    if (saved) return;
    double? n(String k) => toNum(t[k]!.text);
    final name = t['n']!.text.trim();
    String? e;
    if (name.isEmpty) e = 'اكتب اسم المنتج';
    for (final k in const ['k', 'p', 'c', 'f']) {
      if (e == null && n(k) == null) e = 'اكتب السعرات والبروتين والكارب والدهون (اكتب 0 لو صفر)';
    }
    for (final k in [..._labels.keys, 'sv', 'pk']) {
      final x = n(k);
      if (e == null && x != null && x < 0) e = 'القيم لا يمكن أن تكون سالبة';
    }
    if (e == null && n('k')! > 900) e = 'السعرات لكل 100 جم لا تتجاوز 900';
    if (e == null && n('p')! + n('c')! + n('f')! > 105) e = 'مجموع البروتين والكارب والدهون لكل 100 جم لا يتجاوز 100';
    if (e == null && n('su') != null && n('su')! > n('c')! + .5) e = 'السكريات لا تزيد عن الكربوهيدرات';
    if (e == null && n('sat') != null && n('sat')! > n('f')! + .5) e = 'الدهون المشبعة لا تزيد عن إجمالي الدهون';
    if (e != null) {
      setState(() {
        err = e!;
        warn = '';
      });
      return;
    }
    final calc = 4 * n('p')! + 4 * n('c')! + 9 * n('f')!;
    final k = n('k')!;
    if ((k - calc).abs() > (k * .3 > 40 ? k * .3 : 40) && warn.isEmpty) {
      setState(() {
        err = '';
        warn = 'السعرات (${k.round()}) مش متطابقة مع الماكروز (~${calc.round()}). راجع الأرقام من الملصق، واضغط حفظ مرة تانية للتأكيد.';
      });
      return;
    }
    saved = true;
    final prev = widget.init ?? {};
    final units = <String, double>{};
    if (n('sv') != null && n('sv')! > 0) units['حصة'] = n('sv')!;
    if (n('pk') != null && n('pk')! > 0) units['العبوة كاملة'] = n('pk')!;
    final f = <String, dynamic>{
      'n': name,
      'cat': 'منتجاتي',
      'src': widget.correction ? 'تصحيح المستخدم (الأصل: ${prev['src'] ?? 'غير معروف'})' : 'إدخال المستخدم',
      'gtin': widget.gtin,
      'user': true,
      for (final k in _labels.keys) k: n(k),
      'trans': prev['trans'],
      'salt': prev['salt'],
      'units': units,
      if (prev['ul'] != null) 'ul': prev['ul'],
      'img': prev['img'] ?? '',
      'qty': prev['qty'] ?? '',
    };
    saveProduct(widget.gtin, f);
    if (widget.correction) {
      (store.db['reports'] as List).add({'gtin': widget.gtin, 'ts': DateTime.now().millisecondsSinceEpoch, 'was': prev['src']});
      store.touch();
    }
    Navigator.pop(context, f);
  }

  @override
  Widget build(BuildContext c) => Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(c).viewInsets.bottom),
      child: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Expanded(child: Text(widget.correction ? 'تصحيح بيانات المنتج' : 'بيانات المنتج', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: c.tx))),
          IconButton(onPressed: () => Navigator.pop(c), icon: Icon(Icons.close, color: c.mu))
        ]),
        Text('باركود: ${widget.gtin} • القيم لكل 100 جم (أو 100 مل) كما في الملصق الغذائي', style: TextStyle(color: c.mu, fontSize: 12.5)),
        gap(10),
        field(c, t['n']!, 'اسم المنتج'),
        gap(8),
        for (final k in _labels.keys.toList().asMap().entries.where((e) => e.key.isEven))
          Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: row2(field(c, t[k.value]!, _labels[k.value]!, nm: true), field(c, t[_labels.keys.elementAt(k.key + 1)]!, _labels[_labels.keys.elementAt(k.key + 1)]!, nm: true))),
        row2(field(c, t['sv']!, 'وزن الحصة (جم) — اختياري', nm: true), field(c, t['pk']!, 'وزن العبوة (جم) — اختياري', nm: true)),
        if (err.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(err, style: const TextStyle(color: kBad, fontSize: 12.5))),
        if (warn.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(warn, style: const TextStyle(color: kWarn, fontSize: 12.5))),
        gap(10),
        Text('لا تخمّن: اترك الحقول غير الموجودة على الملصق فارغة.', style: TextStyle(color: c.mu, fontSize: 11.5)),
        gap(8),
        btn(c, 'حفظ', save, i: Icons.check)
      ])));
}
