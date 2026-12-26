import 'package:flutter/material.dart';
import 'foodsearch.dart' show normAr;
import 'store.dart';
import 'strength.dart' show e1rm;
import 'ui.dart';

// محتوى عام مبسّط. المصادر أسماء جهات فقط (بدون روابط مختلقة). الأرقام توصيات عامة لبالغين أصحاء.
const _rev = '2026-12';
const _kb = <Map<String, String>>[
  {'c': 'تغذية', 't': 'البروتين', 's': 'بيساعد على بناء العضلات وإصلاحها. مصادره: لحوم، فراخ، سمك، بيض، ألبان، بقوليات.', 'a': 'الحد الأدنى العام للبالغين حوالي 0.8 جم لكل كجم. ومن بيتمرن بقوة غالبًا بيستهدف 1.4–2.0 جم/كجم حسب موقف ISSN. توزيعه على الوجبات مفيد لكن مش شرط حرفي.', 'm': 'الاعتماد على المكملات بدل الأكل، أو رفع الكمية كتير من غير حاجة.', 'src': 'ISSN، WHO/FAO'},
  {'c': 'تغذية', 't': 'الكربوهيدرات', 's': 'الوقود الأساسي للجسم والتمرين. الأفضل غالبًا مصادر كاملة: شوفان، أرز، بطاطس، فواكه، بقوليات.', 'a': 'احتياجك منها بيتغير بحسب حجم تدريبك ونشاطك. مفيش رقم واحد يناسب الكل.', 'm': 'اعتبارها عدو، أو تجاهل نوعيتها.', 'src': 'WHO، NHS'},
  {'c': 'تغذية', 't': 'الدهون', 's': 'ضرورية للهرمونات وامتصاص بعض الفيتامينات. الأفضل زيوت نباتية ومكسرات وسمك.', 'a': 'WHO بتوصي بتقليل الدهون المشبعة (أقل من 10% من الطاقة) وتجنب الدهون المتحولة (أقل من 1%).', 'm': 'حذف الدهون تمامًا.', 'src': 'WHO'},
  {'c': 'تغذية', 't': 'الألياف', 's': 'بتساعد الهضم والشبع. موجودة في الخضار والفواكه والبقوليات والحبوب الكاملة.', 'a': 'التوصية العامة للبالغين قريبة من 30 جم يوميًا (NHS). زوّدها تدريجيًا وخد مياه كفاية.', 'm': 'زيادة كبيرة مرة واحدة بتسبب انتفاخ.', 'src': 'NHS'},
  {'c': 'تغذية', 't': 'الماء والترطيب', 's': 'اشرب على العطش، ولون البول الفاتح مؤشر عام كويس. الاحتياج بيزيد مع الحر والعرق.', 'a': 'مفيش رقم ثابت يصلح للكل، والأطعمة والمشروبات بتساهم في السوائل.', 'm': 'شرب كميات ضخمة مرة واحدة.', 'src': 'NHS، ACSM'},
  {'c': 'تغذية', 't': 'السعرات والطاقة', 's': 'السعرة (kcal) وحدة طاقة. وزنك بيتغير لما الطاقة الداخلة والخارجة تختلف على مدى أسابيع.', 'a': 'حاسبات الاحتياج تقديرات (±10–20%). راقب الاتجاه على أسابيع وعدّل.', 'm': 'التعامل مع الرقم اليومي كحكم قاطع.', 'src': 'NIH، USDA'},
  {'c': 'تغذية', 't': 'قراءة الملصق الغذائي', 's': 'شوف أول حاجة: القيم لكل 100 جم ولا لكل حصة، وحجم الحصة الفعلي.', 'a': 'مقارنة منتجين لازم تكون على نفس الأساس (100 جم). الطاقة ممكن تتكتب kJ وkcal.', 'm': 'مقارنة قيمة لحصة بقيمة لـ100 جم.', 'src': 'NHS، USDA'},
  {'c': 'تغذية', 't': 'نيء مقابل مطبوخ', 's': 'الطبخ بيغيّر الوزن (الأرز بيمتص مياه واللحمة بتفقد مياه) والقيم لكل 100 جم بتتغير.', 'a': 'سجّل بنفس حالة المصدر: لو الجدول لنيء، زِن نيء. لو لمطبوخ، زِن مطبوخ.', 'm': 'استخدام قيمة النيء لوزن مطبوخ.', 'src': 'USDA'},
  {'c': 'تدريب', 't': 'Progressive Overload', 's': 'زيادة الحمل تدريجيًا بمرور الوقت: وزن أو تكرارات أو مجموعات أو جودة أداء.', 'a': 'مش لازم تزود كل جلسة. ثبات التكرارات بتكنيك كويس مؤشر إنك ممكن تجرب زيادة صغيرة.', 'm': 'زيادة الوزن على حساب التكنيك.', 'src': 'ACSM'},
  {'c': 'تدريب', 't': 'Hypertrophy وحجم التدريب', 's': 'تضخيم العضلة بيحتاج تحفيز كفاية + بروتين + راحة. الحجم = عدد المجموعات الفعلية للعضلة.', 'a': 'النطاقات الشائعة بتختلف حسب الخبرة والتعافي، فاستخدم عدّاد المجموعات في التطبيق كمرجع مش حكم.', 'm': 'تقليد حجم متقدم من غير تعافي.', 'src': 'ACSM'},
  {'c': 'تدريب', 't': 'RIR وRPE', 's': 'RIR = كام تكرار كان فاضل عندك. RPE = تقييم الصعوبة من 10.', 'a': 'RIR 1–3 في أغلب المجموعات نطاق شائع. التقدير بيتحسن بالخبرة.', 'm': 'الوصول للفشل في كل مجموعة.', 'src': 'ACSM'},
  {'c': 'تدريب', 't': 'الإحماء', 's': 'ابدأ بحركة خفيفة عامة، وبعدين مجموعات تدريجية بالتمرين نفسه قبل الوزن الأساسي.', 'a': 'مجموعات الإحماء في التطبيق مش بتتحسب في الحجم.', 'm': 'تمدد ثابت طويل قبل الأوزان الثقيلة.', 'src': 'ACSM'},
  {'c': 'تدريب', 't': 'Deload', 's': 'أسبوع أخف بين فترة وفترة لو حسيت بإرهاق متراكم أو نزول في الأداء.', 'a': 'مش ضروري لكل شخص بجدول ثابت. اسمع تعافيك.', 'm': 'تجاهل الإرهاق المتراكم.', 'src': 'ACSM'},
  {'c': 'تدريب', 't': 'مدى الحركة والتكنيك', 's': 'مدى حركة كامل ومتحكم فيه أهم من الوزن. لو التكنيك اتكسر، خفف الوزن.', 'a': 'المدى الأنسب يختلف حسب التمرين وجسمك.', 'm': 'الحركة السريعة والارتداد.', 'src': 'ACSM'},
  {'c': 'تعافي وأمان', 't': 'الراحة والنوم', 's': 'العضلات بتتعافى أثناء الراحة والنوم. نوم منتظم أهم من أي مكمل.', 'a': 'معظم البالغين بيحتاجوا حوالي 7 ساعات أو أكتر (توصية عامة).', 'm': 'الاعتماد على الكافيين بدل النوم.', 'src': 'NHS، NIH'},
  {'c': 'تعافي وأمان', 't': 'متى توقف التمرين؟', 's': 'اوقف فورًا لو: ألم حاد أو غير معتاد، دوخة، ألم أو ضغط في الصدر، ضيق نفس غير طبيعي، تنميل.', 'a': 'مش بنشخّص إصابات ولا بنقدم علاج. الأعراض المستمرة محتاجة طبيب أو أخصائي علاج طبيعي.', 'm': 'التدريب خلال الألم.', 'src': 'NHS، ACSM'},
  {'c': 'تعافي وأمان', 't': 'التدرج والأمان العام', 's': 'زوّد الأحمال والحجم بالتدريج، وابدأ بوزن تتحكم فيه، واستعين بمدرب لو أول مرة.', 'a': 'تحت 18 سنة: ركّز على التكنيك والمتعة، وما تلتزمش بأهداف سعرات أو وزن صارمة أو مكملات.', 'm': 'القفز لبرنامج متقدم.', 'src': 'ACSM، WHO'},
];

class KnowledgePage extends StatefulWidget {
  const KnowledgePage({super.key});
  @override
  State<KnowledgePage> createState() => _KS();
}

class _KS extends State<KnowledgePage> {
  final q = TextEditingController();
  String cat = 'الكل';
  @override
  void dispose() {
    q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) {
    final f = normAr(q.text);
    final l = _kb.where((x) => (cat == 'الكل' || x['c'] == cat) && (f.isEmpty || normAr('${x['t']} ${x['s']}').contains(f))).toList();
    return Scaffold(
        appBar: AppBar(title: const Text('المعرفة والأمان')),
        body: ListView(padding: const EdgeInsets.all(14), children: [
          Text('شروحات عامة مبسطة، مش بديل عن طبيب أو أخصائي تغذية. الأرقام توصيات عامة لبالغين أصحاء. آخر مراجعة: $_rev.', style: TextStyle(color: c.mu, fontSize: 12.5, height: 1.6)),
          gap(8),
          field(c, q, 'ابحث…', on: (_) => setState(() {})),
          gap(8),
          chipsWrap([for (final k in ['الكل', 'تغذية', 'تدريب', 'تعافي وأمان']) pill(c, k, cat == k, () => setState(() => cat = k))]),
          gap(8),
          for (final k in ['تغذية', 'تدريب', 'تعافي وأمان']) ...[
            if (l.any((x) => x['c'] == k)) h2(c, k),
            for (final x in l.where((x) => x['c'] == k))
              Theme(
                    data: Theme.of(c).copyWith(dividerColor: Colors.transparent),
                    child: ExpansionTile(
                        tilePadding: EdgeInsets.zero,
                        childrenPadding: EdgeInsets.zero,
                        expandedCrossAxisAlignment: CrossAxisAlignment.start,
                        title: Text(x['t']!, style: TextStyle(fontWeight: FontWeight.w800, color: c.tx)),
                        children: [
                          Text(x['s']!, style: TextStyle(color: c.tx, height: 1.6)),
                          gap(8),
                          Text('متقدم: ${x['a']}', style: TextStyle(color: c.mu, height: 1.6, fontSize: 13)),
                          gap(6),
                          Text('خطأ شائع: ${x['m']}', style: const TextStyle(color: kWarn, fontSize: 13)),
                          gap(6),
                          Text('جهات مرجعية: ${x['src']} • معلومة علمية عامة • مراجعة $_rev', style: TextStyle(color: c.mu, fontSize: 11.5)),
                          gap(6)
                        ])),
          ],
          if (l.isEmpty) emptyState(c, Icons.search_off, 'مفيش نتائج', 'جرّب كلمة تانية.')
        ]));
  }
}

// ───────────────────────── إنجازات (تحفيزية، بدون عقاب) ─────────────────────────
class AchievementsPage extends StatelessWidget {
  const AchievementsPage({super.key});

  @override
  Widget build(BuildContext c) {
    final sets = store.sets, sess = store.db['sessions'] as List;
    final trainDays = sets.map((s) => s['date']).toSet().length;
    final foodDays = store.foods.map((x) => x['date']).toSet().length;
    // تحسّن: تمرين فيه أفضل 1RM مقدّر أحدث أعلى من أول جلسة
    var improved = 0;
    final by = <String, Map<String, double>>{};
    for (final s in sets) {
      final m = by.putIfAbsent('${s['ex']}', () => {});
      final d = '${s['date']}';
      final e = e1rm(num0(s['w']), num0(s['r']));
      if (e > (m[d] ?? 0)) m[d] = e;
    }
    for (final m in by.values) {
      if (m.length < 2) continue;
      final k = m.keys.toList()..sort();
      if (m[k.last]! > m[k.first]! * 1.001) improved++;
    }
    final custom = (store.db['programs'] as List).where((p) => !'${p['name']}'.contains('(قديم)')).length;
    final items = <List<dynamic>>[
      ['أول تمرين مسجّل', sets.isEmpty ? 0 : 1, 1],
      ['أول جلسة من برنامجك', sess.length, 1],
      ['10 جلسات من برامجك', sess.length, 10],
      ['10 أيام تمرين مسجّلة', trainDays, 10],
      ['30 يوم تمرين مسجّل', trainDays, 30],
      ['100 مجموعة مسجّلة', sets.length, 100],
      ['1000 مجموعة مسجّلة', sets.length, 1000],
      ['تحسّن أداءك المقدّر في تمرين', improved, 1],
      ['تحسّن في 5 تمارين', improved, 5],
      ['أول وجبة مسجّلة', foodDays, 1],
      ['تسجيل الأكل 7 أيام', foodDays, 7],
      ['تسجيل الأكل 30 يوم', foodDays, 30],
      ['عملت برنامج بنفسك', custom, 1],
    ];
    final done = items.where((x) => (x[1] as int) >= (x[2] as int)).length;
    return Scaffold(
        appBar: AppBar(title: const Text('إنجازاتي')),
        body: ListView(padding: const EdgeInsets.all(14), children: [
          Text('$done من ${items.length}', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: c.ac)),
          Text('إنجازات من تسجيلك فقط. الأيام الفاضية مش بتخصم حاجة، والتقدم بيتحسب بأي سرعة.', style: TextStyle(color: c.mu, fontSize: 12.5)),
          gap(10),
          for (final x in items)
            Builder(builder: (_) {
              final v = x[1] as int, g = x[2] as int, ok = v >= g;
              return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: ok ? kGood.withOpacity(.12) : c.c1, borderRadius: BorderRadius.circular(14), border: Border.all(color: ok ? kGood : c.ln)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [Icon(ok ? Icons.emoji_events : Icons.lock_outline, color: ok ? kWarn : c.mu, size: 20), const SizedBox(width: 8), Expanded(child: Text('${x[0]}', style: TextStyle(fontWeight: FontWeight.w700, color: c.tx))), Text(ok ? '✓' : '$v/$g', style: TextStyle(color: c.mu))]),
                    if (!ok) ...[gap(6), progBar(c, '', v.toDouble(), g.toDouble(), '')]
                  ]));
            })
        ]));
  }
}
