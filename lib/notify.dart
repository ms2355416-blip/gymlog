import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'store.dart';
import 'ui.dart';

/// تذكيرات محلية (بدون إنترنت وبدون سيرفر). بنجدولها لـ21 يوم قدّام كل ما تفتح التطبيق،
/// فلو ما فتحتوش 3 أسابيع هتقف لحد ما تفتحه تاني. أسلوبها هادي ومفيهاش لوم.

final FlutterLocalNotificationsPlugin _np = FlutterLocalNotificationsPlugin();
bool _ready = false;
const _days = 21;

const _details = NotificationDetails(
    android: AndroidNotificationDetails('gymlog_reminders', 'تذكيرات جيم لوج',
        channelDescription: 'تذكير بالمياه وتسجيل الأكل والتمرين', importance: Importance.defaultImportance, priority: Priority.defaultPriority));

Map<String, dynamic> _defCfg() => {
      'water': {'on': false, 'every': 2},
      'meal': {'on': false, 'h': 21, 'm': 0},
      'train': {'on': false, 'h': 18, 'm': 0, 'days': [6, 1, 3]}
    };

Map get notifCfg {
  final m = store.db['notif'];
  if (m is Map) return m;
  final d = _defCfg();
  store.db['notif'] = d;
  return d;
}

Future<void> notifInit() async {
  if (_ready) return;
  try {
    tzdata.initializeTimeZones();
    await _np.initialize(const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher')));
    _ready = true;
  } catch (_) {}
}

Future<bool> notifPermission() async {
  await notifInit();
  try {
    final a = _np.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    final ok = await a?.requestNotificationsPermission();
    return ok ?? false;
  } catch (_) {
    return false;
  }
}

Future<void> notifTest() async {
  await notifInit();
  try {
    await _np.show(0, 'جيم لوج', 'الإشعارات شغالة ✓', _details);
  } catch (_) {}
}

// إشعار انتهاء راحة التمرين (لو التطبيق في الخلفية). دقته تقريبية لأننا مش بنطلب صلاحية المنبّه الدقيق.
Future<void> restNotifSchedule(int secs) async {
  try {
    await notifInit();
    if (!_ready) return;
    await _np.cancel(9001);
    await _np.zonedSchedule(9001, 'خلصت الراحة', 'جاهز للمجموعة الجاية', tz.TZDateTime.from(DateTime.now().add(Duration(seconds: secs)), tz.UTC), _details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle, uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime);
  } catch (_) {}
}

Future<void> restNotifCancel() async {
  try {
    await notifInit();
    if (_ready) await _np.cancel(9001);
  } catch (_) {}
}

Future<void> notifReschedule() async {
  try {
    await notifInit();
    if (!_ready) return;
    await _np.cancelAll();
    final lv = store.db['live'];
    if (lv is Map && lv['rest'] is Map && (lv['rest'] as Map)['end'] != null) {
      final left = num0((lv['rest'] as Map)['end']) - DateTime.now().millisecondsSinceEpoch;
      if (left > 0) await restNotifSchedule((left / 1000).ceil());
    }
    final m = notifCfg;
    final now = DateTime.now();
    var id = 1;
    Future<void> sched(DateTime when, String title, String body) async {
      if (!when.isAfter(now)) return;
      await _np.zonedSchedule(id++, title, body, tz.TZDateTime.from(when, tz.UTC), _details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle, uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime);
    }

    final w = m['water'] as Map?, ml = m['meal'] as Map?, tr = m['train'] as Map?;
    for (var i = 0; i < _days; i++) {
      final d = DateTime(now.year, now.month, now.day + i);
      if (w != null && w['on'] == true) {
        final step = num0(w['every']).toInt().clamp(1, 6).toInt();
        for (var h = 10; h <= 20; h += step) {
          await sched(DateTime(d.year, d.month, d.day, h), 'وقت مياه', 'كوب مياه دلوقتي؟');
        }
      }
      if (ml != null && ml['on'] == true) {
        await sched(DateTime(d.year, d.month, d.day, num0(ml['h']).toInt(), num0(ml['m']).toInt()), 'تسجيل الأكل', 'لو أكلت النهاردة، سجّل وجباتك في دقيقة.');
      }
      if (tr != null && tr['on'] == true) {
        final days = [for (final x in (tr['days'] as List? ?? const [])) num0(x).toInt()];
        if (days.contains(d.weekday)) {
          await sched(DateTime(d.year, d.month, d.day, num0(tr['h']).toInt(), num0(tr['m']).toInt()), 'جيم لوج', 'جاهز لتمرين النهاردة؟');
        }
      }
    }
  } catch (_) {}
}

class NotifPage extends StatefulWidget {
  const NotifPage({super.key});
  @override
  State<NotifPage> createState() => _NS();
}

class _NS extends State<NotifPage> {
  Future<void> _apply() async {
    store.touch();
    await notifReschedule();
  }

  // تشغيل أي تذكير بيطلب الصلاحية الأول
  Future<void> _toggle(Map sec, bool v) async {
    if (v) {
      final ok = await notifPermission();
      if (!ok) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('صلاحية الإشعارات مرفوضة. فعّلها من إعدادات الموبايل للتطبيق.')));
        return;
      }
    }
    setState(() => sec['on'] = v);
    await _apply();
  }

  Future<void> _time(Map sec) async {
    final t = await showTimePicker(context: context, initialTime: TimeOfDay(hour: num0(sec['h']).toInt(), minute: num0(sec['m']).toInt()));
    if (t == null) return;
    setState(() {
      sec['h'] = t.hour;
      sec['m'] = t.minute;
    });
    await _apply();
  }

  String _hm(Map s) => '${num0(s['h']).toInt().toString().padLeft(2, '0')}:${num0(s['m']).toInt().toString().padLeft(2, '0')}';

  Widget _row(BuildContext c, String t, String sub, bool on, void Function(bool) f) => Row(children: [
        Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t, style: TextStyle(fontWeight: FontWeight.w800, color: c.tx)),
          Text(sub, style: TextStyle(color: c.mu, fontSize: 12.5))
        ])),
        Switch(value: on, activeColor: kAc, onChanged: f)
      ]);

  @override
  Widget build(BuildContext c) {
    final m = notifCfg;
    final w = m['water'] as Map, ml = m['meal'] as Map, tr = m['train'] as Map;
    const dn = {6: 'سبت', 7: 'أحد', 1: 'إثنين', 2: 'ثلاثاء', 3: 'أربع', 4: 'خميس', 5: 'جمعة'};
    final tdays = [for (final x in (tr['days'] as List? ?? const [])) num0(x).toInt()];
    return Scaffold(
        appBar: AppBar(title: const Text('التذكيرات')),
        body: ListView(padding: const EdgeInsets.all(14), children: [
          Text('تذكيرات هادية على موبايلك بس، بدون إنترنت. لو ما فتحتش التطبيق 3 أسابيع بتقف لحد ما تفتحه.', style: TextStyle(color: c.mu, fontSize: 12.5, height: 1.6)),
          gap(10),
          card(c, Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _row(c, 'المياه', 'من 10 صباحًا لـ 8 مساءً', w['on'] == true, (v) => _toggle(w, v)),
            if (w['on'] == true) ...[
              gap(8),
              Row(children: [
                Text('كل', style: TextStyle(color: c.mu)),
                const SizedBox(width: 8),
                for (final h in const [2, 3, 4])
                  Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: pill(c, '$h ساعات', num0(w['every']).toInt() == h, () {
                        setState(() => w['every'] = h);
                        _apply();
                      }))
              ])
            ]
          ])),
          card(c, Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _row(c, 'تسجيل الأكل', 'تذكير يومي', ml['on'] == true, (v) => _toggle(ml, v)),
            if (ml['on'] == true) ...[gap(8), btn(c, 'الوقت: ${_hm(ml)}', () => _time(ml), ghost: true, i: Icons.access_time)]
          ])),
          card(c, Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _row(c, 'التمرين', 'في الأيام اللي تختارها', tr['on'] == true, (v) => _toggle(tr, v)),
            if (tr['on'] == true) ...[
              gap(8),
              chipsWrap([
                for (final e in dn.entries)
                  pill(c, e.value, tdays.contains(e.key), () {
                    final l = [...tdays];
                    l.contains(e.key) ? l.remove(e.key) : l.add(e.key);
                    setState(() => tr['days'] = l);
                    _apply();
                  })
              ]),
              gap(8),
              btn(c, 'الوقت: ${_hm(tr)}', () => _time(tr), ghost: true, i: Icons.access_time)
            ]
          ])),
          btn(c, 'جرّب إشعار الآن', () async {
            final ok = await notifPermission();
            if (!ok) {
              if (c.mounted) ScaffoldMessenger.of(c).showSnackBar(const SnackBar(content: Text('الصلاحية مرفوضة. فعّلها من إعدادات الموبايل.')));
              return;
            }
            await notifTest();
          }, i: Icons.notifications_active)
        ]));
  }
}
