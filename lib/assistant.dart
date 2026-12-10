import 'package:flutter/material.dart';
import 'data.dart';
import 'foodsearch.dart';
import 'store.dart';
import 'strength.dart';
import 'ui.dart';
import 'work.dart' show showEx;

/// Gym Assistant: مساعد محلي يعتمد على بياناتك المسجلة في التطبيق وقاعدة التمارين والأطعمة.
/// لا يستخدم ذكاءً اصطناعيًا خارجيًا، ولا يخمّن أرقامًا غير موجودة.

class _Act {
  final String label;
  final VoidCallback f;
  _Act(this.label, this.f);
}

class _Msg {
  final bool me;
  final String t;
  final List<_Act> acts;
  _Msg(this.me, this.t, [this.acts = const []]);
}

String _s(String w) => (w.length > 3 && w.startsWith('ال')) ? w.substring(2) : w;

const _stop = {
  'كام', 'سعرات', 'سعره', 'حراريه', 'بروتين', 'كارب', 'دهون', 'في', 'فيه', 'ايه', 'هل', 'بديل', 'بدائل', 'بدل', 'اكل', 'طعام', 'قيم', 'غذائيه', 'معلومات', 'عن', 'من', 'ال', '100', 'جرام', 'جم', 'حصه', 'لو', 'عايز', 'عاوز', 'اكتر', 'احسن', 'وجبه', 'انا', 'ممكن', 'هو', 'هي', 'ده', 'دي', 'ايش', 'اقل', 'اعلي', 'لكل', 'غذايه', 'اشرح', 'لي', 'سمحت'
};

const _painW = ['الم', 'وجع', 'اصابه', 'مصاب', 'دوخه', 'دوار', 'اغماء', 'ضيق نفس', 'خفقان', 'تنميل', 'كسر', 'شد عضلي', 'تمزق', 'التهاب'];
const _suppW = ['مكمل', 'مكملات', 'كرياتين', 'جرعه', 'جرعات', 'دواء', 'ادويه', 'ستيرويد', 'ستيرويدات', 'هرمون', 'هرمونات', 'حقن', 'حرق دهون', 'حارق'];
const _extremeW = ['تجويع', 'اجوع', 'صيام يومين', 'اخسس بسرعه', 'انزل بسرعه', 'نقص وزن سريع', 'تنشيف سريع', 'اخس بسرعه'];
const _medW = ['سكري', 'ضغط الدم', 'امراض الكلي', 'الكلي', 'مريض', 'علاج', 'حامل', 'رضاعه', 'سرطان'];

class AssistantPage extends StatefulWidget {
  const AssistantPage({super.key});
  @override
  State<AssistantPage> createState() => _AP();
}

class _AP extends State<AssistantPage> {
  final inp = TextEditingController(), sc = ScrollController();
  final msgs = <_Msg>[
    _Msg(false, 'أهلًا! أنا Gym Assistant. بجاوب من بياناتك المسجلة في التطبيق: التمارين والأكل والوزن.\n\nأنا مساعد داخل التطبيق، مش طبيب ولا أخصائي تغذية. جرّب أي سؤال من الاقتراحات تحت.')
  ];

  static const _sugs = ['لخّص تقدمي', 'أكلي النهاردة', 'اشرح بنش برس بار', 'بدائل الأرز', 'مصادر بروتين اقتصادية', 'بديل سكوات بدون جهاز'];

  @override
  void dispose() {
    inp.dispose();
    sc.dispose();
    super.dispose();
  }

  void send(String q) {
    final t = q.trim();
    if (t.isEmpty) return;
    inp.clear();
    final acts = <_Act>[];
    String r;
    try {
      r = _answer(t, acts);
    } catch (_) {
      r = 'حصلت مشكلة وأنا بحلل سؤالك. جرّب تصيغه بشكل تاني.';
    }
    setState(() {
      msgs.add(_Msg(true, t));
      msgs.add(_Msg(false, r, acts));
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (sc.hasClients) sc.animateTo(sc.position.maxScrollExtent, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    });
  }

  // ---------- أدوات التحليل ----------
  bool _has(String n, List<String> ws) {
    final toks = n.split(' ').where((w) => w.isNotEmpty).toList();
    final a = ' ${toks.join(' ')} ', b = ' ${toks.map(_s).join(' ')} ';
    return ws.any((w) {
      final p = ' ${normAr(w)} ';
      return a.contains(p) || b.contains(p);
    });
  }

  static List<List<String>>? _exIdx;
  Ex? _findEx(String n) {
    _exIdx ??= [for (final e in EXS) [normAr(e.n), normAr(e.en)]];
    final qt = n.split(' ').map(_s).where((w) => w.length >= 2).toSet();
    Ex? best;
    var bs = 0.0;
    for (var i = 0; i < EXS.length; i++) {
      final en = _exIdx![i][0], el = _exIdx![i][1];
      var sc = 0.0;
      if (en.length >= 3 && n.contains(en)) {
        sc = 10 + en.length / 10;
      } else if (el.length >= 4 && n.contains(el)) {
        sc = 10 + el.length / 10;
      } else {
        final tk = en.split(' ').map(_s).where((w) => w.length >= 2).toList();
        if (tk.isEmpty) continue;
        final hit = tk.where(qt.contains).length;
        if (hit == 0 || hit / tk.length < .6) continue;
        sc = hit / tk.length * 5;
      }
      if (sc > bs) {
        bs = sc;
        best = EXS[i];
      }
    }
    return best;
  }

  Map<String, dynamic>? _findFood(String n) {
    final rest = n.split(' ').map(_s).where((w) => w.isNotEmpty && !_stop.contains(w)).join(' ');
    if (rest.length < 2) return null;
    final r = searchFoods(rest, limit: 1);
    return r.isEmpty ? null : r.first;
  }

  String _f1(num v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

  String _foodLine(Map<String, dynamic> f) =>
      '• ${f['n']}: ${_f1(num0(f['k']))} kcal • بروتين ${_f1(num0(f['p']))} • كارب ${_f1(num0(f['c']))} • دهون ${_f1(num0(f['f']))} (لكل 100 جم)';

  // ---------- الإجابات ----------
  String _answer(String raw, List<_Act> acts) {
    final n = normAr(raw);
    if (_has(n, _painW)) {
      return 'لو عندك ألم مستمر أو حاد، أو دوخة، أو ضيق نفس، أو أي أعراض غير طبيعية، وقّف التمرين دلوقتي واستشر طبيب. ما أقدرش أشخّص حالتك ولا أنصح بالتمرين مع الألم.\n\nلو الأعراض شديدة (ألم في الصدر، إغماء، صعوبة تنفس) اتصل بالإسعاف فورًا.';
    }
    if (_has(n, _extremeW)) {
      return 'التقدم الصحي بيكون تدريجيًا. أنا ما بقترحش تجويع أو نزول وزن سريع. العجز الكبير في السعرات بيضر العضلات والطاقة، وخصوصًا لو سنك تحت 18.\n\nلو هدفك تقليل الدهون، عجز بسيط (مثلًا 250 سعرة) مع بروتين كافي وتمرين منتظم أأمن، ويُفضّل استشارة مختص تغذية.';
    }
    if (_has(n, _suppW)) {
      return 'ما بقدمش توصيات مكملات أو جرعات أو أدوية. استشر طبيبًا أو صيدليًا قبل أي مكمل، خصوصًا لو عندك حالة صحية أو سنك تحت 18.\n\nأقدر أساعدك في مصادر الأكل الطبيعية للبروتين والعناصر الغذائية.';
    }
    if (_has(n, _medW)) {
      return 'ما أقدرش أقدم خطة غذائية علاجية أو نصائح لحالة طبية. الأفضل تتابع مع طبيبك أو أخصائي تغذية معتمد.\n\nلو حابب، أقدر أوضحلك القيم الغذائية لأي طعام من قاعدة التطبيق.';
    }
    if (_has(n, ['لخص', 'ملخص', 'تقدمي', 'تقدم', 'اسبوعي', 'احصائياتي', 'ادائي', 'حالتي'])) return _summary(acts);
    if (_has(n, ['اكلي', 'سعراتي', 'ماكروز', 'وجباتي', 'فسر']) && !_has(n, ['بديل', 'بدائل'])) return _today();
    if (_has(n, ['عالي البروتين', 'مصادر البروتين', 'مصادر بروتين', 'بروتين رخيص', 'اقتصادي', 'اقتصاديه', 'ارخص', 'رخيص', 'توفير'])) return _protein();

    final ex = _findEx(n);
    final alt = _has(n, ['بديل', 'بدائل', 'بدل', 'مفيش', 'مافيش', 'بدون', 'من غير', 'مش متاح', 'مش موجود']);
    if (ex != null && alt) return _exAlts(n, ex, acts);
    if (ex != null) return _exInfo(ex, acts);

    final food = _findFood(n);
    if (food != null && alt) return _foodAlts(n, food);
    if (food != null) {
      final have = ['k', 'p', 'c', 'f', 'fi', 'su'].where((k) => food[k] is num).length;
      return '${food['n']} (المصدر: ${food['src'] ?? food['cat']}):\n${_foodLine(food)}\n\nاكتمال البيانات: $have من 6. القيم تقريبية وبتختلف حسب الماركة وطريقة الطبخ.';
    }

    // معدات
    for (final e in eqName.entries) {
      if (e.key == 'none') continue;
      if (_has(n, [e.value])) {
        final l = EXS.where((x) => x.eq == e.key && x.cat.isEmpty).take(6).toList();
        if (l.isEmpty) continue;
        for (final x in l.take(4)) {
          acts.add(_Act(x.n, () => showEx(context, x)));
        }
        return 'تمارين بـ«${e.value}»:\n${l.map((x) => '• ${x.n} (${gName[x.pri]})').join('\n')}\n\nنصيحة عامة لأي جهاز: ابدأ بوزن خفيف، اضبط المقعد والمقابض على جسمك، وتحرك ببطء وتحكم. لو الحركة مش واضحة اسأل مدرب الجيم.';
      }
    }
    if (_has(n, ['بدائل', 'بديل']) && acts.isEmpty) return 'قولّي بديل لأي تمرين أو أكل؟ مثال: «بديل سكوات بدون جهاز» أو «بدائل الأرز».';
    return 'مش متأكد فهمت قصدك. أقدر:\n• أشرح أي تمرين (مثال: اشرح سكوات بار)\n• أقترح بدائل تمرين لو المعدات مش متاحة\n• أديك القيم الغذائية وبدائل أكل\n• ألخّص تقدمك الأسبوعي من بياناتك\n• أفسّر أكلك النهاردة\n• أرشحلك مصادر بروتين';
  }

  String _exInfo(Ex e, List<_Act> acts) {
    final d = PT[e.pt];
    final st = exStat(e.n);
    acts.add(_Act('فتح التفاصيل', () => showEx(context, e)));
    acts.add(_Act('سجّل الآن', () {
      store.curEx = e.n;
      store.touch();
      Navigator.pop(context);
      store.go(0);
    }));
    final b = StringBuffer('${e.n} (${e.en})\n');
    b.writeln('العضلة الأساسية: ${gName[e.pri]}');
    if (e.sec.isNotEmpty) b.writeln('المساعدة: ${e.sec.map((x) => gName[x]).join('، ')}');
    b.writeln('المعدات: ${eqName[e.eq] ?? ''} • المستوى: ${lvName[e.lv]}');
    if (d != null) {
      b.writeln('\nطريقة الأداء:');
      for (var i = 0; i < d.steps.length; i++) {
        b.writeln('${i + 1}. ${d.steps[i]}');
      }
      b.writeln('\nأخطاء شائعة:');
      for (final m in d.mist) {
        b.writeln('• $m');
      }
    }
    if (st.any) b.write('\n${st.lastTxt}\n${st.bestTxt}');
    return b.toString().trim();
  }

  String _exAlts(String n, Ex e, List<_Act> acts) {
    final home = _has(n, ['منزل', 'بيت', 'البيت', 'بدون جهاز', 'بدون اجهزه', 'بدون معدات', 'من غير جهاز', 'من غير معدات']);
    var c = EXS.where((x) => x.id != e.id && x.pri == e.pri && x.cat == e.cat).toList();
    if (home) {
      c = c.where((x) => homeEq.contains(x.eq)).toList();
    } else {
      c = c.where((x) => x.eq != e.eq).toList();
    }
    c.sort((a, b) => (a.lv - e.lv).abs().compareTo((b.lv - e.lv).abs()));
    final r = c.take(5).toList();
    if (r.isEmpty) return 'ملقتش بدائل مناسبة لـ${e.n} بالشروط دي. جرّب تسألني من غير تحديد معدات.';
    for (final x in r.take(4)) {
      acts.add(_Act(x.n, () => showEx(context, x)));
    }
    return 'بدائل ${e.n} (${gName[e.pri]})${home ? ' للتمرين في البيت' : ''}:\n${r.map((x) {
      final st = exStat(x.n);
      return '• ${x.n} (${eqName[x.eq]}, ${lvName[x.lv]})${st.any ? ' — ${st.lastTxt}' : ''}';
    }).join('\n')}';
  }

  String _foodAlts(String n, Map<String, dynamic> b) {
    final kb = num0(b['k']), pb = num0(b['p']);
    var c = FOODS.where((f) => f['cat'] == b['cat'] && f['n'] != b['n']).toList();
    if (_has(n, ['اقل سعرات', 'خفيف', 'اخف'])) c = c.where((f) => num0(f['k']) < kb).toList();
    if (_has(n, ['اكتر بروتين', 'بروتين اعلي', 'بروتين اكتر'])) c = c.where((f) => num0(f['p']) > pb).toList();
    double dist(Map f) => (num0(f['k']) - kb).abs() / (kb + 50) + (num0(f['p']) - pb).abs() / (pb + 5);
    c.sort((x, y) => dist(x).compareTo(dist(y)));
    final r = c.take(5).toList();
    if (r.isEmpty) return 'ملقتش بدائل مناسبة لـ${b['n']} في نفس التصنيف.';
    return 'بدائل قريبة من ${b['n']} (نفس التصنيف: ${b['cat']}):\n${r.map((f) => _foodLine(f)).join('\n')}\n\nالمقارنة على أساس 100 جم. القيم تقريبية.';
  }

  String _protein() {
    final l = FOODS.where((f) => num0(f['p']) >= 15 && num0(f['k']) > 0).toList();
    final byP = [...l]..sort((a, b) => num0(b['p']).compareTo(num0(a['p'])));
    final byD = [...l]..sort((a, b) => (num0(b['p']) / num0(b['k'])).compareTo(num0(a['p']) / num0(a['k'])));
    const cheap = ['عدس', 'فول', 'حمص', 'بيض', 'فراخ', 'تونة', 'لبن', 'زبادي', 'جبنة قريش', 'شوفان', 'لوبيا', 'سردين', 'كبدة'];
    final eco = <Map<String, dynamic>>[];
    for (final nm in cheap) {
      final r = searchFoods(nm, limit: 1);
      if (r.isNotEmpty && num0(r.first['p']) >= 5 && !eco.any((x) => x['n'] == r.first['n'])) eco.add(r.first);
    }
    return 'الأعلى بروتينًا (لكل 100 جم):\n${byP.take(6).map(_foodLine).join('\n')}\n\nالأعلى بروتينًا مقابل السعرات:\n${byD.take(6).map(_foodLine).join('\n')}\n\nأطعمة شائعة غالبًا اقتصادية:\n${eco.take(8).map(_foodLine).join('\n')}\n\nملحوظة: «اقتصادي» هنا قائمة منتقاة لأطعمة شائعة، لأن الأسعار مش مسجلة في القاعدة وبتختلف حسب مكانك ووقتك.';
  }

  String _today() {
    final F = store.foods.where((x) => x['date'] == today()).toList();
    if (F.isEmpty) return 'لسه مسجلتش أكل النهاردة. سجّل وجبة أو امسح باركود وأفسّرلك الأرقام.';
    double sm(String k) => F.fold(0.0, (a, x) => a + num0(x[k]));
    final k = sm('k'), p = sm('p'), c = sm('c'), f = sm('f'), g = store.goals;
    final tot = p * 4 + c * 4 + f * 9;
    final b = StringBuffer('أكلك النهاردة (${F.length} صنف):\n');
    b.writeln('• سعرات: ${k.round()} من ${num0(g['kcal']).round()}');
    b.writeln('• بروتين: ${p.round()} من ${num0(g['p']).round()} جم');
    b.writeln('• كارب: ${c.round()} من ${num0(g['c']).round()} جم');
    b.writeln('• دهون: ${f.round()} من ${num0(g['f']).round()} جم');
    if (tot > 0) b.writeln('\nتوزيع السعرات من الماكروز: بروتين ${(p * 4 / tot * 100).round()}% • كارب ${(c * 4 / tot * 100).round()}% • دهون ${(f * 9 / tot * 100).round()}%');
    final rem = num0(g['kcal']) - k;
    b.write('\n${rem >= 0 ? 'متبقي لهدفك: ${rem.round()} سعرة' : 'تعديت هدفك بـ${(-rem).round()} سعرة'}. الأهداف تقدير مش احتياج دقيق، وتقدر تعدلها من صفحة التغذية.');
    return b.toString();
  }

  String _summary(List<_Act> acts) {
    final n = DateTime.now();
    final end = DateTime(n.year, n.month, n.day + 1);
    DateTime back(int d) => DateTime(end.year, end.month, end.day - d);
    final cur = winStat(back(7), end), prev = winStat(back(14), back(7));
    final b = StringBuffer();
    if (cur.sessions > 0 || prev.sessions > 0) {
      b.writeln('التمرين (آخر 7 أيام):');
      b.writeln('• ${cur.sessions} أيام تمرين (قبلها ${prev.sessions})');
      b.writeln('• ${cur.sets} مجموعة، حجم ${cur.volume.round()} كجم (قبلها ${prev.volume.round()})');
    }
    final ch = <ExStat>[];
    for (final name in store.sets.map((s) => '${s['ex']}').toSet()) {
      final s = exStat(name);
      if (s.changePct != null && s.lastDate != null && DateTime.parse(s.lastDate!).isAfter(back(30))) ch.add(s);
    }
    ch.sort((a, b) => b.changePct!.compareTo(a.changePct!));
    if (ch.isNotEmpty) {
      b.writeln('\nالقوة (تقدير من سجلاتك):');
      for (final s in ch.take(3).where((s) => s.changePct! >= 3)) {
        b.writeln('• ${s.ex}: تحسّن ${s.changePct!.toStringAsFixed(0)}% مقارنة بالفترة السابقة');
      }
      for (final s in ch.reversed.take(2).where((s) => s.changePct! <= -3)) {
        b.writeln('• ${s.ex}: انخفاض ${s.changePct!.abs().toStringAsFixed(0)}% (ممكن يكون إرهاق أو تغيير في الأحمال، مش بالضرورة مشكلة)');
      }
    }
    final fd = <String, List<Map>>{};
    for (final x in store.foods) {
      final d = DateTime.tryParse('${x['date']}');
      if (d != null && !d.isBefore(back(7))) (fd['${x['date']}'] ??= []).add(x);
    }
    if (fd.isNotEmpty) {
      final k = fd.values.map((l) => l.fold(0.0, (a, x) => a + num0(x['k']))).reduce((a, b) => a + b) / fd.length;
      final p = fd.values.map((l) => l.fold(0.0, (a, x) => a + num0(x['p']))).reduce((a, b) => a + b) / fd.length;
      b.writeln('\nالتغذية (${fd.length} أيام مسجلة من 7):');
      b.writeln('• متوسط ${k.round()} سعرة (هدفك ${num0(store.goals['kcal']).round()}) • بروتين ${p.round()} جم (هدفك ${num0(store.goals['p']).round()})');
    }
    final body = dated(store.db['body'] as List, 'kg', back(30), end);
    if (body.length >= 2) {
      final d = body.last.v - body.first.v;
      b.writeln('\nالوزن (30 يوم): ${d >= 0 ? '+' : ''}${d.toStringAsFixed(1)} كجم (من ${_f1(body.first.v)} إلى ${_f1(body.last.v)}) — للمتابعة فقط.');
    }
    final sl = <double>[for (var i = 0; i < 7; i++) num0((store.db['sleep'] as Map)[iso(back(i + 1))])].where((x) => x > 0).toList();
    if (sl.isNotEmpty) b.writeln('\nالنوم: متوسط ${(sl.reduce((a, c) => a + c) / sl.length).toStringAsFixed(1)} ساعة (${sl.length} ليالي مسجلة)');
    final w = <double>[for (var i = 0; i < 7; i++) num0((store.db['water'] as Map)[iso(back(i + 1))])].where((x) => x > 0).toList();
    if (w.isNotEmpty) b.writeln('المياه: متوسط ${(w.reduce((a, c) => a + c) / w.length).round()} مل في الأيام المسجلة');
    final out = b.toString().trim();
    acts.add(_Act('افتح التقدم', () {
      Navigator.pop(context);
      store.go(3);
    }));
    return out.isEmpty ? 'مفيش بيانات كفاية لتلخيص تقدمك لسه. سجّل تمارينك وأكلك وهرجعلك بملخص حقيقي.' : out;
  }

  @override
  Widget build(BuildContext c) => Scaffold(
      appBar: AppBar(title: const Text('Gym Assistant')),
      body: Column(children: [
        Container(
            width: double.infinity,
            color: c.c2,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Text('مساعد داخل التطبيق يعتمد على بياناتك، وليس طبيبًا أو أخصائي تغذية.', style: TextStyle(color: c.mu, fontSize: 12))),
        Expanded(
            child: ListView(controller: sc, padding: const EdgeInsets.all(12), children: [
          for (final m in msgs)
            Align(
                alignment: m.me ? AlignmentDirectional.centerStart : AlignmentDirectional.centerEnd,
                child: Container(
                    margin: const EdgeInsets.symmetric(vertical: 5),
                    padding: const EdgeInsets.all(12),
                    constraints: BoxConstraints(maxWidth: MediaQuery.of(c).size.width * .86),
                    decoration: BoxDecoration(color: m.me ? kAc.withOpacity(.18) : c.c1, borderRadius: BorderRadius.circular(16), border: Border.all(color: c.ln)),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      SelectableText(m.t, style: TextStyle(color: c.tx, height: 1.6)),
                      if (m.acts.isNotEmpty) ...[gap(8), chipsWrap([for (final a in m.acts) pill(c, a.label, false, a.f)])]
                    ])))
        ])),
        SizedBox(
            height: 44,
            child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 10), children: [
              for (final s in _sugs) Padding(padding: const EdgeInsets.only(left: 6), child: pill(c, s, false, () => send(s)))
            ])),
        Padding(
            padding: EdgeInsets.fromLTRB(10, 6, 10, 10 + MediaQuery.of(c).viewInsets.bottom),
            child: Row(children: [
              Expanded(child: field(c, inp, 'اسأل عن تمرين أو أكل أو تقدمك...', on: null)),
              const SizedBox(width: 8),
              IconButton.filled(onPressed: () => send(inp.text), icon: const Icon(Icons.send), style: IconButton.styleFrom(backgroundColor: kAc, foregroundColor: kInk))
            ]))
      ]));
}
