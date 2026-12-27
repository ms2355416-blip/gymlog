import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'kcal.dart' show GoalCalcPage;
import 'foodsearch.dart' show toNum;
import 'store.dart';
import 'ui.dart';

const _goalName = {'cut': 'تقليل دهون', 'keep': 'ثبات الوزن', 'build': 'بناء عضل'};

double get textScalePref => store.db['textScale'] == null ? 1.0 : num0(store.db['textScale']).clamp(1.0, 1.2).toDouble();
bool get keepAwakePref => store.db['awake'] == true;

/// مدة الراحة الافتراضية بالثواني (0 = بدون مؤقت).
int get restPref {
  final v = store.db['restDef'];
  return const [0, 60, 90, 120, 180].contains(v) ? v as int : 90;
}

String _n(dynamic v) => num0(v).toStringAsFixed(1).replaceAll('.0', '');

/// صورة البروفايل: صورة المستخدم من الجهاز، وإلا صورة جوجل، وإلا أيقونة.
class ProfileAvatar extends StatelessWidget {
  final String? googleUrl;
  const ProfileAvatar({super.key, this.googleUrl});

  File? get _local {
    final p = store.db['avatar'];
    if (p is! String) return null;
    final f = File(p);
    return f.existsSync() ? f : null;
  }

  Future<void> _set(BuildContext c, ImageSource? src) async {
    try {
      String? path;
      if (src != null) {
        final x = await ImagePicker().pickImage(source: src, maxWidth: 600, imageQuality: 85);
        if (x == null) return;
        final dir = await getApplicationDocumentsDirectory();
        path = (await File(x.path).copy('${dir.path}/avatar_${DateTime.now().millisecondsSinceEpoch}.jpg')).path;
      }
      final old = _local;
      store.db['avatar'] = path;
      store.touch();
      if (old != null) await old.delete();
    } catch (_) {
      if (c.mounted) ScaffoldMessenger.of(c).showSnackBar(const SnackBar(content: Text('ما قدرناش نغيّر الصورة')));
    }
  }

  void _menu(BuildContext c) => showModalBottomSheet(
      context: c,
      builder: (ctx) => SafeArea(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (final o in [
              (Icons.photo_library_outlined, 'اختار من الصور', ImageSource.gallery),
              (Icons.photo_camera_outlined, 'صوّر دلوقتي', ImageSource.camera),
              if (_local != null) (Icons.delete_outline, 'شيل الصورة', null),
            ])
              ListTile(
                  leading: Icon(o.$1),
                  title: Text(o.$2),
                  onTap: () {
                    Navigator.pop(ctx);
                    _set(c, o.$3);
                  })
          ])));

  @override
  Widget build(BuildContext c) {
    final f = _local;
    final ImageProvider? img = f != null ? FileImage(f) : (googleUrl == null ? null : NetworkImage(googleUrl!));
    return Column(children: [
      GestureDetector(
          onTap: () => _menu(c),
          child: CircleAvatar(radius: 46, backgroundColor: c.c2, foregroundImage: img, onForegroundImageError: img == null ? null : (_, __) {}, child: Icon(Icons.person, size: 40, color: c.mu))),
      TextButton(onPressed: () => _menu(c), child: const Text('غيّر الصورة')),
    ]);
  }
}

/// أقسام الملف الشخصي: كلها من بيانات المستخدم الحقيقية.
class ProfileSections extends StatelessWidget {
  const ProfileSections({super.key});

  @override
  Widget build(BuildContext c) => ListenableBuilder(
      listenable: store,
      builder: (ctx, _) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [_body(ctx), _target(ctx), _summary(ctx)]));

  Widget _line(BuildContext c, String l, String v) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        Expanded(child: Text(l, style: TextStyle(color: c.mu))),
        Text(v, style: TextStyle(color: c.tx, fontWeight: FontWeight.w700))
      ]));

  Widget _body(BuildContext c) {
    final p = store.db['profile'];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      h2(c, 'بياناتي'),
      card(
          c,
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (p is Map) ...[
              _line(c, 'السن', '${num0(p['age']).round()}'),
              _line(c, 'الطول', '${num0(p['h']).round()} سم'),
              _line(c, 'الوزن في الحاسبة', '${_n(p['w'])} كجم'),
              _line(c, 'الهدف', _goalName[p['goal']] ?? '—'),
            ] else
              Text('لسه ما دخلتش بياناتك.', style: TextStyle(color: c.mu)),
            gap(10),
            btn(c, p is Map ? 'عدّل بياناتي' : 'دخّل بياناتي', () => Navigator.push(c, MaterialPageRoute(builder: (_) => const GoalCalcPage())), ghost: true, i: Icons.edit),
          ])),
    ]);
  }

  Future<void> _setTarget(BuildContext c) async {
    final ctl = TextEditingController(text: store.db['targetKg'] == null ? '' : '${store.db['targetKg']}');
    final v = await showDialog<String>(
        context: c,
        builder: (d) => AlertDialog(title: const Text('الوزن المستهدف (كجم)'), content: field(d, ctl, 'مثلًا 75', nm: true), actions: [
              TextButton(onPressed: () => Navigator.pop(d), child: const Text('إلغاء')),
              TextButton(onPressed: () => Navigator.pop(d, ctl.text), child: const Text('حفظ'))
            ]));
    if (v == null) return;
    final n = toNum(v);
    if (n == null || n < 30 || n > 300) {
      if (c.mounted) ScaffoldMessenger.of(c).showSnackBar(const SnackBar(content: Text('اكتب وزن بين 30 و 300 كجم')));
      return;
    }
    store.db['targetKg'] = n;
    store.touch();
  }

  Widget _target(BuildContext c) {
    final t = store.db['targetKg'];
    final log = [...(store.db['body'] as List)]..sort((a, b) => '${a['date']}'.compareTo('${b['date']}'));
    var status = 'سجّل وزنك في صفحة التقدم عشان نحسب الفرق.';
    if (t != null && log.isNotEmpty) {
      final diff = num0(log.last['kg']) - num0(t);
      status = diff.abs() < .05 ? 'وصلت لوزنك المستهدف.' : 'آخر وزن ${_n(log.last['kg'])} كجم، فاضل ${diff.abs().toStringAsFixed(1)} كجم ${diff > 0 ? 'تنزلهم' : 'تزودهم'}.';
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      h2(c, 'وزني المستهدف'),
      card(
          c,
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _line(c, 'المستهدف', t == null ? 'مش محدد' : '${_n(t)} كجم'),
            if (t != null) Text(status, style: TextStyle(color: c.mu, height: 1.6)),
            gap(10),
            btn(c, 'حدّد الوزن', () => _setTarget(c), ghost: true, i: Icons.flag_outlined),
          ])),
    ]);
  }

  Widget _summary(BuildContext c) {
    final days = store.sets.map((s) => s['date']).toSet().length;
    final vol = store.sets.fold(0.0, (t, s) => t + num0(s['w']) * num0(s['r']));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      h2(c, 'ملخص تمريني'),
      card(
          c,
          Column(children: [
            _line(c, 'أيام التمرين', '$days'),
            _line(c, 'المجموعات', '${store.sets.length}'),
            _line(c, 'إجمالي الحمل', '${vol.round()} كجم'),
            _line(c, 'أطول سلسلة أيام', '${store.bestStreak()}'),
          ])),
    ]);
  }
}

/// إعدادات التمرين والعرض داخل نافذة الإعدادات.
Widget prefSettings(BuildContext c) {
  Widget label(String t) => Padding(padding: const EdgeInsets.only(top: 14, bottom: 6), child: Text(t, style: TextStyle(color: c.mu)));
  void set(String k, Object v) {
    store.db[k] = v;
    store.touch();
  }

  return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    label('الراحة الافتراضية بين المجموعات'),
    chipsWrap([
      for (final s in const [60, 90, 120, 180, 0]) pill(c, s == 0 ? 'بدون مؤقت' : '$s ث', restPref == s, () => set('restDef', s))
    ]),
    label('حجم الخط'),
    chipsWrap([
      for (final x in const {1.0: 'عادي', 1.1: 'كبير', 1.2: 'أكبر'}.entries) pill(c, x.value, textScalePref == x.key, () => set('textScale', x.key))
    ]),
    label('الشاشة أثناء التمرين المباشر'),
    chipsWrap([
      pill(c, 'تفضل صاحية', keepAwakePref, () => set('awake', true)),
      pill(c, 'حسب الموبايل', !keepAwakePref, () => set('awake', false))
    ]),
  ]);
}
