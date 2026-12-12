import 'package:flutter/material.dart';

const kAc = Color(0xFF3B8CFF), kInk = Color(0xFFFFFFFF);
const kWarn = Color(0xFFFFB020), kGood = Color(0xFF3DD68C), kBad = Color(0xFFFF5D73);

/// دمبل مرسوم بلون الشعار (أزرق فاتح)
class DbIcon extends StatelessWidget {
  final double size;
  final Color color;
  const DbIcon({super.key, this.size = 24, this.color = kAc});
  @override
  Widget build(BuildContext c) => SizedBox(width: size, height: size, child: CustomPaint(painter: _DbP(color)));
}

class _DbP extends CustomPainter {
  final Color col;
  _DbP(this.col);
  @override
  void paint(Canvas cv, Size s) {
    final w = s.width, h = s.height;
    final p = Paint()..color = col..style = PaintingStyle.fill;
    final r = Radius.circular(w * .05);
    cv.drawRRect(RRect.fromLTRBR(w * .16, h * .44, w * .84, h * .56, Radius.circular(w * .03)), p);
    cv.drawRRect(RRect.fromLTRBR(w * .22, h * .22, w * .34, h * .78, r), p);
    cv.drawRRect(RRect.fromLTRBR(w * .66, h * .22, w * .78, h * .78, r), p);
    cv.drawRRect(RRect.fromLTRBR(w * .08, h * .32, w * .19, h * .68, r), p);
    cv.drawRRect(RRect.fromLTRBR(w * .81, h * .32, w * .92, h * .68, r), p);
  }

  @override
  bool shouldRepaint(covariant _DbP o) => o.col != col;
}

extension Th on BuildContext {
  bool get dk => Theme.of(this).brightness == Brightness.dark;
  Color get bg => dk ? const Color(0xFF0D1117) : const Color(0xFFF2F4F7);
  Color get c1 => dk ? const Color(0xFF151B23) : Colors.white;
  Color get c2 => dk ? const Color(0xFF1F2630) : const Color(0xFFEEF1F5);
  Color get tx => dk ? const Color(0xFFF0F3F6) : const Color(0xFF151A21);
  Color get mu => dk ? const Color(0xFF8B95A5) : const Color(0xFF6A7482);
  Color get ln => dk ? const Color(0xFF232B36) : const Color(0xFFE1E6ED);
  Color get ac => dk ? kAc : const Color(0xFF1D6FE0);
}

Widget gap(double h) => SizedBox(height: h);

Widget hdr(BuildContext c, String t, {Widget? trailing}) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Row(children: [
      Container(width: 5, height: 26, margin: const EdgeInsets.only(left: 10), decoration: BoxDecoration(color: kAc, borderRadius: BorderRadius.circular(3))),
      Expanded(child: Text(t, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: c.tx))),
      if (trailing != null) trailing
    ]));

Widget h2(BuildContext c, String t) => Padding(
    padding: const EdgeInsets.only(top: 14, bottom: 8),
    child: Row(children: [
      Container(width: 4, height: 16, margin: const EdgeInsets.only(left: 8), decoration: BoxDecoration(color: kAc, borderRadius: BorderRadius.circular(2))),
      Text(t, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: c.tx))
    ]));

Widget card(BuildContext c, Widget ch) => TweenAnimationBuilder<double>(
    tween: Tween<double>(begin: 0, end: 1),
    duration: const Duration(milliseconds: 380),
    curve: Curves.easeOutCubic,
    builder: (ctx, v, child) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, 12 * (1 - v)), child: child)),
    child: _cardBox(c, ch));

Widget _cardBox(BuildContext c, Widget ch) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
        color: c.c1,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.ln),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(c.dk ? .25 : .05), blurRadius: 12, offset: const Offset(0, 4))]),
    child: ch);

Widget pill(BuildContext c, String t, bool on, VoidCallback f) => GestureDetector(
    onTap: f,
    child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
            color: on ? kAc : c.c1,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: on ? kAc : c.ln)),
        child: Text(t,
            style: TextStyle(
                color: on ? kInk : c.tx, fontWeight: on ? FontWeight.w700 : FontWeight.w400, fontSize: 14))));

Widget chipsWrap(List<Widget> w) => Wrap(spacing: 6, runSpacing: 6, children: w);

Widget btn(BuildContext c, String t, VoidCallback f, {bool ghost = false, IconData? i}) => SizedBox(
    height: 46,
    child: Material(
        color: ghost ? c.c2 : kAc,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: f,
            child: Center(
                child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (i != null) ...[Icon(i, size: 20, color: ghost ? c.tx : kInk), const SizedBox(width: 6)],
              Text(t, style: TextStyle(fontWeight: FontWeight.w700, color: ghost ? c.tx : kInk))
            ])))));

Widget tile(BuildContext c, IconData i, String t, VoidCallback f) => GestureDetector(
    onTap: f,
    child: Container(
        height: 92,
        decoration: BoxDecoration(color: c.c1, borderRadius: BorderRadius.circular(18), border: Border.all(color: c.ln)),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: kAc.withOpacity(.14), shape: BoxShape.circle),
              child: i == Icons.fitness_center ? const Center(child: DbIcon(size: 24)) : Icon(i, color: c.ac, size: 22)),
          const SizedBox(height: 6),
          Text(t, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.tx))
        ])));

Widget row2(Widget a, Widget b) => Row(children: [Expanded(child: a), const SizedBox(width: 8), Expanded(child: b)]);

Widget field(BuildContext c, TextEditingController ctl, String hint, {bool nm = false, void Function(String)? on, bool ro = false}) =>
    TextField(
        controller: ctl,
        readOnly: ro,
        onChanged: on,
        keyboardType: nm ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
        style: TextStyle(color: c.tx),
        decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(color: c.mu, fontSize: 14),
            filled: true,
            fillColor: c.c2,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none)));

Widget segCtl(BuildContext c, List<String> l, int cur, void Function(int) f) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(color: c.c1, borderRadius: BorderRadius.circular(14), border: Border.all(color: c.ln)),
    child: Row(children: [
      for (var i = 0; i < l.length; i++)
        Expanded(
            child: GestureDetector(
                onTap: () => f(i),
                child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                        color: i == cur ? c.c2 : Colors.transparent, borderRadius: BorderRadius.circular(10)),
                    child: Center(
                        child: Text(l[i],
                            style: TextStyle(color: i == cur ? c.tx : c.mu, fontWeight: FontWeight.w700))))))
    ]));

Widget drop(BuildContext c, String v, Map<String, String> items, void Function(String) f) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12),
    decoration: BoxDecoration(color: c.c2, borderRadius: BorderRadius.circular(12)),
    child: DropdownButton<String>(
        value: v,
        isExpanded: true,
        underline: const SizedBox(),
        dropdownColor: c.c1,
        style: TextStyle(color: c.tx, fontSize: 14),
        items: [for (final e in items.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
        onChanged: (x) {
          if (x != null) f(x);
        }));

Widget itemRow(BuildContext c, String t, String sub, List<String> tags, VoidCallback f,
        {IconData i = Icons.fitness_center}) =>
    GestureDetector(
        onTap: f,
        child: Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(10),
            constraints: const BoxConstraints(minHeight: 68),
            decoration:
                BoxDecoration(color: c.c1, borderRadius: BorderRadius.circular(16), border: Border.all(color: c.ln)),
            child: Row(children: [
              Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(color: c.c2, borderRadius: BorderRadius.circular(12)),
                  child: i == Icons.fitness_center ? const Center(child: DbIcon(size: 28)) : Icon(i, color: c.ac)),
              const SizedBox(width: 12),
              Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t, style: TextStyle(fontWeight: FontWeight.w700, color: c.tx)),
                Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: c.mu, fontSize: 12.5))
              ])),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                for (final x in tags)
                  Container(
                      margin: const EdgeInsets.only(bottom: 3),
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(color: kAc.withOpacity(.12), borderRadius: BorderRadius.circular(10)),
                      child: Text(x, style: TextStyle(fontSize: 11, color: c.ac)))
              ])
            ])));

Widget statBox(BuildContext c, String v, String l) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: c.c1, borderRadius: BorderRadius.circular(16), border: Border.all(color: c.ln)),
    child: Column(children: [
      Text(v, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: c.ac)),
      Text(l, textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: c.mu))
    ]));

Widget progBar(BuildContext c, String l, double v, double mx, String u, {Color col = kAc}) => Column(children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text(l, style: TextStyle(color: c.tx)),
        Text('${v.round()} / ${mx.round()} $u', style: TextStyle(fontWeight: FontWeight.w700, color: c.tx))
      ]),
      const SizedBox(height: 4),
      ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: (v / (mx == 0 ? 1 : mx)).clamp(0.0, 1.0).toDouble()),
              duration: const Duration(milliseconds: 600),
              curve: Curves.easeOutCubic,
              builder: (ctx, val, _) => LinearProgressIndicator(
                  value: val, minHeight: 8, backgroundColor: c.c2, color: (v > mx && mx > 0 && col != kGood) ? kBad : col))),
      const SizedBox(height: 10)
    ]);

/// حلقة تقدم متحركة (تتحرك من القيمة السابقة إلى الجديدة)
class AnimRing extends StatelessWidget {
  final double v, mx, size;
  final Color col;
  final Widget center;
  const AnimRing({super.key, required this.v, required this.mx, required this.col, required this.center, this.size = 84});
  @override
  Widget build(BuildContext c) {
    final t = (v / (mx <= 0 ? 1 : mx)).clamp(0.0, 1.0).toDouble();
    return TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: t),
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeOutCubic,
        builder: (ctx, val, _) => SizedBox(
            width: size,
            height: size,
            child: Stack(alignment: Alignment.center, children: [
              SizedBox(
                  width: size,
                  height: size,
                  child: CircularProgressIndicator(value: val, strokeWidth: 7, backgroundColor: c.c2, color: col, strokeCap: StrokeCap.round)),
              center
            ])));
  }
}

/// مستطيل تحميل نابض (Skeleton)
class Skeleton extends StatefulWidget {
  final double h, w;
  final double r;
  const Skeleton({super.key, this.h = 16, this.w = double.infinity, this.r = 10});
  @override
  State<Skeleton> createState() => _SkS();
}

class _SkS extends State<Skeleton> with SingleTickerProviderStateMixin {
  late final AnimationController a = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);
  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) => AnimatedBuilder(
      animation: a,
      builder: (ctx, _) => Container(
          height: widget.h,
          width: widget.w,
          decoration: BoxDecoration(color: Color.lerp(c.c2, c.ln, a.value), borderRadius: BorderRadius.circular(widget.r))));
}

/// حالة فارغة مع أيقونة وزر اختياري
Widget emptyState(BuildContext c, IconData i, String t, String sub, {String? action, VoidCallback? onTap}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
    child: Column(children: [
      Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(color: kAc.withOpacity(.12), shape: BoxShape.circle),
          child: Icon(i, color: c.ac, size: 28)),
      const SizedBox(height: 10),
      Text(t, textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w800, color: c.tx)),
      const SizedBox(height: 4),
      Text(sub, textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: c.mu)),
      if (action != null && onTap != null) ...[const SizedBox(height: 10), SizedBox(width: 180, child: btn(c, action, onTap, ghost: true))]
    ]));

/// نافذة سفلية لإدخال رقم واحد (تعيد null عند الإلغاء)
Future<double?> askNum(BuildContext c, String title, String hint, {double? init}) {
  final ctl = TextEditingController(text: (init == null || init == 0) ? '' : '$init');
  return showModalBottomSheet<double>(
      context: c,
      isScrollControlled: true,
      backgroundColor: c.c1,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(ctx).viewInsets.bottom),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: ctx.tx)),
            gap(10),
            field(ctx, ctl, hint, nm: true),
            gap(10),
            btn(ctx, 'حفظ', () {
              final v = double.tryParse(ctl.text.trim().replaceAll(',', '.'));
              if (v == null || v < 0) return;
              Navigator.pop(ctx, v);
            }, i: Icons.check)
          ])));
}
