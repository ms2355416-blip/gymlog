import 'package:flutter/material.dart';

/// خط العناوين والأرقام الكبيرة.
const kHead = 'Alexandria';
const kAc = Color(0xFF835AC2), kInk = Color(0xFFFFFFFF);
const kWarn = Color(0xFFFFB020), kGood = Color(0xFF3DD68C), kBad = Color(0xFFFF5D73);

/// دمبل مرسوم بلون الشعار (بنفسجي VYRO)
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
  Color get bg => dk ? const Color(0xFF111114) : const Color(0xFFF2F4F7);
  Color get c1 => dk ? const Color(0xFF1A1A1F) : Colors.white;
  Color get c2 => dk ? const Color(0xFF222228) : const Color(0xFFEEF1F5);
  Color get tx => dk ? const Color(0xFFF4F2EC) : const Color(0xFF151A21);
  Color get mu => dk ? const Color(0xFFB4B4BD) : const Color(0xFF5B6472);
  Color get ln => dk ? const Color(0xFF303038) : const Color(0xFFE1E6ED);
  Color get ac => dk ? const Color(0xFFBB9CEB) : const Color(0xFF6B3FAE);
}

/// ألوان هادية لها معنى: برتقالي للطاقة، أخضر للبروتين، سماوي للمياه، أزرق للكارب.
extension Tones on BuildContext {
  Color get calBg => dk ? const Color(0xFF29221C) : const Color(0xFFF5EADB);
  Color get calFg => dk ? const Color(0xFFDDAE77) : const Color(0xFF84561B);
  Color get proBg => dk ? const Color(0xFF19261F) : const Color(0xFFE1EFE7);
  Color get proFg => dk ? const Color(0xFF85C4A4) : const Color(0xFF1F6644);
  Color get watBg => dk ? const Color(0xFF18252A) : const Color(0xFFDFEEF1);
  Color get watFg => dk ? const Color(0xFF86BEC9) : const Color(0xFF1C5F6B);
  Color get carbFg => dk ? const Color(0xFF93B1DE) : const Color(0xFF2F5A9A);
}

Widget gap(double h) => SizedBox(height: h);

Widget hdr(BuildContext c, String t, {Widget? trailing}) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Row(children: [
      Expanded(child: Text(t, style: TextStyle(fontFamily: kHead, fontSize: 24, fontWeight: FontWeight.w800, color: c.tx))),
      if (trailing != null) trailing
    ]));

Widget h2(BuildContext c, String t) => Padding(
    padding: const EdgeInsets.only(top: 14, bottom: 8),
    child: Row(children: [
      Text(t, style: TextStyle(fontFamily: kHead, fontSize: 16, fontWeight: FontWeight.w700, color: c.tx))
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
        borderRadius: BorderRadius.circular(4)),
    child: ch);

Widget pill(BuildContext c, String t, bool on, VoidCallback f) => GestureDetector(
    onTap: f,
    child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
            color: on ? kAc : c.c1,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: on ? kAc : c.ln)),
        child: Text(t,
            style: TextStyle(
                color: on ? kInk : c.tx, fontWeight: on ? FontWeight.w700 : FontWeight.w400, fontSize: 14))));

Widget chipsWrap(List<Widget> w) => Wrap(spacing: 6, runSpacing: 6, children: w);

Widget btn(BuildContext c, String t, VoidCallback f, {bool ghost = false, IconData? i}) => SizedBox(
    height: 46,
    child: Material(
        color: ghost ? c.c2 : kAc,
        borderRadius: BorderRadius.circular(4),
        child: InkWell(
            borderRadius: BorderRadius.circular(4),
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
        decoration: BoxDecoration(color: c.c1, borderRadius: BorderRadius.circular(4)),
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
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(4), borderSide: BorderSide.none)));

Widget segCtl(BuildContext c, List<String> l, int cur, void Function(int) f) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.ln))),
    child: Row(children: [
      for (var i = 0; i < l.length; i++)
        Expanded(
            child: InkWell(
                onTap: () => f(i),
                child: Container(
                    constraints: const BoxConstraints(minHeight: 48),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(border: Border(bottom: BorderSide(width: 3, color: i == cur ? kAc : Colors.transparent))),
                    child: Text(l[i], style: TextStyle(color: i == cur ? c.tx : c.mu, fontWeight: i == cur ? FontWeight.w700 : FontWeight.w500)))))
    ]));

Widget drop(BuildContext c, String v, Map<String, String> items, void Function(String) f) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12),
    decoration: BoxDecoration(color: c.c2, borderRadius: BorderRadius.circular(4)),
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
    InkWell(
        onTap: f,
        child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            constraints: const BoxConstraints(minHeight: 60),
            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.ln))),
            child: Row(children: [
              if (i != Icons.fitness_center) ...[Icon(i, color: c.mu, size: 22), const SizedBox(width: 12)],
              Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: c.tx)),
                const SizedBox(height: 2),
                Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: c.mu, fontSize: 12.5, height: 1.5))
              ])),
              if (tags.any((x) => x.isNotEmpty)) ...[
                const SizedBox(width: 8),
                Text(tags.where((x) => x.isNotEmpty).join('\n'), textAlign: TextAlign.end, style: TextStyle(fontSize: 12, color: c.mu))
              ]
            ])));

Widget statBox(BuildContext c, String v, String l) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: c.c1, borderRadius: BorderRadius.circular(4)),
    child: Column(children: [
      Text(v, style: TextStyle(fontFamily: kHead, fontSize: 22, fontWeight: FontWeight.w800, color: c.ac)),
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
    padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(t, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: c.tx)),
      const SizedBox(height: 2),
      Text(sub, style: TextStyle(fontSize: 13, color: c.mu)),
      if (action != null && onTap != null) ...[const SizedBox(height: 10), Align(alignment: AlignmentDirectional.centerStart, child: SizedBox(width: 160, child: btn(c, action, onTap)))]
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
