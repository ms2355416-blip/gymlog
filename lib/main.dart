import 'package:flutter/material.dart';
import 'data.dart';
import 'home.dart';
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

class _AppS extends State<App> {
  late final Future<void> boot = _boot();

  Future<void> _boot() async {
    await Future.wait([store.init(), Future.delayed(const Duration(milliseconds: 900))]);
  }

  ThemeData _th(Brightness b) => ThemeData(
      brightness: b,
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: kAc, brightness: b),
      scaffoldBackgroundColor: b == Brightness.dark ? const Color(0xFF0D1117) : const Color(0xFFF2F4F7));

  @override
  Widget build(BuildContext c) => MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'جيم لوج',
      theme: _th(Brightness.light),
      darkTheme: _th(Brightness.dark),
      themeMode: ThemeMode.system,
      builder: (ctx, ch) => Directionality(textDirection: TextDirection.rtl, child: ch!),
      home: FutureBuilder<void>(
          future: boot,
          builder: (ctx, snap) => AnimatedSwitcher(
              duration: const Duration(milliseconds: 350),
              child: snap.connectionState == ConnectionState.done ? const Shell() : const Splash())));
}

class Splash extends StatelessWidget {
  const Splash({super.key});
  @override
  Widget build(BuildContext c) => Scaffold(
      backgroundColor: const Color(0xFF0D1117),
      body: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
            width: 96,
            height: 96,
            decoration: BoxDecoration(color: const Color(0xFF161B22), borderRadius: BorderRadius.circular(28), border: Border.all(color: const Color(0xFF262D38))),
            child: const Icon(Icons.fitness_center, color: Color(0xFF5BC8F5), size: 52)),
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
        for (final x in learnData)
          Container(
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(color: c.c1, borderRadius: BorderRadius.circular(16), border: Border.all(color: c.ln)),
              child: Theme(
                  data: Theme.of(c).copyWith(dividerColor: Colors.transparent),
                  child: ExpansionTile(
                      title: Text(x[0], style: TextStyle(fontWeight: FontWeight.w700, color: c.tx)),
                      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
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
                    NavigationDestination(icon: Icon(Icons.fitness_center), label: 'التمارين'),
                    NavigationDestination(icon: Icon(Icons.restaurant_outlined), selectedIcon: Icon(Icons.restaurant), label: 'التغذية'),
                    NavigationDestination(icon: Icon(Icons.show_chart), label: 'التقدم'),
                    NavigationDestination(icon: Icon(Icons.menu_book_outlined), selectedIcon: Icon(Icons.menu_book), label: 'تعلّم')
                  ]))));
}
