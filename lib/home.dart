import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'data.dart';
import 'store.dart';
import 'ui.dart';
import 'nut.dart';
import 'work.dart';

class Ring extends StatelessWidget {
  final double v, mx;
  final String l, u;
  const Ring(this.v, this.mx, this.l, this.u, {super.key});
  @override
  Widget build(BuildContext c) => Column(children: [
        SizedBox(
            width: 84,
            height: 84,
            child: Stack(alignment: Alignment.center, children: [
              SizedBox(
                  width: 84,
                  height: 84,
                  child: CircularProgressIndicator(
                      value: (v / (mx == 0 ? 1 : mx)).clamp(0.0, 1.0).toDouble(),
                      strokeWidth: 7,
                      backgroundColor: c.c2,
                      color: kAc,
                      strokeCap: StrokeCap.round)),
              Text('${v.round()}', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: c.tx))
            ])),
        Text(l, style: TextStyle(fontWeight: FontWeight.w700, color: c.tx)),
        Text('من ${mx.round()} $u', style: TextStyle(fontSize: 11, color: c.mu))
      ]);
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HS();
}

class _HS extends State<HomePage> {
  final ex = TextEditingController(), w = TextEditingController(), r = TextEditingController();
  String rs = '90';
  Timer? tm;
  DateTime end = DateTime.now();
  int left = 0;

  void sync() {
    if (ex.text != store.curEx) ex.text = store.curEx;
  }

  @override
  void initState() {
    super.initState();
    ex.text = store.curEx;
    store.addListener(sync);
  }

  @override
  void dispose() {
    store.removeListener(sync);
    tm?.cancel();
    super.dispose();
  }

  void startRest(int s) {
    tm?.cancel();
    end = DateTime.now().add(Duration(seconds: s));
    setState(() => left = s);
    tm = Timer.periodic(const Duration(milliseconds: 250), (_) {
      final l = end.difference(DateTime.now()).inSeconds + 1;
      if (l <= 1 && DateTime.now().isAfter(end)) {
        tm?.cancel();
        HapticFeedback.vibrate();
        if (mounted) setState(() => left = 0);
      } else if (mounted) {
        setState(() => left = l);
      }
    });
  }

  String last() {
    final e = ex.text.trim();
    final p = store.sets.where((s) => s['ex'] == e && (s['date'] as String).compareTo(today()) < 0).toList();
    if (p.isEmpty) return '';
    final d = p.last['date'];
    return 'آخر مرة ($d): ${p.where((s) => s['date'] == d).map((s) => '${s['w']}×${s['r']}').join('  ')}';
  }

  void pickName(String n) {
    store.curEx = n;
    ex.text = n;
    final plan = store.db['plan'] as Map?;
    final rows = plan == null ? null : plan['rows'];
    final row = rows is Map ? rows[n] : null;
    if (row is Map && '${row['w']}'.isNotEmpty) {
      w.text = '${row['w']}';
    } else {
      final prev = store.sets.where((s) => s['ex'] == n).toList();
      if (prev.isNotEmpty) w.text = '${prev.last['w']}';
    }
    if (row is Map && '${row['reps']}'.replaceAll(RegExp(r'[^0-9]'), '').isNotEmpty) {
      r.text = '${row['reps']}'.replaceAll(RegExp(r'[^0-9]'), '');
    }
    setState(() {});
  }

  void add() {
    final e = ex.text.trim(), wv = double.tryParse(w.text), rv = int.tryParse(r.text);
    if (e.isEmpty || wv == null || rv == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اكتب التمرين والوزن والتكرارات')));
      return;
    }
    final prevW = store.sets.where((s) => s['ex'] == e).map((s) => num0(s['w'])).toList();
    final isPr = wv > 0 && prevW.isNotEmpty && wv > prevW.reduce((a, b) => a > b ? a : b);
    store.sets.add({'id': DateTime.now().millisecondsSinceEpoch, 'date': today(), 'ex': e, 'w': wv, 'r': rv});
    store.curEx = e;
    r.clear();
    store.touch();
    if (isPr) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('رقم قياسي جديد في $e: $wv كجم!')));
    final s = int.parse(rs);
    if (s > 0) startRest(s);
  }

  @override
  Widget build(BuildContext c) {
    final t = today();
    final F = store.foods.where((x) => x['date'] == t).toList();
    double sm(String k) => F.fold(0.0, (a, x) => a + num0(x[k]));
    final g = store.goals, sk = store.streak();
    final plan = store.db['plan'] as Map?;
    final gr = <String, List>{};
    for (final s in store.sets.where((s) => s['date'] == t)) {
      (gr[s['ex'] as String] ??= []).add(s);
    }
    final lastS = last();
    final wk0 = DateTime.now().subtract(Duration(days: DateTime.now().weekday % 7));
    final doneW = store.sets.where((s) => (s['date'] as String).compareTo(iso(wk0)) >= 0).map((s) => s['date']).toSet().length;
    final goalW = num0(store.db['weekGoal']).toInt().clamp(1, 7);
    final pool = EXS.where((e) => e.cat.isEmpty).toList();
    final ed = pool[(DateTime.now().millisecondsSinceEpoch ~/ 86400000) % pool.length];
    return ListView(padding: const EdgeInsets.all(14), children: [
      Row(children: [
        Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(color: const Color(0xFF0D1117), borderRadius: BorderRadius.circular(14), border: Border.all(color: c.ln)),
            child: const Icon(Icons.fitness_center, color: Color(0xFF5BC8F5), size: 26)),
        const SizedBox(width: 10),
        Expanded(child: Text('جيم لوج', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: c.tx))),
        Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(color: c.c1, borderRadius: BorderRadius.circular(20), border: Border.all(color: c.ln)),
            child: Row(children: [const Icon(Icons.local_fire_department, color: kAc, size: 20), const SizedBox(width: 4), Text('$sk', style: const TextStyle(color: kAc, fontWeight: FontWeight.w800))]))
      ]),
      gap(14),
      if (left > 0)
        Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(color: kAc, borderRadius: BorderRadius.circular(14)),
            child: Row(children: [
              const Expanded(child: Text('راحة بين المجموعات', style: TextStyle(color: kInk, fontWeight: FontWeight.w700))),
              Text('${left ~/ 60}:${(left % 60).toString().padLeft(2, '0')}', style: const TextStyle(color: kInk, fontWeight: FontWeight.w800, fontSize: 20)),
              TextButton(
                  onPressed: () {
                    tm?.cancel();
                    setState(() => left = 0);
                  },
                  child: const Text('تخطي', style: TextStyle(color: kInk)))
            ])),
      if (sk >= 3)
        Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: kAc.withOpacity(.14), borderRadius: BorderRadius.circular(14), border: Border.all(color: kAc.withOpacity(.4))),
            child: Row(children: [
              const Icon(Icons.bolt, color: kAc),
              const SizedBox(width: 8),
              Expanded(child: Text('$sk أيام تمرين متتالية — خد يوم راحة عشان عضلاتك تستشفي.', style: TextStyle(color: c.tx)))
            ])),
      card(c, Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
        Ring(sm('k'), num0(g['kcal']), 'سعرات', 'kcal'),
        Ring(sm('p'), num0(g['p']), 'بروتين', 'جم'),
        Ring(store.waterToday(), num0(g['w']), 'مياه', 'مل')
      ])),
      row2(tile(c, Icons.qr_code_scanner, 'مسح باركود', () => Navigator.push(c, MaterialPageRoute(builder: (_) => ScanPage(c)))),
          tile(c, Icons.restaurant, 'أضف وجبة', () => store.go(2, n: 1))),
      gap(10),
      row2(tile(c, Icons.water_drop, '+ كوب مياه', () => store.water(250)), tile(c, Icons.list_alt, 'جدولي', () => store.go(1, w: 1))),
      gap(12),
      card(c, Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text('هدف الأسبوع: $doneW من $goalW تمرين', style: TextStyle(fontWeight: FontWeight.w700, color: c.tx))),
          IconButton(
              onPressed: () {
                store.db['weekGoal'] = (goalW - 1).clamp(1, 7);
                store.touch();
              },
              icon: Icon(Icons.remove_circle_outline, color: c.mu)),
          IconButton(
              onPressed: () {
                store.db['weekGoal'] = (goalW + 1).clamp(1, 7);
                store.touch();
              },
              icon: const Icon(Icons.add_circle_outline, color: kAc))
        ]),
        progBar(c, '', doneW.toDouble(), goalW.toDouble(), 'تمرين')
      ])),
      GestureDetector(
          onTap: () => showEx(context, ed),
          child: card(c, Row(children: [
            Container(width: 44, height: 44, decoration: BoxDecoration(color: c.c2, borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.lightbulb_outline, color: kAc)),
            const SizedBox(width: 12),
            Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('تمرين اليوم المقترح', style: TextStyle(color: c.mu, fontSize: 12)),
              Text(ed.n, style: TextStyle(fontWeight: FontWeight.w800, color: c.tx)),
              Text('${ed.en} • ${gName[ed.pri]}', style: TextStyle(color: c.mu, fontSize: 12))
            ])),
            Icon(Icons.chevron_left, color: c.mu)
          ]))),
      if (plan != null)
        card(c, Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text('${plan['t']}', style: TextStyle(fontWeight: FontWeight.w700, color: c.tx))),
            IconButton(
                onPressed: () {
                  store.db['plan'] = null;
                  store.touch();
                },
                icon: Icon(Icons.close, color: c.mu))
          ]),
          chipsWrap([
            for (final n in (plan['ex'] as List).cast<String>())
              pill(c, n, gr.containsKey(n), () => pickName(n))
          ])
        ])),
      card(c, Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('سجّل مجموعة', style: TextStyle(fontWeight: FontWeight.w700, color: c.tx)),
        gap(8),
        field(c, ex, 'اسم التمرين', on: (v) {
          store.curEx = v;
          setState(() {});
        }),
        if (ex.text.trim().isNotEmpty && !BY.containsKey(ex.text.trim()))
          Padding(
              padding: const EdgeInsets.only(top: 6),
              child: chipsWrap([
                for (final n in EXS.map((e) => e.n).where((n) => n.contains(ex.text.trim())).take(5))
                  pill(c, n, false, () {
                    ex.text = n;
                    store.curEx = n;
                    setState(() {});
                  })
              ])),
        if (lastS.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(lastS, style: TextStyle(color: c.mu, fontSize: 13))),
        gap(8),
        row2(field(c, w, 'الوزن كجم (0 لوزن الجسم)', nm: true), field(c, r, 'التكرارات', nm: true)),
        gap(8),
        row2(drop(c, rs, {'60': 'راحة 60 ث', '90': 'راحة 90 ث', '120': 'راحة 2 د', '180': 'راحة 3 د', '0': 'بدون مؤقت'}, (v) => setState(() => rs = v)),
            btn(c, 'سجّل', add, i: Icons.check))
      ])),
      for (final k in gr.keys)
        card(c, Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(k, style: TextStyle(fontWeight: FontWeight.w700, color: c.tx)),
          for (var i = 0; i < gr[k]!.length; i++)
            Row(children: [
              Expanded(child: Text('مجموعة ${i + 1}: ${gr[k]![i]['w']} كجم × ${gr[k]![i]['r']}', style: TextStyle(color: c.tx))),
              IconButton(
                  onPressed: () {
                    store.sets.remove(gr[k]![i]);
                    store.touch();
                  },
                  icon: Icon(Icons.delete_outline, color: c.mu))
            ])
        ]))
    ]);
  }
}
