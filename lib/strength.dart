import 'store.dart';

/// تقدير أقصى وزن لمرة واحدة (Epley). للتمارين بوزن الجسم (وزن = 0) نستخدم التكرارات كمؤشر.
double e1rm(double w, num r) => w <= 0 ? r.toDouble() : w * (1 + r / 30);

class ExStat {
  final String ex;
  final double? lastW;
  final int? lastR;
  final String? lastDate;
  final double bestW, bestE;
  final int bestR, sessions;
  final String? bestDate;
  final double? changePct; // تغير آخر جلسة مقارنة بما قبلها (تقدير e1RM)
  const ExStat(this.ex, this.lastW, this.lastR, this.lastDate, this.bestW, this.bestR, this.bestE, this.bestDate, this.sessions, this.changePct);

  bool get any => sessions > 0;
  String get trend => changePct == null ? '' : (changePct! >= 3 ? 'تحسّن' : (changePct! <= -3 ? 'انخفاض' : 'ثبات'));

  String get lastTxt => !any ? 'لم تسجله بعد' : 'آخر مرة: ${_w(lastW!)} × $lastR ($lastDate)';
  String get bestTxt => !any ? '' : 'أفضل أداء: ${_w(bestW)} × $bestR ($bestDate)';
  String get changeTxt => changePct == null ? '' : '$trend ${changePct! >= 0 ? '+' : ''}${changePct!.toStringAsFixed(0)}%';
}

String _w(double w) => w <= 0 ? 'وزن الجسم' : '${w == w.roundToDouble() ? w.toStringAsFixed(0) : w.toStringAsFixed(1)} كجم';

/// إحصائيات تمرين من سجلاتك الفعلية فقط.
ExStat exStat(String ex) {
  final byDay = <String, List<Map>>{};
  for (final s in store.sets) {
    if (s['ex'] == ex) (byDay[s['date'] as String] ??= []).add(s);
  }
  if (byDay.isEmpty) return ExStat(ex, null, null, null, 0, 0, 0, null, 0, null);
  final days = byDay.keys.toList()..sort();
  double sessE(String d) => byDay[d]!.map((s) => e1rm(num0(s['w']), num0(s['r']))).reduce((a, b) => a > b ? a : b);

  // أفضل أداء: الأعلى في e1RM
  Map? best;
  String? bestD;
  for (final d in days) {
    for (final s in byDay[d]!) {
      if (best == null || e1rm(num0(s['w']), num0(s['r'])) > e1rm(num0(best['w']), num0(best['r']))) {
        best = s;
        bestD = d;
      }
    }
  }
  final lastD = days.last;
  final lastSet = byDay[lastD]!.last;
  double? ch;
  if (days.length >= 2) {
    final ld = DateTime.parse(lastD);
    final prior = days.sublist(0, days.length - 1);
    final win = prior.where((d) => ld.difference(DateTime.parse(d)).inDays <= 28).toList();
    final ref = win.isNotEmpty ? win.map(sessE).reduce((a, b) => a + b) / win.length : sessE(prior.last);
    if (ref > 0) ch = (sessE(lastD) - ref) / ref * 100;
  }
  return ExStat(ex, num0(lastSet['w']).toDouble(), num0(lastSet['r']).toInt(), lastD, num0(best!['w']).toDouble(), num0(best['r']).toInt(), e1rm(num0(best['w']), num0(best['r'])), bestD, days.length, ch);
}

/// حجم التمرين الأسبوعي (وزن × تكرارات) للعضلة الأساسية، لآخر [weeks] أسبوع (الأقدم أولًا).
List<double> weeklyVolume(String muscle, {int weeks = 8}) {
  final now = DateTime.now();
  final sun = DateTime(now.year, now.month, now.day).subtract(Duration(days: now.weekday % 7));
  final out = List<double>.filled(weeks, 0);
  for (final s in store.sets) {
    final e = BY['${s['ex']}'];
    if (e == null || e.pri != muscle) continue;
    final d = DateTime.tryParse('${s['date']}');
    if (d == null) continue;
    final idx = weeks - 1 - (sun.difference(DateTime(d.year, d.month, d.day)).inDays / 7).ceil().clamp(0, 9999).toInt();
    final k = d.isAfter(sun.subtract(const Duration(days: 1))) ? weeks - 1 : idx;
    if (k >= 0 && k < weeks) out[k] += num0(s['w']) * num0(s['r']);
  }
  return out;
}

// ================= بيانات صفحة التقدم =================

class CPoint {
  final DateTime d;
  final double v;
  const CPoint(this.d, this.v);
}

DateTime _day(String s) {
  final d = DateTime.tryParse(s) ?? DateTime(2000);
  return DateTime(d.year, d.month, d.day);
}

/// سلسلة تمرين واحد عبر الزمن داخل [from, to).
/// metric: w أعلى وزن • e تقدير 1RM • r أعلى تكرارات • v الحجم (وزن×تكرار؛ لوزن الجسم مجموع التكرارات)
List<CPoint> exSeries(String ex, String metric, DateTime from, DateTime to) {
  final by = <DateTime, List<Map>>{};
  for (final s in store.sets) {
    if (s['ex'] != ex) continue;
    final d = _day('${s['date']}');
    if (d.isBefore(from) || !d.isBefore(to)) continue;
    (by[d] ??= []).add(s);
  }
  final days = by.keys.toList()..sort();
  double agg(List<Map> l) {
    switch (metric) {
      case 'w':
        return l.map((s) => num0(s['w']).toDouble()).reduce((a, b) => a > b ? a : b);
      case 'r':
        return l.map((s) => num0(s['r']).toDouble()).reduce((a, b) => a > b ? a : b);
      case 'v':
        return l.fold(0.0, (a, s) => a + (num0(s['w']) > 0 ? num0(s['w']) * num0(s['r']) : num0(s['r'])));
      default:
        return l.map((s) => e1rm(num0(s['w']).toDouble(), num0(s['r']))).reduce((a, b) => a > b ? a : b);
    }
  }

  return [for (final d in days) CPoint(d, agg(by[d]!))];
}

/// قيمة تجميعية لسلسلة: المجموع للحجم، وإلا الأعلى.
double? seriesAgg(List<CPoint> l, String metric) {
  if (l.isEmpty) return null;
  if (metric == 'v') return l.fold<double>(0, (a, p) => a + p.v);
  return l.map((p) => p.v).reduce((a, b) => a > b ? a : b);
}

class WinStat {
  final int sessions, sets;
  final double volume;
  const WinStat(this.sessions, this.sets, this.volume);
}

/// إجمالي أيام التمرين والمجموعات والحجم لكل التمارين داخل [from, to).
WinStat winStat(DateTime from, DateTime to) {
  final days = <DateTime>{};
  var n = 0;
  var vol = 0.0;
  for (final s in store.sets) {
    final d = _day('${s['date']}');
    if (d.isBefore(from) || !d.isBefore(to)) continue;
    days.add(d);
    n++;
    vol += num0(s['w']) * num0(s['r']);
  }
  return WinStat(days.length, n, vol);
}

/// حجم يومي (للفترات القصيرة).
List<CPoint> dailyVolume(DateTime from, DateTime to) {
  final out = <CPoint>[];
  for (var d = from; d.isBefore(to); d = DateTime(d.year, d.month, d.day + 1)) {
    final w = winStat(d, DateTime(d.year, d.month, d.day + 1));
    out.add(CPoint(d, w.volume));
  }
  return out;
}

/// عدد أيام التمرين في كل أسبوع (يبدأ الأحد) داخل [from, to).
List<CPoint> sessionsPerWeek(DateTime from, DateTime to) {
  final out = <CPoint>[];
  var w = DateTime(from.year, from.month, from.day).subtract(Duration(days: from.weekday % 7));
  while (w.isBefore(to)) {
    final next = DateTime(w.year, w.month, w.day + 7);
    out.add(CPoint(w, winStat(w.isBefore(from) ? from : w, next.isAfter(to) ? to : next).sessions.toDouble()));
    w = next;
  }
  return out;
}

/// سلسلة قيمة مسجّلة بتاريخ (وزن الجسم أو قياس) داخل [from, to).
List<CPoint> dated(List items, String key, DateTime from, DateTime to) {
  final out = <CPoint>[];
  for (final x in items) {
    final v = x[key];
    if (v is! num) continue;
    final d = _day('${x['date']}');
    if (d.isBefore(from) || !d.isBefore(to)) continue;
    out.add(CPoint(d, v.toDouble()));
  }
  out.sort((a, b) => a.d.compareTo(b.d));
  return out;
}
