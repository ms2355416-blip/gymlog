import 'package:flutter/material.dart';
import 'data.dart';
import 'live.dart' show fmtW, lastSets, newSet;
import 'store.dart';
import 'ui.dart';

// ───────── "الجهاز مشغول" وتظبيط الجلسة على يومك ─────────
// كل التعديلات على الجلسة المفتوحة بس، واللي اتنفذ من المجموعات ما بيتلمسش.

bool _open(Map s) => s['done'] != true && s['skip'] != true;
List<Map> _sets(Map e) => (e['sets'] as List).cast<Map>();
double _round(double w) => w >= 20 ? (w / 2.5).round() * 2.5 : w.round().toDouble();

/// بدائل بنفس العضلة ونفس نوع الحركة، والأولوية لمعدة مختلفة.
List<Ex> busyAlternatives(Ex cur, Set<String> used) {
  final l = EXS.where((e) => e.pri == cur.pri && e.pt == cur.pt && e.n != cur.n && !used.contains(e.n)).toList();
  int score(Ex e) => (e.eq == cur.eq ? 100 : 0) + (e.lv - cur.lv).abs() * 10;
  l.sort((a, b) {
    final d = score(a).compareTo(score(b));
    return d != 0 ? d : a.id.compareTo(b.id);
  });
  return l;
}

/// يبدّل التمرين. لو فيه مجموعات اتنفذت بتفضل باسم التمرين القديم. يرجّع مكان البديل.
int swapExercise(List<Map> exs, int ei, String name, List<Map> last, {double factor = 1}) {
  final old = exs[ei];
  final sets = _sets(old);
  final done = sets.where((s) => s['done'] == true).toList();
  final rest = sets.where((s) => s['done'] != true).toList();
  final count = rest.isEmpty ? 1 : rest.length;
  final fresh = <Map>[];
  for (var i = 0; i < count; i++) {
    final ns = newSet(last, done.length + i, ty: rest.isEmpty ? 'n' : '${rest[i]['ty']}');
    if (factor != 1 && ns['w'] != null) {
      ns['w0'] = ns['w'];
      ns['w'] = _round(num0(ns['w']) * factor);
    }
    fresh.add(ns);
  }
  final e = <String, dynamic>{...old.cast<String, dynamic>(), 'n': name, 'orig': old['orig'] ?? old['n'], 'sets': fresh, 'skipped': false, 'note': ''};
  e.remove('adapt');
  if (done.isEmpty) {
    exs[ei] = e;
    return ei;
  }
  old['sets'] = done;
  old['ss'] = false;
  exs.insert(ei + 1, e);
  return ei + 1;
}

/// يأخر التمرين لآخر الجلسة (ويفك السوبر سيت المرتبط بيه).
void moveToEnd(List<Map> exs, int ei) {
  if (ei > 0) exs[ei - 1]['ss'] = false;
  final e = exs.removeAt(ei);
  e['ss'] = false;
  exs.add(e);
}

/// وقت تقريبي للمتبقي: 45 ثانية للمجموعة + الراحة + دقيقة تجهيز لكل تمرين.
int remainingSeconds(List<Map> exs) {
  var t = 0;
  for (final e in exs) {
    if (e['skipped'] == true) continue;
    final n = _sets(e).where(_open).length;
    if (n > 0) t += 60 + n * (45 + num0(e['rest']).toInt());
  }
  return t;
}

void _skipSet(Map s) {
  s['skip'] = true;
  s['adapt'] = true;
}

/// يقلل مجموعات الآخر الأول، وبعدين يشيل تمارين من الآخر. أول تمرين متبقي بيفضل.
void fitTime(List<Map> exs, int minutes) {
  final limit = minutes * 60;
  final pending = exs.where((e) => e['skipped'] != true && _sets(e).any(_open)).toList();
  for (var from = 2; from >= 0; from -= 2) {
    for (var i = pending.length - 1; i >= from; i--) {
      var open = _sets(pending[i]).where(_open).toList();
      while (open.length > 2 && remainingSeconds(exs) > limit) {
        _skipSet(open.removeLast());
      }
    }
  }
  for (var i = pending.length - 1; i > 0 && remainingSeconds(exs) > limit; i--) {
    _sets(pending[i]).where(_open).toList().forEach(_skipSet);
    if (!_sets(pending[i]).any((s) => s['done'] == true)) {
      pending[i]['skipped'] = true;
      pending[i]['adapt'] = true;
    }
  }
}

/// رجوع بعد انقطاع: وزن أقل، ومجموعة أقل في التمارين اللي فيها 3 أو أكتر. تكراره مش بيراكم التخفيض.
void comeback(List<Map> exs, double factor) {
  for (final e in exs) {
    for (final s in _sets(e)) {
      if (s['done'] == true || s['w'] == null) continue;
      s['w0'] ??= s['w'];
      s['w'] = _round(num0(s['w0']) * factor);
      s['rev'] = num0(s['rev']).toInt() + 1;
    }
    final open = _sets(e).where((s) => _open(s) && s['ty'] != 'w').toList();
    if (e['cb'] != true && open.length >= 3) _skipSet(open.last);
    e['cb'] = true;
  }
}

const Map<String, String> kPainAreas = {'lowerback': 'أسفل الظهر', 'knee': 'الركبة', 'shoulder': 'الكتف', 'elbow': 'الكوع', 'wrist': 'الرسغ', 'neck': 'الرقبة'};

const _painPt = {
  'lowerback': {'hinge', 'hyper', 'swing', 'clean', 'fold', 'carry', 'row', 'squat', 'climber'},
  'knee': {'squat', 'lunge', 'legext', 'run', 'jack', 'climber', 'declinesq', 'kneeiso', 'clean'},
  'shoulder': {'ohp', 'press', 'fly', 'pushup', 'lat', 'front', 'tri', 'triover', 'pull', 'clean', 'swing', 'hang'},
  'elbow': {'press', 'ohp', 'pushup', 'pull', 'row', 'tri', 'triover', 'curl', 'kick'},
  'wrist': {'pushup', 'curl', 'wrist', 'forerot', 'press', 'clean', 'plank', 'climber', 'carry'},
  'neck': {'neck', 'ohp', 'crunch', 'clean'},
};
const _painPri = {
  'lowerback': {'lowerback'},
  'knee': {'quads'},
  'shoulder': {'shoulders', 'chest'},
  'elbow': {'biceps', 'triceps'},
  'wrist': {'forearms'},
  'neck': {'neck'},
};

bool stressesArea(Ex e, String area) => _painPt[area]!.contains(e.pt) || _painPri[area]!.contains(e.pri);

/// يتخطى المجموعات المتبقية للحركات اللي بتحمّل على المكان. يرجّع أسماء التمارين.
List<String> avoidArea(List<Map> exs, String area) {
  final out = <String>[];
  for (final e in exs) {
    final x = BY['${e['n']}'];
    if (x == null || e['skipped'] == true || !stressesArea(x, area) || !_sets(e).any(_open)) continue;
    out.add(x.n);
    _sets(e).where(_open).toList().forEach(_skipSet);
    if (!_sets(e).any((s) => s['done'] == true)) {
      e['skipped'] = true;
      e['adapt'] = true;
    }
  }
  return out;
}

void restorePlan(List<Map> exs) {
  for (final e in exs) {
    if (e['adapt'] == true) e['skipped'] = false;
    e.remove('adapt');
    e.remove('cb');
    for (final s in _sets(e)) {
      if (s['done'] == true) continue;
      if (s['adapt'] == true) s['skip'] = false;
      s.remove('adapt');
      if (s['w0'] != null) {
        s['w'] = s.remove('w0');
        s['rev'] = num0(s['rev']).toInt() + 1;
      }
    }
  }
}

Widget _title(BuildContext c, String t) => Padding(padding: const EdgeInsets.only(top: 14, bottom: 8), child: Text(t, style: TextStyle(fontWeight: FontWeight.w800, color: c.tx)));

/// يرجّع اسم البديل، أو 'end' للتأخير، أو 'all' لكل البدائل.
Future<String?> showBusySheet(BuildContext c, Ex cur, Set<String> used, bool canPostpone) {
  final alts = busyAlternatives(cur, used).take(3).toList();
  return showModalBottomSheet<String>(
      context: c,
      isScrollControlled: true,
      backgroundColor: c.bg,
      builder: (ctx) => SafeArea(
              child: SingleChildScrollView(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
            Padding(padding: const EdgeInsets.all(16), child: Text('الجهاز مشغول؟ اختار بديل لـ ${cur.n}', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: ctx.tx))),
            if (alts.isEmpty) Padding(padding: const EdgeInsets.all(12), child: Text('مفيش بديل بنفس نوع الحركة.', style: TextStyle(color: ctx.mu))),
            for (final a in alts)
              Builder(builder: (_) {
                final last = lastSets(a.n);
                return ListTile(
                    title: Text(a.n, style: TextStyle(fontWeight: FontWeight.w700, color: ctx.tx)),
                    subtitle: Text('${eqName[a.eq] ?? a.eq} • ${last.isEmpty ? 'ما سجلتوش قبل كده' : 'آخر مرة ${fmtW(last.last['w'])} كجم × ${num0(last.last['r']).toInt()}'}', style: TextStyle(color: ctx.mu, fontSize: 12.5)),
                    onTap: () => Navigator.pop(ctx, a.n));
              }),
            if (canPostpone) ListTile(leading: const Icon(Icons.low_priority), title: const Text('أأخره لآخر الجلسة'), onTap: () => Navigator.pop(ctx, 'end')),
            ListTile(leading: const Icon(Icons.list), title: const Text('كل البدائل'), onTap: () => Navigator.pop(ctx, 'all')),
          ]))));
}

/// يرجّع رسالة باللي اتعمل، أو null لو المستخدم قفل.
Future<String?> showAdaptSheet(BuildContext c, Map live) async {
  final exs = (live['ex'] as List).cast<Map>();
  final pick = await showModalBottomSheet<String>(
      context: c,
      isScrollControlled: true,
      backgroundColor: c.bg,
      builder: (ctx) => SafeArea(
          child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('ظبّط التمرين على يومك', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: ctx.tx)),
                _title(ctx, 'معايا وقت قد إيه؟ (المتبقي حوالي ${(remainingSeconds(exs) / 60).ceil()} دقيقة)'),
                chipsWrap([for (final m in const [20, 30, 45]) pill(ctx, '$m دقيقة', false, () => Navigator.pop(ctx, 't$m'))]),
                _title(ctx, 'راجع بعد انقطاع؟'),
                chipsWrap([pill(ctx, 'حوالي أسبوعين', false, () => Navigator.pop(ctx, 'c90')), pill(ctx, 'شهر أو أكتر', false, () => Navigator.pop(ctx, 'c80'))]),
                _title(ctx, 'حاسس بوجع في'),
                chipsWrap([for (final a in kPainAreas.entries) pill(ctx, a.value, false, () => Navigator.pop(ctx, 'p${a.key}'))]),
                gap(16),
                btn(ctx, 'رجّع الخطة الأصلية', () => Navigator.pop(ctx, 'undo'), ghost: true, i: Icons.undo),
              ]))));
  if (pick == null) return null;
  if (pick == 'undo') {
    restorePlan(exs);
    live.remove('cbf');
    return 'رجّعنا الخطة الأصلية';
  }
  final v = pick.substring(1);
  if (pick.startsWith('t')) {
    fitTime(exs, int.parse(v));
    final m = (remainingSeconds(exs) / 60).ceil();
    return m > int.parse(v) ? 'قصّرنا على قد ما ينفع، المتبقي حوالي $m دقيقة' : 'المتبقي دلوقتي حوالي $m دقيقة';
  }
  if (pick.startsWith('c')) {
    final f = int.parse(v) / 100;
    comeback(exs, f);
    live['cbf'] = f;
    return 'قللنا الأوزان ${100 - int.parse(v)}% وعدد المجموعات. ابدأ بهدوء';
  }
  final out = avoidArea(exs, v);
  if (c.mounted) {
    await showDialog<void>(
        context: c,
        builder: (d) => AlertDialog(
                title: Text('وجع في ${kPainAreas[v]}'),
                content: Text('${out.isEmpty ? 'مفيش تمارين متبقية اتشالت.' : 'اتخطينا: ${out.join('، ')}.'}\n\nده مش تشخيص، والتمارين الباقية مش مضمون إنها آمنة: أي حركة توجعك وقّفها. لو الوجع شديد أو فيه ورم أو تنميل أو مستمر، اكشف عند دكتور.'),
                actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('تمام'))]));
  }
  return '';
}
