import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'data.dart';
import 'data2.dart';
import 'ai/engine.dart';
import 'ai/model_manager.dart';
import 'assistant.dart';
import 'glossary.dart';
import 'home.dart';
import 'notify.dart';
import 'sync.dart';
import 'program.dart' show migrateRoutines;
import 'nut.dart';
import 'prog.dart';
import 'store.dart';
import 'ui.dart';
import 'work.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const App());
}

class App extends StatefulWidget {
  const App({super.key});
  @override
  State<App> createState() => _AppS();
}

class _AppS extends State<App> with WidgetsBindingObserver {
  late final Future<void> boot = _boot();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // احفظ فورًا عند خروج التطبيق للخلفية حتى لا تضيع آخر تعديلات
  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s != AppLifecycleState.resumed) {
      store.flush();
      // حرر ذاكرة النموذج لما التطبيق يروح للخلفية
      if (s == AppLifecycleState.paused) llm.unload();
    } else {
      notifReschedule();
      syncMaybe();
    }
  }

  Future<void> _boot() async {
    await Future.wait([store.init(), Future.delayed(const Duration(milliseconds: 900))]);
    migrateRoutines();
    notifReschedule();
    // الشاشة تفضل مفتوحة أثناء تنزيل النموذج والتحقق منه فقط
    var awake = false;
    modelManager.addListener(() {
      final need = modelManager.busy;
      if (need == awake) return;
      awake = need;
      WakelockPlus.toggle(enable: need);
    });
    modelManager.refresh(); // فحص فقط، بدون انتظار وبدون تنزيل
  }

  ThemeData _th(Brightness b) {
    final dk = b == Brightness.dark;
    final mu = dk ? const Color(0xFF8B95A5) : const Color(0xFF6A7482);
    final sel = dk ? kAc : const Color(0xFF1D6FE0);
    final bg = dk ? const Color(0xFF0D1117) : const Color(0xFFF2F4F7);
    return ThemeData(
        brightness: b,
        useMaterial3: true,
        pageTransitionsTheme: const PageTransitionsTheme(builders: {
          TargetPlatform.android: ZoomPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        }),
        colorScheme: ColorScheme.fromSeed(seedColor: kAc, brightness: b),
        scaffoldBackgroundColor: bg,
        appBarTheme: AppBarTheme(backgroundColor: bg, elevation: 0, scrolledUnderElevation: 0, centerTitle: true),
        snackBarTheme: SnackBarThemeData(behavior: SnackBarBehavior.floating, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
        navigationBarTheme: NavigationBarThemeData(
            height: 68,
            backgroundColor: dk ? const Color(0xFF11161D) : Colors.white,
            surfaceTintColor: Colors.transparent,
            indicatorColor: kAc.withOpacity(.18),
            iconTheme: WidgetStateProperty.resolveWith((st) => IconThemeData(color: st.contains(WidgetState.selected) ? sel : mu)),
            labelTextStyle: WidgetStateProperty.resolveWith((st) => TextStyle(
                fontSize: 12,
                fontWeight: st.contains(WidgetState.selected) ? FontWeight.w800 : FontWeight.w500,
                color: st.contains(WidgetState.selected) ? sel : mu))));
  }

  @override
  Widget build(BuildContext c) => ListenableBuilder(
      listenable: store,
      builder: (ctx, _) => MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'جيم لوج',
          theme: _th(Brightness.light),
          darkTheme: _th(Brightness.dark),
          themeMode: store.themeIdx == 1 ? ThemeMode.dark : store.themeIdx == 2 ? ThemeMode.light : ThemeMode.system,
          builder: (ctx2, ch) => Directionality(textDirection: TextDirection.rtl, child: ch!),
          home: FutureBuilder<void>(
              future: boot,
              builder: (ctx3, snap) => AnimatedSwitcher(
                  duration: const Duration(milliseconds: 350),
                  child: snap.connectionState == ConnectionState.done ? const Shell() : const Splash()))));
}

class Splash extends StatelessWidget {
  const Splash({super.key});
  @override
  Widget build(BuildContext c) => Scaffold(
      backgroundColor: const Color(0xFF0D1117),
      body: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
            width: 104,
            height: 104,
            decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFF16222C), Color(0xFF0F151C)], begin: Alignment.topRight, end: Alignment.bottomLeft),
                borderRadius: BorderRadius.circular(30),
                border: Border.all(color: kAc.withOpacity(.4)),
                boxShadow: [BoxShadow(color: kAc.withOpacity(.25), blurRadius: 28)]),
            child: const Center(child: DbIcon(size: 60))),
        const SizedBox(height: 18),
        const Text('جيم لوج', style: TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        const Text('تمارينك وتغذيتك في مكان واحد', style: TextStyle(color: Color(0xFF8B95A5), fontSize: 13)),
        const SizedBox(height: 26),
        const SizedBox(width: 150, child: ClipRRect(borderRadius: BorderRadius.all(Radius.circular(4)), child: LinearProgressIndicator(color: kAc, backgroundColor: Color(0xFF1F2630), minHeight: 6)))
      ])));
}

class LearnPage extends StatelessWidget {
  const LearnPage({super.key});
  @override
  Widget build(BuildContext c) => ListView(padding: const EdgeInsets.all(14), children: [
        hdr(c, 'تعلّم'),
        Text('معلومات عامة للتوعية وليست بديلًا عن استشارة طبيب أو مدرب مختص.', style: TextStyle(color: c.mu, fontSize: 13)),
        gap(10),
        card(
            c,
            Row(children: [
              Container(width: 44, height: 44, decoration: BoxDecoration(color: kAc.withOpacity(.15), shape: BoxShape.circle), child: Icon(Icons.smart_toy_outlined, color: c.ac)),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Gym Assistant', style: TextStyle(fontWeight: FontWeight.w800, color: c.tx)),
                Text('اسأل عن تمرين أو أكل أو لخّص تقدمك من بياناتك', style: TextStyle(color: c.mu, fontSize: 12.5))
              ])),
              TextButton(onPressed: () => Navigator.push(c, MaterialPageRoute(builder: (_) => const AssistantPage())), child: const Text('افتح'))
            ])),
        for (final x in [...learnData, ...learnMore])
          Container(
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(color: c.c1, borderRadius: BorderRadius.circular(16), border: Border.all(color: c.ln)),
              child: Theme(
                  data: Theme.of(c).copyWith(dividerColor: Colors.transparent),
                  child: ExpansionTile(
                      title: Text(x[0], style: TextStyle(fontWeight: FontWeight.w700, color: c.tx)),
                      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                      expandedCrossAxisAlignment: CrossAxisAlignment.start,
                      children: [Text(x[1], style: TextStyle(color: c.tx, height: 1.7))]))),
        h2(c, 'مكتبة المصطلحات الرياضية'),
        for (final x in glossary)
          Container(
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(color: c.c1, borderRadius: BorderRadius.circular(14), border: Border.all(color: c.ln)),
              child: Theme(
                  data: Theme.of(c).copyWith(dividerColor: Colors.transparent),
                  child: ExpansionTile(
                      title: Text(x[0], style: TextStyle(fontWeight: FontWeight.w700, color: c.tx, fontSize: 14.5)),
                      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      expandedCrossAxisAlignment: CrossAxisAlignment.start,
                      children: [Text(x[1], style: TextStyle(color: c.tx, height: 1.7))])))
      ]);
}

class Shell extends StatelessWidget {
  const Shell({super.key});
  @override
  Widget build(BuildContext c) => ListenableBuilder(
      listenable: store,
      builder: (ctx, _) => PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, result) {
            if (!didPop && store.tab != 0) store.go(0);
          },
          child: Scaffold(
              body: SafeArea(
                  child: Center(
                      child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 600),
                          child: IndexedStack(index: store.tab, children: [HomePage(), WorkPage(), NutPage(), ProgPage(), LearnPage()])))),
              bottomNavigationBar: NavigationBar(
                  selectedIndex: store.tab,
                  onDestinationSelected: (i) => store.go(i),
                  destinations: const [
                    NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'الرئيسية'),
                    NavigationDestination(icon: DbIcon(color: Color(0xFF8B95A5)), selectedIcon: DbIcon(), label: 'التمارين'),
                    NavigationDestination(icon: Icon(Icons.restaurant_outlined), selectedIcon: Icon(Icons.restaurant), label: 'التغذية'),
                    NavigationDestination(icon: Icon(Icons.show_chart), selectedIcon: Icon(Icons.stacked_line_chart), label: 'التقدم'),
                    NavigationDestination(icon: Icon(Icons.menu_book_outlined), selectedIcon: Icon(Icons.menu_book), label: 'تعلّم')
                  ]))));
}
