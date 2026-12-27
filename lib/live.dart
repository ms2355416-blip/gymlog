import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'adapt.dart';
import 'data.dart';
import 'foodsearch.dart' show toNum;
import 'history2.dart';
import 'notify.dart';
import 'program.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'ai/model_manager.dart';
import 'profile.dart' show keepAwakePref, restPref;
import 'store.dart';
import 'strength.dart' show e1rm;
import 'ui.dart';
import 'work.dart' show showEx;

// الجلسة المباشرة بتتخزّن كلها في store.db['live'] مع كل تعديل (الوزن، التكرارات، المجموعات المكتملة،
// التمرين الحالي، مؤقت الراحة، وقت البداية). لو التطبيق اتقفل أو الصفحة اتغيرت، بتلاقيها تاني.
// الجلسة ليها id ثابت واحد: إعادة التحميل أو الحفظ المتكرر ما بيعملش جلسات مكررة.

String fmtW(dynamic w) {
  if (w == null) return '';
  final v = num0(w);
  if (v == v.roundToDouble()) return v.toStringAsFixed(0);
  return v.toStringAsFixed(1);
}

String fmtDur(num sec) {
  final m = (sec / 60).round();
  if (m < 60) return '$m د';
  return '${m ~/ 60} س ${m % 60} د';
}

String _mmss(int s) {
  final m = s ~/ 60, r = s % 60;
  return '${m.toString().padLeft(2, '0')}:${r.toString().padLeft(2, '0')}';
}

List<Map> lastSets(String n) {
  String? d;
  for (final s in store.sets) {
    if (s['ex'] == n) {
      final dd = '${s['date']}';
      if (d == null || dd.compareTo(d) > 0) d = dd;
    }
  }
  if (d == null) return [];
  final l = <Map>[
    for (final s in store.sets)
      if (s['ex'] == n && s['date'] == d) s as Map
  ];
  l.sort((a, b) => num0(a['id']).compareTo(num0(b['id'])));
  return l;
}

Map newSet(List<Map> last, int i, {String ty = 'n'}) {
  final Map? l = last.isEmpty ? null : last[i < last.length ? i : last.length - 1];
  return {'k': uid(), 'w': l == null ? null : num0(l['w']), 'r': l == null ? null : num0(l['r']).toInt(), 'done': false, 'skip': false, 'ty': ty, 'rev': 0};
}

Map newLiveSession(Map p, Map d) {
  final exs = <Map>[];
  for (final x in d['ex'] as List) {
    final n = '${x['n']}';
    final last = lastSets(n);
    final cnt = num0(x['sets']).toInt().clamp(1, 20).toInt();
    exs.add({
      'n': n,
      'note': x['note'] ?? '',
      'rest': num0(x['rest']).toInt(),
      'reps': '${x['reps']}',
      'ss': x['ss'] == true,
      'skipped': false,
      'temp': false,
      'sets': [for (var i = 0; i < cnt; i++) newSet(last, i)]
    });
  }
  return {'id': uid(), 'date': today(), 'start': DateTime.now().millisecondsSinceEpoch, 'pid': p['id'], 'pname': '${p['name']}', 'did': d['id'], 'dname': '${d['name']}', 'ex': exs, 'cur': 0, 'rest': null};
}

Future<void> startWorkout(BuildContext c, Map p, Map d) async {
  if (store.db['live'] is Map) {
    final r = await showDialog<String>(
        context: c,
        builder: (ctx) => AlertDialog(title: const Text('فيه جلسة مفتوحة'), content: const Text('عندك جلسة تمرين لسه ما اتنهتش. تستكملها ولا تبدأ جلسة جديدة (والقديمة تتلغي)؟'), actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, 'resume'), child: const Text('استكمال القديمة')),
              TextButton(onPressed: () => Navigator.pop(ctx, 'new'), child: const Text('جديدة', style: TextStyle(color: kBad)))
            ]));
    if (r == null || !c.mounted) return;
    if (r == 'resume') {
      Navigator.push(c, MaterialPageRoute(builder: (_) => const LivePage()));
      return;
    }
  }
  store.db['live'] = newLiveSession(p, d);
  if (store.db['restAsked'] != true) {
    store.db['restAsked'] = true;
    notifPermission(); // مرة واحدة: عشان إشعار انتهاء الراحة لو التطبيق في الخلفية
  }
  store.touch();
  if (c.mounted) Navigator.push(c, MaterialPageRoute(builder: (_) => const LivePage()));
}

Future<void> discardLive(BuildContext c) async {
  final ok = await showDialog<bool>(
      context: c,
      builder: (ctx) => AlertDialog(title: const Text('إلغاء الجلسة؟'), content: const Text('الجلسة المفتوحة وكل اللي سجلته فيها هيتمسح ومش هيتحفظ في السجل.'), actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('رجوع')),
            TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('إلغاء الجلسة', style: TextStyle(color: kBad)))
          ]));
  if (ok == true) {
    store.db['live'] = null;
    restNotifCancel();
    store.touch();
  }
}

Map<String, dynamic> sessionStats(Map s) {
  var exDone = 0, sets = 0, reps = 0, warm = 0;
  var vol = 0.0;
  final skipped = <String>[];
  for (final ex in s['ex'] as List) {
    final ds = (ex['sets'] as List).where((x) => x['done'] == true).toList();
    final normal = ds.where((x) => x['ty'] != 'w').toList();
    warm += ds.length - normal.length;
    if (ex['skipped'] == true || ds.isEmpty) {
      skipped.add('${ex['n']}');
      continue;
    }
    if (normal.isNotEmpty) exDone++;
    for (final x in normal) {
      sets++;
      reps += num0(x['r']).toInt();
      vol += num0(x['w']) * num0(x['r']);
    }
  }
  final end = s['end'] != null ? num0(s['end']) : DateTime.now().millisecondsSinceEpoch.toDouble();
  return {'ex': exDone, 'sets': sets, 'reps': reps, 'vol': vol, 'warm': warm, 'skipped': skipped, 'dur': ((end - num0(s['start'])) / 1000).round()};
}

Map saveSession(Map live) {
  final s = Map<String, dynamic>.from(live);
  s.remove('cur');
  s.remove('rest');
  s['end'] = DateTime.now().millisecondsSinceEpoch;
  s['dur'] = ((num0(s['end']) - num0(s['start'])) / 1000).round();
  sessions.removeWhere((x) => x['id'] == s['id']);
  sessions.add(s);
  store.sets.removeWhere((x) => x['sid'] == s['id']);
  var t = num0(s['start']).toInt();
  final exs = s['ex'] as List;
  for (var ei = 0; ei < exs.length; ei++) {
    final ex = exs[ei] as Map;
    if (ex['skipped'] == true) continue;
    final ss = ex['sets'] as List;
    for (var si = 0; si < ss.length; si++) {
      final x = ss[si] as Map;
      if (x['done'] != true || x['ty'] == 'w' || num0(x['r']) < 1) continue;
      store.sets.add({'id': t++, 'date': s['date'], 'ex': ex['n'], 'w': num0(x['w']), 'r': num0(x['r']).toInt(), 'sid': s['id'], 'sk': '${s['id']}:$ei:$si'});
    }
  }
  final p = programById(s['pid']);
  if (p != null) {
    final days = p['days'] as List;
    final idx = days.indexWhere((d) => d['id'] == s['did']);
    if (idx >= 0 && days.isNotEmpty) p['next'] = (idx + 1) % days.length;
  }
  store.db['live'] = null;
  restNotifCancel();
  store.touch();
  return s;
}

// ───────────────────────── شاشة التمرين المباشر ─────────────────────────
class LivePage extends StatefulWidget {
  const LivePage({super.key});
  @override
  State<LivePage> createState() => _LS();
}

class _LS extends State<LivePage> {
  Timer? _t;
  final Map<String, List<Map>> _lastCache = {};
  final Set<int> _noteOpen = {};

  Map? get L {
    final l = store.db['live'];
    return l is Map ? l : null;
  }

  @override
  void initState() {
    super.initState();
    if (keepAwakePref) WakelockPlus.enable();
    _t = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  @override
  void dispose() {
    if (keepAwakePref && !modelManager.busy) WakelockPlus.disable();
    _t?.cancel();
    store.flush();
    super.dispose();
  }

  void _tick() {
    if (!mounted) return;
    final l = L;
    if (l != null && l['rest'] is Map) {
      final r = l['rest'] as Map;
      if (r['end'] != null) {
        final left = num0(r['end']) - DateTime.now().millisecondsSinceEpoch;
        if (left <= 0 && r['fired'] != true) {
          r['fired'] = true;
          HapticFeedback.heavyImpact();
          SystemSound.play(SystemSoundType.alert);
          store.saveQuiet();
        }
        if (left < -6000) {
          l['rest'] = null;
          store.saveQuiet();
        }
      }
    }
    setState(() {});
  }

  void _save() => store.saveQuiet();

  void _snack(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  List<Map> _last(String n) => _lastCache.putIfAbsent(n, () => lastSets(n));

  bool _pending(Map e) => e['skipped'] != true && (e['sets'] as List).any((x) => x['done'] != true && x['skip'] != true);

  // ───── المؤقت ─────
  void _startRest(int secs) {
    final l = L;
    if (l == null || secs <= 0) return;
    l['rest'] = {'end': DateTime.now().millisecondsSinceEpoch + secs * 1000, 'total': secs, 'fired': false};
    restNotifSchedule(secs);
  }

  void _restPause() {
    final r = L?['rest'];
    if (r is! Map || r['end'] == null) return;
    final left = ((num0(r['end']) - DateTime.now().millisecondsSinceEpoch) / 1000).ceil();
    r['left'] = left < 0 ? 0 : left;
    r['end'] = null;
    restNotifCancel();
    setState(() {});
    _save();
  }

  void _restResume() {
    final r = L?['rest'];
    if (r is! Map || r['end'] != null) return;
    final left = num0(r['left']).toInt();
    r['end'] = DateTime.now().millisecondsSinceEpoch + left * 1000;
    r['fired'] = false;
    restNotifSchedule(left);
    setState(() {});
    _save();
  }

  void _restAdd(int secs) {
    final r = L?['rest'];
    if (r is! Map) return;
    if (r['end'] != null) {
      r['end'] = num0(r['end']).toInt() + secs * 1000;
      r['total'] = (num0(r['total']).toInt() + secs).clamp(1, 3600);
      r['fired'] = false;
      final left = ((num0(r['end']) - DateTime.now().millisecondsSinceEpoch) / 1000).ceil();
      restNotifSchedule(left < 1 ? 1 : left);
    } else {
      r['left'] = (num0(r['left']).toInt() + secs).clamp(0, 3600);
    }
    setState(() {});
    _save();
  }

  void _restSkip() {
    L?['rest'] = null;
    restNotifCancel();
    setState(() {});
    _save();
  }

  // ───── المجموعات ─────
  void _toggle(List<Map> exs, int ei, int si) {
    final l = L;
    if (l == null) return;
    final ex = exs[ei];
    final sets = (ex['sets'] as List).cast<Map>();
    final s = sets[si];
    if (s['done'] == true) {
      setState(() => s['done'] = false);
      _save();
      return;
    }
    final r = s['r'];
    if (r == null || num0(r) < 1) {
      _snack('اكتب التكرارات الأول');
      return;
    }
    if (num0(r) > 200 || num0(s['w']) > 1000 || num0(s['w']) < 0) {
      _snack('راجع الوزن (0–1000) والتكرارات (1–200)');
      return;
    }
    HapticFeedback.mediumImpact();
    setState(() {
      s['done'] = true;
      s['skip'] = false;
      s['w'] = s['w'] ?? 0.0;
      s['r'] = num0(r).toInt();
      _afterCheck(l, exs, ei, s);
    });
    _save();
  }

  void _afterCheck(Map l, List<Map> exs, int ei, Map s) {
    final ex = exs[ei];
    // سوبر سيت: روح للتمرين اللي بعده من غير راحة
    if (ex['ss'] == true && ei + 1 < exs.length && _pending(exs[ei + 1])) {
      l['cur'] = ei + 1;
      return;
    }
    final auto = store.db['restAuto'] != false;
    final secs = num0(ex['rest']).toInt();
    if (auto && s['ty'] != 'w' && secs > 0) _startRest(secs);
    // تاني تمرين في السوبر سيت: ارجع للأول للجولة الجاية
    if (ei > 0 && exs[ei - 1]['ss'] == true && _pending(exs[ei - 1])) {
      l['cur'] = ei - 1;
      return;
    }
    if (!_pending(ex)) {
      for (var j = ei + 1; j < exs.length; j++) {
        if (_pending(exs[j])) {
          l['cur'] = j;
          return;
        }
      }
    }
  }

  void _setMenu(List<Map> exs, int ei, int si) {
    final ex = exs[ei];
    final sets = (ex['sets'] as List).cast<Map>();
    final s = sets[si];
    showModalBottomSheet(
        context: context,
        backgroundColor: context.bg,
        builder: (ctx) => SafeArea(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
              title: const Text('نوع المجموعة'),
              subtitle: Wrap(spacing: 6, children: [
                for (final e in const {'n': 'عادية', 'w': 'إحماء', 'd': 'دروب ست'}.entries)
                  ChoiceChip(
                      label: Text(e.value),
                      selected: s['ty'] == e.key,
                      onSelected: (_) {
                        setState(() => s['ty'] = e.key);
                        _save();
                        Navigator.pop(ctx);
                      })
              ])),
          if (s['done'] == true)
            ListTile(
                leading: const Icon(Icons.undo),
                title: const Text('إلغاء إكمال المجموعة'),
                onTap: () {
                  setState(() => s['done'] = false);
                  _save();
                  Navigator.pop(ctx);
                }),
          if (s['done'] != true)
            ListTile(
                leading: const Icon(Icons.skip_next),
                title: Text(s['skip'] == true ? 'إلغاء التخطي' : 'تخطي المجموعة'),
                onTap: () {
                  setState(() => s['skip'] = s['skip'] != true);
                  _save();
                  Navigator.pop(ctx);
                }),
          if (sets.length > 1)
            ListTile(
                leading: const Icon(Icons.delete_outline, color: kBad),
                title: const Text('حذف المجموعة', style: TextStyle(color: kBad)),
                onTap: () {
                  setState(() => sets.removeAt(si));
                  _save();
                  Navigator.pop(ctx);
                })
        ])));
  }

  void _addSet(Map ex, String ty) {
    final sets = (ex['sets'] as List).cast<Map>();
    final normal = sets.where((x) => x['ty'] != 'w').toList();
    final ref = normal.isNotEmpty ? normal.last : (sets.isNotEmpty ? sets.last : null);
    final ns = newSet([], 0, ty: ty);
    if (ref != null) {
      var w = ref['w'] == null ? null : num0(ref['w']);
      if (w != null && ty == 'd') w = ((w * 0.8) / 2.5).round() * 2.5;
      if (w != null && ty == 'w') w = ((w * 0.5) / 2.5).round() * 2.5;
      ns['w'] = w;
      ns['r'] = ref['r'];
    }
    setState(() {
      if (ty == 'w') {
        sets.insert(0, ns);
      } else {
        sets.add(ns);
      }
    });
    _save();
  }

  void _skipEx(List<Map> exs, int ei) {
    final l = L;
    if (l == null) return;
    final ex = exs[ei];
    setState(() {
      if (ex['skipped'] == true) {
        ex['skipped'] = false;
        for (final s in (ex['sets'] as List).cast<Map>()) {
          if (s['done'] != true) s['skip'] = false;
        }
      } else {
        ex['skipped'] = true;
        for (final s in (ex['sets'] as List).cast<Map>()) {
          if (s['done'] != true) s['skip'] = true;
        }
        for (var j = ei + 1; j < exs.length; j++) {
          if (_pending(exs[j])) {
            l['cur'] = j;
            break;
          }
        }
      }
    });
    _save();
  }

  Future<void> _substitute(Map ex) async {
    final cur = BY['${ex['n']}'];
    if (cur == null) {
      _snack('التمرين ده مش في المكتبة، ما فيش بدائل مقترحة');
      return;
    }
    final l = EXS.where((e) => e.pri == cur.pri && e.n != cur.n).toList()..sort((a, b) => (b.eq == cur.eq ? 1 : 0).compareTo(a.eq == cur.eq ? 1 : 0));
    final pick = await showModalBottomSheet<Ex>(
        context: context,
        isScrollControlled: true,
        backgroundColor: context.bg,
        builder: (ctx) => SafeArea(
                child: SizedBox(
                    height: MediaQuery.of(ctx).size.height * .75,
                    child: Column(children: [
                      Padding(
                          padding: const EdgeInsets.all(14),
                          child: Text('بديل لـ ${cur.n}\n(نفس العضلة الأساسية: ${gName[cur.pri] ?? cur.pri}). بدائل تقريبية، مش مطابقة تمامًا.', style: TextStyle(color: ctx.mu, height: 1.5))),
                      Expanded(
                          child: ListView.builder(
                              itemCount: l.length > 40 ? 40 : l.length,
                              itemBuilder: (_, i) => ListTile(
                                  onTap: () => Navigator.pop(ctx, l[i]),
                                  title: Text(l[i].n, style: TextStyle(fontWeight: FontWeight.w700, color: ctx.tx)),
                                  subtitle: Text('${eqName[l[i].eq] ?? l[i].eq}${l[i].eq == cur.eq ? ' (نفس الجهاز)' : ' (بدل ${eqName[cur.eq] ?? cur.eq})'}', style: TextStyle(color: ctx.mu, fontSize: 12.5)))))
                    ]))));
    if (pick == null) return;
    _swapTo(ex, pick.n);
  }

  void _swapTo(Map ex, String name) {
    final l = L;
    if (l == null) return;
    final exs = l['ex'] as List;
    final list = exs.cast<Map>().toList();
    final ei = list.indexOf(ex);
    if (ei < 0) return;
    setState(() {
      final i = swapExercise(list, ei, name, lastSets(name), factor: l['cbf'] == null ? 1 : num0(l['cbf']));
      l['ex'] = list;
      l['cur'] = i;
      _noteOpen.clear();
    });
    _save();
  }

  Future<void> _busy(List<Map> exs, int ei) async {
    final ex = exs[ei];
    final cur = BY['${ex['n']}'];
    if (cur == null) {
      _snack('التمرين ده مش في المكتبة، ما فيش بدائل مقترحة');
      return;
    }
    final canPostpone = ei + 1 < exs.length && _pending(ex);
    final r = await showBusySheet(context, cur, {for (final x in exs) '${x['n']}'}, canPostpone);
    final l = L;
    if (r == null || !mounted || l == null) return;
    if (r == 'all') {
      await _substitute(ex);
    } else if (r == 'end') {
      setState(() {
        final list = (l['ex'] as List).cast<Map>().toList();
        moveToEnd(list, ei);
        l['ex'] = list;
        _noteOpen.clear();
      });
      _save();
    } else {
      _swapTo(ex, r);
    }
  }

  Future<void> _adapt() async {
    final l = L;
    if (l == null) return;
    final msg = await showAdaptSheet(context, l);
    if (msg == null || !mounted) return;
    setState(() {
      final exs = (l['ex'] as List).cast<Map>();
      final cur = num0(l['cur']).toInt().clamp(0, exs.length - 1).toInt();
      if (!_pending(exs[cur])) {
        final j = exs.indexWhere(_pending);
        if (j >= 0) l['cur'] = j;
      }
    });
    _save();
    if (msg.isNotEmpty) _snack(msg);
  }

  Future<void> _addTemp(List<Map> exs) async {
    final e = await pickExercise(context);
    if (e == null || L == null) return;
    final last = lastSets(e.n);
    setState(() {
      exs.add({
        'n': e.n,
        'note': '',
        'rest': restPref,
        'reps': '',
        'ss': false,
        'skipped': false,
        'temp': true,
        'sets': [for (var i = 0; i < 3; i++) newSet(last, i)]
      });
      L!['cur'] = exs.length - 1;
    });
    _save();
  }

  Future<void> _finish(List<Map> exs) async {
    final l = L;
    if (l == null) return;
    var pend = 0, done = 0;
    for (final e in exs) {
      for (final s in (e['sets'] as List)) {
        if (s['done'] == true) {
          done++;
        } else if (e['skipped'] != true && s['skip'] != true) {
          pend++;
        }
      }
    }
    if (done == 0) {
      final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(title: const Text('ما سجلتش أي مجموعة'), content: const Text('لو أنهيت دلوقتي مفيش حاجة هتتحفظ. تلغي الجلسة؟'), actions: [
                TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('رجوع')),
                TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('إلغاء الجلسة', style: TextStyle(color: kBad)))
              ]));
      if (ok == true) {
        store.db['live'] = null;
        restNotifCancel();
        store.touch();
        if (mounted) Navigator.pop(context);
      }
      return;
    }
    if (pend > 0) {
      final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(title: const Text('إنهاء التمرين؟'), content: Text('فيه $pend مجموعة ما اتنفذتش. هتتسجل كغير منفذة ومش هتتحسب في الحجم.'), actions: [
                TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('رجوع')),
                TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('إنهاء'))
              ]));
      if (ok != true) return;
    }
    _t?.cancel();
    final s = saveSession(l);
    if (!mounted) return;
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => FinishPage(s)));
  }

  // ───── واجهة ─────
  @override
  Widget build(BuildContext c) {
    final l = L;
    if (l == null) {
      return Scaffold(appBar: AppBar(), body: emptyState(c, Icons.check_circle_outline, 'الجلسة خلصت', 'مفيش جلسة مفتوحة.', action: 'رجوع', onTap: () => Navigator.pop(c)));
    }
    final exs = (l['ex'] as List).cast<Map>();
    if (exs.isEmpty) return Scaffold(appBar: AppBar(), body: emptyState(c, Icons.fitness_center, 'مفيش تمارين في الجلسة', '', action: 'إضافة تمرين', onTap: () => _addTemp(exs)));
    final cur = num0(l['cur']).toInt().clamp(0, exs.length - 1).toInt();
    final ex = exs[cur];
    final sets = (ex['sets'] as List).cast<Map>();
    final e = BY['${ex['n']}'];
    final last = _last('${ex['n']}');
    final elapsed = ((DateTime.now().millisecondsSinceEpoch - num0(l['start'])) / 1000).floor();
    final totalDone = [for (final x in exs) ...(x['sets'] as List).where((s) => s['done'] == true)].length;
    final totalSets = [for (final x in exs) ...(x['sets'] as List)].length;
    var firstOpen = -1;
    for (var i = 0; i < sets.length; i++) {
      if (sets[i]['done'] != true && sets[i]['skip'] != true) {
        firstOpen = i;
        break;
      }
    }
    var nIdx = 0;
    final nums = <int>[];
    for (final s in sets) {
      nums.add(s['ty'] == 'w' ? 0 : ++nIdx);
    }

    return Scaffold(
        appBar: AppBar(
            title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${l['dname']}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              Text('${_mmss(elapsed)} • $totalDone/$totalSets مجموعة', style: TextStyle(fontSize: 12, color: c.mu))
            ]),
            actions: [
              IconButton(tooltip: 'إنهاء التمرين', onPressed: () => _finish(exs), icon: Icon(Icons.flag_circle, color: c.ac, size: 28)),
              PopupMenuButton<String>(
                  onSelected: (v) async {
                    if (v == 'temp') await _addTemp(exs);
                    if (v == 'auto') {
                      setState(() => store.db['restAuto'] = store.db['restAuto'] == false);
                      _save();
                    }
                    if (v == 'drop') {
                      await discardLive(c);
                      if (mounted && L == null) Navigator.pop(context);
                    }
                  },
                  itemBuilder: (_) => [
                        const PopupMenuItem(value: 'temp', child: Text('إضافة تمرين مؤقت')),
                        PopupMenuItem(value: 'auto', child: Text(store.db['restAuto'] == false ? 'تشغيل مؤقت الراحة التلقائي' : 'إيقاف مؤقت الراحة التلقائي')),
                        const PopupMenuItem(value: 'drop', child: Text('إلغاء الجلسة'))
                      ])
            ]),
        body: Column(children: [
          // شريط التمارين: الحالي بارز والمتبقي واضح
          SizedBox(
              height: 52,
              child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  itemCount: exs.length,
                  itemBuilder: (_, i) {
                    final x = exs[i];
                    final ss = (x['sets'] as List);
                    final d = ss.where((s) => s['done'] == true).length;
                    final fin = x['skipped'] != true && ss.isNotEmpty && ss.every((s) => s['done'] == true || s['skip'] == true);
                    final on = i == cur;
                    final col = on ? kAc : (fin ? kGood.withOpacity(.25) : c.c2);
                    return GestureDetector(
                        onTap: () => setState(() {
                              l['cur'] = i;
                              _save();
                            }),
                        child: Container(
                            margin: const EdgeInsets.only(left: 6),
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(color: col, borderRadius: BorderRadius.circular(14)),
                            child: Text('${x['n']}  $d/${ss.length}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: on ? kInk : c.tx, decoration: x['skipped'] == true ? TextDecoration.lineThrough : null))));
                  })),
          Expanded(
              child: ListView(padding: const EdgeInsets.fromLTRB(12, 4, 12, 16), children: [
            btn(c, 'ظبّط التمرين على يومك', _adapt, ghost: true, i: Icons.tune),
            gap(8),
            // بطاقة التمرين الحالي
            Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: c.c1, borderRadius: BorderRadius.circular(14)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  GestureDetector(
                      onTap: e == null ? null : () => showEx(c, e),
                      child: Row(children: [
                        Expanded(child: Text('${ex['n']}', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: c.tx))),
                        if (e != null) Icon(Icons.info_outline, color: c.mu, size: 20)
                      ])),
                  if (ex['orig'] != null) Text('بديل لـ ${ex['orig']}', style: TextStyle(color: kWarn, fontSize: 12)),
                  if (e != null) Text('${gName[e.pri] ?? e.pri}${e.sec.isEmpty ? '' : ' + ${e.sec.map((x) => gName[x] ?? x).join('، ')}'}', style: TextStyle(color: c.mu, fontSize: 12.5)),
                  gap(6),
                  Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    if ('${ex['reps']}'.isNotEmpty) _tag(c, 'الهدف ${sets.where((s) => s['ty'] != 'w').length} × ${ex['reps']}'),
                    GestureDetector(
                        onTap: () => _restPicker(ex),
                        child: _tag(c, 'راحة ${num0(ex['rest']).toInt() == 0 ? 'بدون' : '${num0(ex['rest']).toInt()}ث'} ✎')),
                    if (ex['ss'] == true) _tag(c, 'سوبر سيت ⇄ التالي', col: kWarn)
                  ]),
                  if (last.isNotEmpty) ...[
                    gap(6),
                    Text('آخر مرة (${last.first['date']}): ${last.map((s) => '${fmtW(s['w'])}×${num0(s['r']).toInt()}').join(' • ')}', style: TextStyle(color: c.ac, fontSize: 12.5, fontWeight: FontWeight.w600))
                  ] else
                    Padding(padding: const EdgeInsets.only(top: 6), child: Text('أول مرة تسجل التمرين ده', style: TextStyle(color: c.mu, fontSize: 12.5))),
                  if ('${ex['note']}'.isNotEmpty || _noteOpen.contains(cur)) ...[
                    gap(8),
                    TextFormField(
                        key: ValueKey('note$cur${ex['n']}'),
                        initialValue: '${ex['note']}',
                        maxLines: 2,
                        minLines: 1,
                        onChanged: (v) {
                          ex['note'] = v;
                          _save();
                        },
                        style: TextStyle(color: c.tx, fontSize: 13.5),
                        decoration: InputDecoration(hintText: 'ملاحظات التمرين', isDense: true, filled: true, fillColor: c.c2, border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none)))
                  ]
                ])),
            gap(10),
            Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Row(children: [
                  const SizedBox(width: 40),
                  Expanded(flex: 5, child: Center(child: Text('الوزن (كجم)', style: TextStyle(color: c.mu, fontSize: 11.5)))),
                  Expanded(flex: 4, child: Center(child: Text('التكرارات', style: TextStyle(color: c.mu, fontSize: 11.5)))),
                  const SizedBox(width: 58)
                ])),
            for (var i = 0; i < sets.length; i++) _setRow(c, exs, cur, sets[i], i, nums[i], i == firstOpen, last),
            gap(4),
            Row(children: [
              Expanded(child: btn(c, 'مجموعة', () => _addSet(ex, 'n'), ghost: true, i: Icons.add)),
              const SizedBox(width: 6),
              Expanded(child: btn(c, 'إحماء', () => _addSet(ex, 'w'), ghost: true)),
              const SizedBox(width: 6),
              Expanded(child: btn(c, 'دروب ست', () => _addSet(ex, 'd'), ghost: true))
            ]),
            gap(8),
            Wrap(spacing: 8, runSpacing: 0, children: [
              TextButton.icon(onPressed: () => _skipEx(exs, cur), icon: Icon(ex['skipped'] == true ? Icons.undo : Icons.skip_next, size: 18), label: Text(ex['skipped'] == true ? 'استعادة التمرين' : 'تخطي التمرين')),
              TextButton.icon(onPressed: () => _busy(exs, cur), icon: const Icon(Icons.swap_horiz, size: 18), label: const Text('الجهاز مشغول / بديل')),
              TextButton.icon(
                  onPressed: () {
                    setState(() {
                      if (_noteOpen.contains(cur)) {
                        _noteOpen.remove(cur);
                      } else {
                        _noteOpen.add(cur);
                      }
                    });
                  },
                  icon: const Icon(Icons.edit_note, size: 18),
                  label: const Text('ملاحظة')),
              if (cur + 1 < exs.length)
                TextButton.icon(
                    onPressed: () {
                      setState(() => ex['ss'] = ex['ss'] != true);
                      _save();
                    },
                    icon: const Icon(Icons.link, size: 18),
                    label: Text(ex['ss'] == true ? 'إلغاء السوبر سيت' : 'سوبر سيت مع التالي')),
              if (ex['temp'] == true)
                TextButton.icon(
                    onPressed: () {
                      setState(() {
                        exs.removeAt(cur);
                        l['cur'] = cur > 0 ? cur - 1 : 0;
                      });
                      _save();
                    },
                    icon: const Icon(Icons.delete_outline, size: 18),
                    label: const Text('حذف التمرين المؤقت'))
            ])
          ])),
          _restBar(c, l),
          // تنقل بإبهام واحد
          SafeArea(
              top: false,
              child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                  child: Row(children: [
                    Expanded(
                        child: btn(c, 'السابق', cur == 0 ? () {} : () => setState(() {
                              l['cur'] = cur - 1;
                              _save();
                            }), ghost: true, i: Icons.chevron_right)),
                    const SizedBox(width: 8),
                    Expanded(
                        flex: 2,
                        child: cur + 1 < exs.length
                            ? btn(c, 'التمرين التالي', () => setState(() {
                                  l['cur'] = cur + 1;
                                  _save();
                                }), i: Icons.chevron_left)
                            : btn(c, 'إنهاء التمرين', () => _finish(exs), i: Icons.flag))
                  ])))
        ]));
  }

  Widget _tag(BuildContext c, String t, {Color? col}) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: (col ?? kAc).withOpacity(.14), borderRadius: BorderRadius.circular(10)),
      child: Text(t, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: col ?? c.ac)));

  void _restPicker(Map ex) {
    showModalBottomSheet(
        context: context,
        backgroundColor: context.bg,
        builder: (ctx) => SafeArea(
            child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('راحة ${ex['n']}', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: ctx.tx)),
                  gap(10),
                  chipsWrap([
                    for (final s in const [0, 30, 45, 60, 90, 120, 150, 180, 240])
                      pill(ctx, s == 0 ? 'بدون' : '${s}ث', num0(ex['rest']).toInt() == s, () {
                        setState(() => ex['rest'] = s);
                        _save();
                        Navigator.pop(ctx);
                      })
                  ])
                ]))));
  }

  Widget _restBar(BuildContext c, Map l) {
    final r = l['rest'];
    if (r is! Map) return const SizedBox.shrink();
    final paused = r['end'] == null;
    final left = paused ? num0(r['left']).toInt() : ((num0(r['end']) - DateTime.now().millisecondsSinceEpoch) / 1000).ceil();
    final total = num0(r['total']).toInt().clamp(1, 3600).toInt();
    final over = !paused && left <= 0;
    final col = over ? kGood : kAc;
    return Container(
        margin: const EdgeInsets.fromLTRB(12, 4, 12, 4),
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        decoration: BoxDecoration(color: c.c1, borderRadius: BorderRadius.circular(14), border: Border.all(color: col)),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            Text(over ? 'خلصت الراحة ✓' : _mmss(left < 0 ? 0 : left), style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: col)),
            if (paused) Text('  (متوقف)', style: TextStyle(color: c.mu)),
            const Spacer(),
            IconButton(onPressed: () => _restAdd(-15), icon: const Icon(Icons.remove_circle_outline)),
            IconButton(onPressed: paused ? _restResume : _restPause, icon: Icon(paused ? Icons.play_circle_fill : Icons.pause_circle_filled, size: 34, color: col)),
            IconButton(onPressed: () => _restAdd(15), icon: const Icon(Icons.add_circle_outline)),
            IconButton(onPressed: _restSkip, icon: Icon(Icons.skip_next, color: c.mu))
          ]),
          LinearProgressIndicator(value: over ? 1 : (1 - (left / total)).clamp(0.0, 1.0).toDouble(), minHeight: 5, backgroundColor: c.c2, color: col)
        ]));
  }

  Widget _stepBtn(BuildContext c, IconData i, VoidCallback f) => GestureDetector(
      onTap: f,
      behavior: HitTestBehavior.opaque,
      child: SizedBox(width: 30, height: 44, child: Icon(i, size: 18, color: c.mu)));

  Widget _setRow(BuildContext c, List<Map> exs, int ei, Map s, int si, int badgeN, bool isCur, List<Map> last) {
    final done = s['done'] == true, skip = s['skip'] == true;
    final ty = '${s['ty']}';
    final ex = exs[ei];
    final hintR = '${ex['reps']}'.split(RegExp(r'[-–]')).first.trim();
    final badgeCol = ty == 'w' ? kWarn : (ty == 'd' ? kBad : kAc);
    return Opacity(
        opacity: skip ? .45 : 1,
        child: Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            decoration: BoxDecoration(
                color: done ? kGood.withOpacity(.10) : c.c1,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: done ? kGood.withOpacity(.6) : (isCur ? kAc : c.ln), width: isCur && !done ? 1.6 : 1)),
            child: Row(children: [
              GestureDetector(
                  onTap: () => _setMenu(exs, ei, si),
                  child: Container(
                      width: 34,
                      height: 34,
                      margin: const EdgeInsets.only(left: 6),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: badgeCol.withOpacity(.16), shape: BoxShape.circle),
                      child: Text(ty == 'w' ? 'W' : (ty == 'd' ? 'D$badgeN' : '$badgeN'), style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: badgeCol)))),
              Expanded(
                  flex: 5,
                  child: Row(children: [
                    _stepBtn(c, Icons.remove, () {
                      setState(() {
                        s['w'] = ((num0(s['w']) - 2.5).clamp(0, 1000)).toDouble();
                        s['rev'] = num0(s['rev']).toInt() + 1;
                      });
                      _save();
                    }),
                    Expanded(
                        child: TextFormField(
                            key: ValueKey('w${s['k']}_${s['rev']}'),
                            initialValue: fmtW(s['w']),
                            textAlign: TextAlign.center,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            style: TextStyle(color: c.tx, fontSize: 19, fontWeight: FontWeight.w800),
                            onChanged: (v) {
                              s['w'] = toNum(v);
                              _save();
                            },
                            decoration: InputDecoration(hintText: '0', hintStyle: TextStyle(color: c.mu), isDense: true, border: InputBorder.none))),
                    _stepBtn(c, Icons.add, () {
                      setState(() {
                        s['w'] = (num0(s['w']) + 2.5).clamp(0, 1000).toDouble();
                        s['rev'] = num0(s['rev']).toInt() + 1;
                      });
                      _save();
                    })
                  ])),
              Expanded(
                  flex: 4,
                  child: Row(children: [
                    _stepBtn(c, Icons.remove, () {
                      setState(() {
                        s['r'] = ((s['r'] == null ? 1 : num0(s['r']).toInt()) - 1).clamp(0, 200);
                        s['rev'] = num0(s['rev']).toInt() + 1;
                      });
                      _save();
                    }),
                    Expanded(
                        child: TextFormField(
                            key: ValueKey('r${s['k']}_${s['rev']}'),
                            initialValue: s['r'] == null ? '' : '${num0(s['r']).toInt()}',
                            textAlign: TextAlign.center,
                            keyboardType: TextInputType.number,
                            style: TextStyle(color: c.tx, fontSize: 19, fontWeight: FontWeight.w800),
                            onChanged: (v) {
                              final n = toNum(v);
                              s['r'] = n?.round();
                              _save();
                            },
                            decoration: InputDecoration(hintText: hintR.isEmpty ? '0' : hintR, hintStyle: TextStyle(color: c.mu), isDense: true, border: InputBorder.none))),
                    _stepBtn(c, Icons.add, () {
                      setState(() {
                        s['r'] = ((s['r'] == null ? 0 : num0(s['r']).toInt()) + 1).clamp(0, 200);
                        s['rev'] = num0(s['rev']).toInt() + 1;
                      });
                      _save();
                    })
                  ])),
              GestureDetector(
                  onTap: () => _toggle(exs, ei, si),
                  child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      width: 52,
                      height: 46,
                      margin: const EdgeInsets.only(right: 4),
                      decoration: BoxDecoration(color: done ? kGood : Colors.transparent, borderRadius: BorderRadius.circular(14), border: Border.all(color: done ? kGood : c.mu, width: 2)),
                      child: Icon(skip ? Icons.skip_next : Icons.check, color: done ? Colors.white : (skip ? c.mu : c.mu), size: 26)))
            ])));
  }
}

// ───────────────────────── ملخص نهاية الجلسة ─────────────────────────
Map? _prevOf(Map s) {
  Map? prev;
  for (final x in sessions) {
    if (x['id'] == s['id'] || x['did'] != s['did'] || num0(x['start']) >= num0(s['start'])) continue;
    if (prev == null || num0(x['start']) > num0(prev['start'])) prev = x as Map;
  }
  return prev;
}

class FinishPage extends StatelessWidget {
  final Map s;
  const FinishPage(this.s, {super.key});

  Map<String, dynamic>? _best(Map ex) {
    Map? b;
    for (final x in (ex['sets'] as List)) {
      if (x['done'] != true || x['ty'] == 'w') continue;
      if (b == null || e1rm(num0(x['w']), num0(x['r'])) > e1rm(num0(b['w']), num0(b['r']))) b = x as Map;
    }
    return b == null ? null : Map<String, dynamic>.from(b);
  }

  @override
  Widget build(BuildContext c) {
    final st = sessionStats(s);
    final Map? prev = _prevOf(s);
    final pst = prev == null ? null : sessionStats(prev);
    final skipped = (st['skipped'] as List).cast<String>();
    final vol = (st['vol'] as double);
    return Scaffold(
        appBar: AppBar(title: const Text('ملخص التمرين'), automaticallyImplyLeading: false),
        body: ListView(padding: const EdgeInsets.all(14), children: [
          Text('${s['dname']} — ${s['pname']}', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: c.tx)),
          gap(10),
          Row(children: [
            Expanded(child: statBox(c, '${st['ex']}', 'تمارين')),
            const SizedBox(width: 6),
            Expanded(child: statBox(c, '${st['sets']}', 'مجموعات')),
            const SizedBox(width: 6),
            Expanded(child: statBox(c, '${st['reps']}', 'تكرارات'))
          ]),
          gap(8),
          Row(children: [
            Expanded(child: statBox(c, '${vol.round()}', 'Volume Load (كجم)')),
            const SizedBox(width: 6),
            Expanded(child: statBox(c, fmtDur(st['dur'] as int), 'المدة'))
          ]),
          if ((st['warm'] as int) > 0) Padding(padding: const EdgeInsets.only(top: 6), child: Text('${st['warm']} مجموعة إحماء مش محسوبة في الحجم.', style: TextStyle(color: c.mu, fontSize: 12.5))),
          Text('Volume Load = مجموع (الوزن × التكرارات) للمجموعات المنفذة فقط.', style: TextStyle(color: c.mu, fontSize: 11.5)),
          if (skipped.isNotEmpty) ...[
            h2(c, 'ما اتنفذش'),
            Text(skipped.join('، '), style: TextStyle(color: c.mu, height: 1.6))
          ],
          if (pst != null) ...[
            h2(c, 'مقارنة بآخر مرة (${prev?['date']})'),
            () {
              final pv = (pst['vol'] as double);
              final diff = pv <= 0 ? null : ((vol - pv) / pv * 100);
              return Text('الحجم: ${vol.round()} مقابل ${pv.round()} كجم${diff == null ? '' : ' (${diff >= 0 ? '▲' : '▼'} ${diff.abs().toStringAsFixed(0)}%)'}\nالمجموعات: ${st['sets']} مقابل ${pst['sets']}', style: TextStyle(color: c.tx, height: 1.7));
            }()
          ],
          h2(c, 'أداء كل تمرين'),
          for (final ex in (s['ex'] as List))
            Builder(builder: (_) {
              final b = _best(ex as Map);
              if (b == null) return const SizedBox.shrink();
              Map<String, dynamic>? pb;
              if (prev != null) {
                for (final pe in (prev['ex'] as List)) {
                  if (pe['n'] == ex['n']) pb = _best(pe as Map);
                }
              }
              // أفضل أداء مقدّر قبل الجلسة دي (من كل السجل)
              double before = 0;
              for (final x in store.sets) {
                if (x['ex'] == ex['n'] && x['sid'] != s['id']) {
                  final e = e1rm(num0(x['w']), num0(x['r']));
                  if (e > before) before = e;
                }
              }
              final now = e1rm(num0(b['w']), num0(b['r']));
              final pr = before > 0 && now > before * 1.001;
              return card(
                  c,
                  Row(children: [
                    Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${ex['n']}', style: TextStyle(fontWeight: FontWeight.w800, color: c.tx)),
                      Text('أفضل مجموعة: ${fmtW(b['w'])} × ${num0(b['r']).toInt()}${pb == null ? '' : '   (قبلها: ${fmtW(pb['w'])} × ${num0(pb['r']).toInt()})'}', style: TextStyle(color: c.mu, fontSize: 12.5)),
                      if (pr) Text('🏆 أفضل أداء مقدّر جديد (تقدير 1RM، مش قياس مباشر)', style: const TextStyle(color: kWarn, fontSize: 12, fontWeight: FontWeight.w700))
                    ]))
                  ]));
            }),
          gap(10),
          btn(c, 'تم', () => Navigator.popUntil(c, (r) => r.isFirst), i: Icons.check),
          gap(8),
          btn(c, 'سجل الجلسات', () => Navigator.push(c, MaterialPageRoute(builder: (_) => const SessionsPage())), ghost: true, i: Icons.history),
          gap(30)
        ]));
  }
}
