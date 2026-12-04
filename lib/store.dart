import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'data.dart';

String iso(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
String today() => iso(DateTime.now());
double num0(dynamic v) => v is num ? v.toDouble() : 0.0;

class Ex {
  final int id, lv;
  final String n, en, eq, pt, pri, cat;
  final List<String> sec;
  Ex(this.id, this.n, this.en, this.eq, this.pt, this.pri, this.sec, this.lv, this.cat);
}

final List<Ex> EXS = () {
  final out = <Ex>[];
  final a = rawEx.trim().split('\n');
  for (var i = 0; i < a.length; i++) {
    final p = a[i].split('|');
    out.add(Ex(out.length, p[0], i < enEx.length ? enEx[i] : p[0], p[1], p[2], p[3], p[4].isEmpty ? <String>[] : p[4].split(','), int.parse(p[5]), ''));
  }
  for (final l in rawEx2.trim().split('\n')) {
    final p = l.split('|');
    out.add(Ex(out.length, p[1], p[0], p[2], p[3], p[4], p[5].isEmpty ? <String>[] : p[5].split(','), int.parse(p[6]), p.length > 7 ? p[7] : ''));
  }
  return out;
}();
final Map<String, Ex> BY = {for (final e in EXS) e.n: e};
final List<Map<String, dynamic>> FOODS = rawFood.trim().split('\n').map((l) {
  final a = l.split('|');
  return <String, dynamic>{
    'n': a[0], 'cat': a[1], 'k': double.parse(a[2]), 'p': double.parse(a[3]),
    'c': double.parse(a[4]), 'f': double.parse(a[5]), 'fi': double.parse(a[6])
  };
}).toList();
final List<String> foodCats = ['الكل', ...FOODS.map((f) => f['cat'] as String).toSet()];

class Store extends ChangeNotifier {
  late SharedPreferences sp;
  Map<String, dynamic> db = {};
  int tab = 0, wseg = 0, nseg = 0;
  String curEx = '';

  Map<String, dynamic> _def() => {
        'sets': [], 'body': [], 'meas': [], 'food': [], 'fav': [], 'draft': [], 'photos': [],
        'supp': {}, 'xs': [], 'water': {}, 'routines': [],
        'goals': {'kcal': 2500, 'p': 150, 'c': 280, 'f': 70, 'w': 3000},
        'plan': null, 'favEx': [], 'weekGoal': 4
      };

  Future<void> init() async {
    sp = await SharedPreferences.getInstance();
    final d = _def();
    final s = sp.getString('gymlog.v4');
    if (s != null) {
      try {
        final o = jsonDecode(s) as Map<String, dynamic>;
        o.forEach((k, v) {
          d[k] = v;
        });
      } catch (_) {}
    }
    db = d;
  }

  void touch() {
    sp.setString('gymlog.v4', jsonEncode(db));
    notifyListeners();
  }

  void go(int t, {int? w, int? n}) {
    tab = t;
    if (w != null) wseg = w;
    if (n != null) nseg = n;
    notifyListeners();
  }

  List get sets => db['sets'] as List;
  List get foods => db['food'] as List;
  Map get goals => db['goals'] as Map;

  int streak() {
    final d = sets.map((s) => s['date'] as String).toSet();
    var n = 0;
    var t = DateTime.now();
    if (!d.contains(iso(t))) t = t.subtract(const Duration(days: 1));
    while (d.contains(iso(t))) {
      n++;
      t = t.subtract(const Duration(days: 1));
    }
    return n;
  }

  void water(int n) {
    final m = db['water'] as Map;
    final t = today();
    final v = (num0(m[t]) + n).clamp(0, 100000).toInt();
    m[t] = v;
    touch();
  }

  double waterToday() => num0((db['water'] as Map)[today()]);
}

final store = Store();
