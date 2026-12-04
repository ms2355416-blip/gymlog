import 'package:flutter/material.dart';

const kAc = Color(0xFFFFC53D), kInk = Color(0xFF1B1D1F);

extension Th on BuildContext {
  bool get dk => Theme.of(this).brightness == Brightness.dark;
  Color get bg => dk ? const Color(0xFF0D1117) : const Color(0xFFF2F4F7);
  Color get c1 => dk ? const Color(0xFF161B22) : Colors.white;
  Color get c2 => dk ? const Color(0xFF1F2630) : const Color(0xFFEEF1F5);
  Color get tx => dk ? const Color(0xFFF0F3F6) : const Color(0xFF151A21);
  Color get mu => dk ? const Color(0xFF8B95A5) : const Color(0xFF6A7482);
  Color get ln => dk ? const Color(0xFF262D38) : const Color(0xFFDDE2E9);
}

Widget gap(double h) => SizedBox(height: h);

Widget hdr(BuildContext c, String t, {Widget? trailing}) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Row(children: [
      Expanded(child: Text(t, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: c.tx))),
      if (trailing != null) trailing
    ]));

Widget h2(BuildContext c, String t) => Padding(
    padding: const EdgeInsets.only(top: 14, bottom: 8),
    child: Text(t, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: c.tx)));

Widget card(BuildContext c, Widget ch) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(color: c.c1, borderRadius: BorderRadius.circular(18), border: Border.all(color: c.ln)),
    child: ch);

Widget pill(BuildContext c, String t, bool on, VoidCallback f) => GestureDetector(
    onTap: f,
    child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
            color: on ? kAc : c.c1,
            borderRadius: BorderRadius.circular(20),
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
        height: 84,
        decoration: BoxDecoration(color: c.c1, borderRadius: BorderRadius.circular(16), border: Border.all(color: c.ln)),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(i, color: kAc, size: 28),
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
                  child: Icon(i, color: kAc)),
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
                      decoration: BoxDecoration(color: c.c2, borderRadius: BorderRadius.circular(10)),
                      child: Text(x, style: TextStyle(fontSize: 11, color: c.mu)))
              ])
            ])));

Widget statBox(BuildContext c, String v, String l) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: c.c1, borderRadius: BorderRadius.circular(16), border: Border.all(color: c.ln)),
    child: Column(children: [
      Text(v, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: c.tx)),
      Text(l, textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: c.mu))
    ]));

Widget progBar(BuildContext c, String l, double v, double mx, String u) => Column(children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text(l, style: TextStyle(color: c.tx)),
        Text('${v.round()} / ${mx.round()} $u', style: TextStyle(fontWeight: FontWeight.w700, color: c.tx))
      ]),
      const SizedBox(height: 4),
      ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
              value: (v / (mx == 0 ? 1 : mx)).clamp(0.0, 1.0).toDouble(), minHeight: 8, backgroundColor: c.c2, color: kAc)),
      const SizedBox(height: 10)
    ]);
