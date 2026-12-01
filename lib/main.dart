import 'package:flutter/material.dart';
import 'data.dart';
import 'home.dart';
import 'nut.dart';
import 'prog.dart';
import 'store.dart';
import 'ui.dart';
import 'work.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await store.init();
  runApp(const App());
}

class App extends StatelessWidget {
  const App({super.key});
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
      home: const Shell());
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
      builder: (ctx, _) => Scaffold(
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
              ])));
}
