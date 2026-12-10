import 'package:flutter/material.dart';
import 'store.dart';
import 'ui.dart';

const _pages = [
  [Icons.fitness_center, 'أهلًا في Gym Log', 'سجّل تمارينك وأكلك وتابع تقدمك في مكان واحد. بياناتك محفوظة على جهازك.'],
  [Icons.qr_code_scanner, 'سجّل أكلك بسرعة', 'ابحث بالاسم، أو امسح باركود المنتج، أو أضف وجباتك المحفوظة بنقرة واحدة. القيم الغذائية بتظهر مع مصدرها.'],
  [Icons.timer_outlined, 'سجّل تمرينك', 'بتشوف آخر وزن استخدمته وأفضل أداء، وفي مؤقت راحة تلقائي. وكل حاجة بتتحفظ تلقائيًا.'],
  [Icons.health_and_safety_outlined, 'سلامتك أولًا', 'الأرقام تقديرية وليست نصيحة طبية. لو حسيت بألم مستمر أو أعراض غير طبيعية وقّف التمرين واستشر طبيب. الأهداف تقدر تعدلها حسب احتياجك.'],
];

/// يظهر مرة واحدة للمستخدم الجديد، ويمكن تخطيه.
void maybeShowOnboarding(BuildContext c) {
  if (store.db['onboarded'] == true) return;
  showModalBottomSheet<void>(
      context: c,
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: c.c1,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => const _Onb()).whenComplete(() {
    store.db['onboarded'] = true;
    store.touch();
  });
}

class _Onb extends StatefulWidget {
  const _Onb();
  @override
  State<_Onb> createState() => _OS();
}

class _OS extends State<_Onb> {
  final pc = PageController();
  int i = 0;

  @override
  void dispose() {
    pc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) {
    final last = i == _pages.length - 1;
    return SizedBox(
        height: MediaQuery.of(c).size.height * .62,
        child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(children: [
              Align(alignment: AlignmentDirectional.centerEnd, child: TextButton(onPressed: () => Navigator.pop(c), child: const Text('تخطي'))),
              Expanded(
                  child: PageView(controller: pc, onPageChanged: (v) => setState(() => i = v), children: [
                for (final p in _pages)
                  Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Container(width: 84, height: 84, decoration: BoxDecoration(color: kAc.withOpacity(.14), shape: BoxShape.circle), child: Icon(p[0] as IconData, size: 42, color: c.ac)),
                    gap(20),
                    Text(p[1] as String, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: c.tx)),
                    gap(10),
                    Text(p[2] as String, textAlign: TextAlign.center, style: TextStyle(color: c.mu, height: 1.7, fontSize: 15))
                  ])
              ])),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (var k = 0; k < _pages.length; k++)
                  AnimatedContainer(duration: const Duration(milliseconds: 200), margin: const EdgeInsets.all(3), width: k == i ? 20 : 7, height: 7, decoration: BoxDecoration(color: k == i ? kAc : c.ln, borderRadius: BorderRadius.circular(4)))
              ]),
              gap(14),
              btn(c, last ? 'ابدأ' : 'التالي', () {
                if (last) {
                  Navigator.pop(c);
                } else {
                  pc.nextPage(duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
                }
              }, i: last ? Icons.check : Icons.arrow_back)
            ])));
  }
}
