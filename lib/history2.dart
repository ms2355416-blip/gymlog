import 'package:flutter/material.dart';
import 'foodsearch.dart' show toNum;
import 'live.dart' show fmtW, fmtDur, sessionStats;
import 'program.dart' show sessions, resumeBanner;
import 'store.dart';
import 'strength.dart' show e1rm;
import 'ui.dart';

Map? sessionById(dynamic id) {
  for (final s in sessions) {
    if (s['id'] == id) return s as Map;
  }
  return null;
}

// ───────────────────────── سجل الجلسات ─────────────────────────
class SessionsPage extends StatefulWidget {
  const SessionsPage({super.key});
  @override
  State<SessionsPage> createState() => _SPS();
}

class _SPS extends State<SessionsPage> {
  final Set<dynamic> sel = {};

  @override
  Widget build(BuildContext c) {
    return Scaffold(
        appBar: AppBar(title: Text(sel.isEmpty ? 'سجل الجلسات' : 'اخترت ${sel.length}'), actions: [
          if (sel.length == 2)
            TextButton(
                onPressed: () {
                  final l = sel.toList();
                  setState(() => sel.clear());
                  Navigator.push(c, MaterialPageRoute(builder: (_) => ComparePage(l[0], l[1])));
                },
                child: const Text('قارن')),
          if (sel.isNotEmpty) IconButton(onPressed: () => setState(sel.clear), icon: const Icon(Icons.close))
        ]),
        body: ListenableBuilder(
            listenable: store,
            builder: (ctx, _) {
              final l = sessions.cast<Map>().toList()..sort((a, b) => num0(b['start']).compareTo(num0(a['start'])));
              final now = DateTime.now().millisecondsSinceEpoch;
              final week = l.where((s) => now - num0(s['start']) < 7 * 86400000).length;
              final totalVol = l.fold(0.0, (a, s) => a + (sessionStats(s)['vol'] as double));
              final avgDur = l.isEmpty ? 0 : l.fold(0, (a, s) => a + (sessionStats(s)['dur'] as int)) ~/ l.length;
              // تمارين قديمة قبل النظام الجديد (بدون جلسة)
              final legacy = <String, List<Map>>{};
              for (final x in store.sets) {
                if (x['sid'] == null) (legacy['${x['date']}'] ??= []).add(x as Map);
              }
              final ld = legacy.keys.toList()..sort((a, b) => b.compareTo(a));
              return ListView(padding: const EdgeInsets.all(14), children: [
                resumeBanner(ctx),
                if (l.isNotEmpty)
                  Row(children: [
                    Expanded(child: statBox(ctx, '${l.length}', 'جلسة')),
                    const SizedBox(width: 6),
                    Expanded(child: statBox(ctx, '$week', 'آخر 7 أيام')),
                    const SizedBox(width: 6),
                    Expanded(child: statBox(ctx, fmtDur(avgDur), 'متوسط المدة')),
                  ]),
                if (l.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text('إجمالي الحجم المسجّل: ${totalVol.round()} كجم. اضغط مطولًا على جلستين للمقارنة.', style: TextStyle(color: ctx.mu, fontSize: 12.5))),
                if (l.isEmpty) emptyState(ctx, Icons.history, 'مفيش جلسات لسه', 'ابدأ تمرين من برنامجك وهيتسجل هنا بعد الإنهاء.'),
                gap(8),
                for (final s in l)
                  Builder(builder: (_) {
                    final st = sessionStats(s);
                    final on = sel.contains(s['id']);
                    return GestureDetector(
                        onLongPress: () => setState(() => on ? sel.remove(s['id']) : sel.add(s['id'])),
                        onTap: () {
                          if (sel.isNotEmpty) {
                            setState(() => on ? sel.remove(s['id']) : sel.add(s['id']));
                          } else {
                            Navigator.push(ctx, MaterialPageRoute(builder: (_) => SessionDetailPage(s['id'])));
                          }
                        },
                        child: Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(color: ctx.c1, borderRadius: BorderRadius.circular(16), border: Border.all(color: on ? kAc : ctx.ln, width: on ? 2 : 1)),
                            child: Row(children: [
                              Expanded(
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text('${s['dname']} • ${s['date']}', style: TextStyle(fontWeight: FontWeight.w800, color: ctx.tx)),
                                Text('${s['pname']}', style: TextStyle(color: ctx.mu, fontSize: 12)),
                                gap(4),
                                Text('${st['sets']} مجموعة • ${(st['vol'] as double).round()} كجم • ${fmtDur(st['dur'] as int)}', style: TextStyle(color: ctx.mu, fontSize: 12.5))
                              ])),
                              if (on) Icon(Icons.check_circle, color: ctx.ac) else Icon(Icons.chevron_left, color: ctx.mu)
                            ])));
                  }),
                if (ld.isNotEmpty) ...[
                  h2(ctx, 'تمارين قديمة (قبل البرامج)'),
                  Text('دي بتفضل زي ما هي وبتتحسب في التقدم والأرقام القياسية.', style: TextStyle(color: ctx.mu, fontSize: 12.5)),
                  gap(6),
                  for (final d in ld.take(30))
                    ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(d, style: TextStyle(color: ctx.tx, fontWeight: FontWeight.w700)),
                        subtitle: Text('${legacy[d]!.length} مجموعة • ${legacy[d]!.map((x) => x['ex']).toSet().length} تمرين', style: TextStyle(color: ctx.mu)),
                        trailing: Icon(Icons.chevron_left, color: ctx.mu),
                        onTap: () => Navigator.push(ctx, MaterialPageRoute(builder: (_) => LegacyDayPage(d))))
                ],
                gap(30)
              ]);
            }));
  }
}

class LegacyDayPage extends StatelessWidget {
  final String date;
  const LegacyDayPage(this.date, {super.key});
  @override
  Widget build(BuildContext c) {
    final l = [for (final x in store.sets) if (x['date'] == date && x['sid'] == null) x as Map]..sort((a, b) => num0(a['id']).compareTo(num0(b['id'])));
    final by = <String, List<Map>>{};
    for (final x in l) {
      (by['${x['ex']}'] ??= []).add(x);
    }
    return Scaffold(
        appBar: AppBar(title: Text(date)),
        body: ListView(padding: const EdgeInsets.all(14), children: [
          for (final e in by.entries)
            card(c, Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(e.key, style: TextStyle(fontWeight: FontWeight.w800, color: c.tx)),
              gap(4),
              Text(e.value.map((x) => '${fmtW(x['w'])}×${num0(x['r']).toInt()}').join('  •  '), style: TextStyle(color: c.mu))
            ]))
        ]));
  }
}

// ───────────────────────── تفاصيل جلسة (مراجعة + تعديل + حذف) ─────────────────────────
class SessionDetailPage extends StatelessWidget {
  final dynamic sid;
  const SessionDetailPage(this.sid, {super.key});

  void _upd(Map s, int ei, int si, Map set) {
    final r = num0(set['r']);
    if (r < 1) return;
    final sk = '${s['id']}:$ei:$si';
    for (final x in store.sets) {
      if (x['sk'] == sk) {
        x['w'] = num0(set['w']);
        x['r'] = r.toInt();
        break;
      }
    }
    store.saveQuiet();
  }

  @override
  Widget build(BuildContext c) {
    return Scaffold(
        appBar: AppBar(title: const Text('تفاصيل الجلسة'), actions: [
          IconButton(
              onPressed: () async {
                final s = sessionById(sid);
                if (s == null) return;
                final st = sessionStats(s);
                final ok = await showDialog<bool>(
                    context: c,
                    builder: (ctx) => AlertDialog(
                            title: const Text('حذف الجلسة؟'),
                            content: Text('هتتحذف جلسة «${s['dname']}» بتاريخ ${s['date']} وكل مجموعاتها (${st['sets']} مجموعة). ده هيأثر على التقدم والأرقام القياسية، ومش هينفع تتراجع.'),
                            actions: [
                              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
                              TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حذف نهائيًا', style: TextStyle(color: kBad)))
                            ]));
                if (ok == true) {
                  sessions.removeWhere((x) => x['id'] == sid);
                  store.sets.removeWhere((x) => x['sid'] == sid);
                  store.touch();
                  if (c.mounted) Navigator.pop(c);
                }
              },
              icon: const Icon(Icons.delete_outline))
        ]),
        body: ListenableBuilder(
            listenable: store,
            builder: (ctx, _) {
              final s = sessionById(sid);
              if (s == null) return emptyState(ctx, Icons.search_off, 'الجلسة مش موجودة', '');
              final st = sessionStats(s);
              final exs = (s['ex'] as List).cast<Map>();
              return ListView(padding: const EdgeInsets.all(14), children: [
                Text('${s['dname']} — ${s['pname']}', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: ctx.tx)),
                Text('${s['date']} • ${fmtDur(st['dur'] as int)} • ${(st['vol'] as double).round()} كجم', style: TextStyle(color: ctx.mu)),
                Text('تقدر تعدّل الوزن والتكرارات، والتعديل بيتحدّث في السجل والتقدم.', style: TextStyle(color: ctx.mu, fontSize: 12)),
                gap(8),
                for (var ei = 0; ei < exs.length; ei++)
                  card(
                      ctx,
                      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${exs[ei]['n']}${exs[ei]['skipped'] == true ? '  (اتخطى)' : ''}', style: TextStyle(fontWeight: FontWeight.w800, color: ctx.tx)),
                        if ('${exs[ei]['note']}'.isNotEmpty) Text('📝 ${exs[ei]['note']}', style: TextStyle(color: ctx.mu, fontSize: 12.5)),
                        gap(6),
                        for (var si = 0; si < (exs[ei]['sets'] as List).length; si++)
                          Builder(builder: (_) {
                            final set = (exs[ei]['sets'] as List)[si] as Map;
                            final done = set['done'] == true;
                            final tyl = set['ty'] == 'w' ? 'إحماء' : (set['ty'] == 'd' ? 'دروب' : '${si + 1}');
                            if (!done) {
                              return Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: Text('$tyl  —  ${set['skip'] == true ? 'اتخطت' : 'ما اتنفذتش'}', style: TextStyle(color: ctx.mu, fontSize: 12.5)));
                            }
                            return Row(children: [
                              SizedBox(width: 50, child: Text(tyl, style: TextStyle(color: ctx.mu, fontWeight: FontWeight.w700))),
                              Expanded(
                                  child: TextFormField(
                                      key: ValueKey('hw${set['k']}'),
                                      initialValue: fmtW(set['w']),
                                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                      textAlign: TextAlign.center,
                                      style: TextStyle(color: ctx.tx, fontWeight: FontWeight.w800),
                                      onChanged: (v) {
                                        set['w'] = toNum(v) ?? 0.0;
                                        _upd(s, ei, si, set);
                                      },
                                      decoration: const InputDecoration(isDense: true, suffixText: 'كجم'))),
                              const SizedBox(width: 14),
                              Expanded(
                                  child: TextFormField(
                                      key: ValueKey('hr${set['k']}'),
                                      initialValue: '${num0(set['r']).toInt()}',
                                      keyboardType: TextInputType.number,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(color: ctx.tx, fontWeight: FontWeight.w800),
                                      onChanged: (v) {
                                        final n = toNum(v);
                                        if (n != null && n >= 1 && n <= 200) {
                                          set['r'] = n.round();
                                          _upd(s, ei, si, set);
                                        }
                                      },
                                      decoration: const InputDecoration(isDense: true, suffixText: 'تكرار')))
                            ]);
                          })
                      ]))
              ]);
            }));
  }
}

// ───────────────────────── مقارنة جلستين ─────────────────────────
class ComparePage extends StatelessWidget {
  final dynamic a, b;
  const ComparePage(this.a, this.b, {super.key});

  Map<String, dynamic> _by(Map s) {
    final m = <String, dynamic>{};
    for (final ex in s['ex'] as List) {
      final ds = (ex['sets'] as List).where((x) => x['done'] == true && x['ty'] != 'w').toList();
      if (ds.isEmpty) continue;
      var vol = 0.0;
      Map? best;
      for (final x in ds) {
        vol += num0(x['w']) * num0(x['r']);
        if (best == null || e1rm(num0(x['w']), num0(x['r'])) > e1rm(num0(best['w']), num0(best['r']))) best = x as Map;
      }
      m['${ex['n']}'] = {'vol': vol, 'best': '${fmtW(best!['w'])}×${num0(best['r']).toInt()}', 'sets': ds.length};
    }
    return m;
  }

  @override
  Widget build(BuildContext c) {
    final sa = sessionById(a), sb = sessionById(b);
    if (sa == null || sb == null) return Scaffold(appBar: AppBar(), body: emptyState(c, Icons.search_off, 'جلسة مش موجودة', ''));
    // الأقدم على اليمين (اللي قبل) والأحدث بعده
    final older = num0(sa['start']) <= num0(sb['start']) ? sa : sb;
    final newer = identical(older, sa) ? sb : sa;
    final mo = _by(older), mn = _by(newer);
    final names = {...mo.keys, ...mn.keys}.toList();
    final so = sessionStats(older), sn = sessionStats(newer);
    Widget col(String t, String v, {bool b = false}) => Expanded(child: Center(child: Text('$t$v', style: TextStyle(color: b ? c.ac : c.tx, fontSize: 12.5, fontWeight: b ? FontWeight.w800 : FontWeight.w500))));
    return Scaffold(
        appBar: AppBar(title: const Text('مقارنة جلستين')),
        body: ListView(padding: const EdgeInsets.all(14), children: [
          card(
              c,
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('الأقدم: ${older['dname']} (${older['date']})', style: TextStyle(color: c.mu)),
                Text('الأحدث: ${newer['dname']} (${newer['date']})', style: TextStyle(color: c.tx, fontWeight: FontWeight.w700)),
                gap(8),
                Text('الحجم: ${(so['vol'] as double).round()} ← ${(sn['vol'] as double).round()} كجم', style: TextStyle(color: c.tx)),
                Text('المجموعات: ${so['sets']} ← ${sn['sets']}', style: TextStyle(color: c.tx)),
                Text('المدة: ${fmtDur(so['dur'] as int)} ← ${fmtDur(sn['dur'] as int)}', style: TextStyle(color: c.tx))
              ])),
          h2(c, 'كل تمرين: الأقدم ← الأحدث'),
          for (final n in names)
            card(
                c,
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(n, style: TextStyle(fontWeight: FontWeight.w800, color: c.tx)),
                  gap(4),
                  Row(children: [
                    col('أفضل: ', mo[n] == null ? '—' : '${mo[n]['best']}'),
                    col('', '←'),
                    col('أفضل: ', mn[n] == null ? '—' : '${mn[n]['best']}', b: true)
                  ]),
                  Row(children: [
                    col('حجم: ', mo[n] == null ? '—' : '${(mo[n]['vol'] as double).round()}'),
                    col('', '←'),
                    col('حجم: ', mn[n] == null ? '—' : '${(mn[n]['vol'] as double).round()}', b: true)
                  ])
                ]))
        ]));
  }
}
