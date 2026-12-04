import 'dart:convert';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'store.dart';
import 'ui.dart';

// المفتاح بيتحط وقت البناء من GitHub Secret باسم WORKOUTX_KEY (مش مكتوب في الكود)
const wxKey = String.fromEnvironment('WORKOUTX_KEY');
const _base = 'https://api.workoutxapp.com';

/// بيدوّر على أنيميشن التمرين في WorkoutX (بالاسم الإنجليزي) ويحفظ النتيجة للأبد
/// عشان ما نصرفش من حد الـ 500 طلب شهريًا.
Future<String?> wxGifFor(String en) async {
  final key = 'wx:gif:${en.toLowerCase()}';
  final cached = store.sp.getString(key);
  if (cached != null) return cached.isEmpty ? null : cached;
  final q = Uri.encodeComponent(en.toLowerCase());
  final forms = ['$_base/v1/exercises/name/$q', '$_base/exercises/name/$q', '$_base/v1/exercises?name=$q&limit=10'];
  final start = store.sp.getInt('wx:form') ?? 0;
  var netErr = false;
  for (var k = 0; k < forms.length; k++) {
    final i = (start + k) % forms.length;
    try {
      final r = await http.get(Uri.parse(forms[i]), headers: {'X-WorkoutX-Key': wxKey, 'Accept': 'application/json'});
      if (r.statusCode == 429) throw Exception('rate-limit');
      if (r.statusCode == 401 || r.statusCode == 403) throw Exception('bad-key');
      if (r.statusCode != 200) continue;
      final d = jsonDecode(r.body);
      dynamic list = d;
      if (d is Map) list = d['data'] ?? d['exercises'] ?? d['results'] ?? d['items'] ?? (d.containsKey('gifUrl') ? [d] : []);
      if (list is! List || list.isEmpty) continue;
      Map? pick;
      for (final x in list) {
        if (x is Map && '${x['name']}'.toLowerCase() == en.toLowerCase()) {
          pick = x;
          break;
        }
      }
      if (pick == null && list.first is Map) pick = list.first as Map;
      final url = pick == null ? null : (pick['gifUrl'] ?? pick['gif_url'] ?? pick['gif']);
      if (url is String && url.isNotEmpty) {
        store.sp.setString(key, url);
        store.sp.setInt('wx:form', i);
        return url;
      }
    } catch (e) {
      final s = '$e';
      if (s.contains('rate-limit') || s.contains('bad-key')) rethrow;
      netErr = true;
    }
  }
  if (!netErr) store.sp.setString(key, '');
  return null;
}

class WxGif extends StatefulWidget {
  final String en;
  const WxGif(this.en, {super.key});
  @override
  State<WxGif> createState() => _WG();
}

class _WG extends State<WxGif> {
  late Future<String?> f = wxGifFor(widget.en);

  Widget box(BuildContext c, Widget ch) => Container(
      height: 290,
      width: double.infinity,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: c.c2, borderRadius: BorderRadius.circular(16)),
      child: ch);

  @override
  Widget build(BuildContext c) {
    if (wxKey.isEmpty) {
      return box(c, Text('مفتاح WorkoutX مش مفعّل في النسخة دي.\nضيف secret باسم WORKOUTX_KEY في GitHub وابني من جديد.', textAlign: TextAlign.center, style: TextStyle(color: c.mu)));
    }
    return FutureBuilder<String?>(
        future: f,
        builder: (ctx, s) {
          if (s.connectionState != ConnectionState.done) return box(c, const CircularProgressIndicator());
          if (s.hasError) {
            final m = '${s.error}';
            final t = m.contains('rate-limit') ? 'وصلت للحد المسموح من الطلبات (500 في الشهر و30 في الدقيقة). جرّب بعد شوية.' : m.contains('bad-key') ? 'المفتاح مش مقبول. راجع WORKOUTX_KEY.' : 'تعذّر الاتصال.';
            return box(c, Column(mainAxisSize: MainAxisSize.min, children: [Text(t, textAlign: TextAlign.center, style: TextStyle(color: c.mu)), gap(10), btn(c, 'إعادة المحاولة', () => setState(() => f = wxGifFor(widget.en)), ghost: true)]));
          }
          final url = s.data;
          if (url == null) return box(c, Text('مفيش أنيميشن للتمرين ده في WorkoutX. استخدم المجسم 3D.', textAlign: TextAlign.center, style: TextStyle(color: c.mu)));
          return Column(children: [
            Container(
                height: 290,
                width: double.infinity,
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
                child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: CachedNetworkImage(
                        imageUrl: url,
                        httpHeaders: const {'X-WorkoutX-Key': wxKey},
                        fit: BoxFit.contain,
                        placeholder: (_, __) => const Center(child: CircularProgressIndicator()),
                        errorWidget: (_, __, ___) => Center(child: Text('تعذّر تحميل الصورة', style: TextStyle(color: c.mu)))))),
            gap(4),
            Text('المصدر: WorkoutX • محفوظة على الجهاز بعد أول مرة', style: TextStyle(fontSize: 12, color: c.mu))
          ]);
        });
  }
}
