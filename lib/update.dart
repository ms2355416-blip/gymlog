import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'ui.dart';

const updateRepo = String.fromEnvironment('UPDATE_REPO'); // owner/repo من الـ workflow
const buildOffset = 1000; // versionCode = 1000 + رقم تشغيل الـ workflow

class Release {
  final int code;
  final String name, notes, url;
  Release(this.code, this.name, this.notes, this.url);
}

/// يقرأ رد GitHub releases/latest. null لو الشكل غير متوقع.
Release? parseRelease(Object? j, String repo) {
  if (j is! Map) return null;
  final m = RegExp(r'^build-(\d+)$').firstMatch('${j['tag_name']}');
  final url = '${j['html_url']}';
  // الرابط الرسمي فقط: صفحة الإصدار في نفس المستودع.
  if (m == null || !url.startsWith('https://github.com/$repo/releases/')) return null;
  return Release(buildOffset + int.parse(m.group(1)!), '${j['name']}', '${j['body'] ?? ''}', url);
}

class UpdatePage extends StatefulWidget {
  const UpdatePage({super.key});
  @override
  State<UpdatePage> createState() => _UP();
}

class _UP extends State<UpdatePage> {
  String current = '…', msg = 'جاري الفحص…';
  Release? rel;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    var m = 'تعذر فحص التحديثات. اتأكد من الإنترنت.';
    Release? found;
    var code = 0;
    try {
      final info = await PackageInfo.fromPlatform();
      code = int.tryParse(info.buildNumber) ?? 0;
      current = '${info.version} ($code)';
      if (updateRepo.isEmpty) {
        m = 'النسخة دي مبنية من غير عنوان المستودع.';
      } else {
        final r = await http.get(Uri.parse('https://api.github.com/repos/$updateRepo/releases/latest'), headers: {'Accept': 'application/vnd.github+json'}).timeout(const Duration(seconds: 20));
        if (r.statusCode == 200) {
          found = parseRelease(jsonDecode(utf8.decode(r.bodyBytes)), updateRepo);
          if (found != null) m = found.code > code ? 'فيه إصدار جديد' : 'أنت على أحدث إصدار ✓';
        } else if (r.statusCode == 404) {
          m = 'مفيش إصدارات منشورة، أو المستودع خاص.';
        }
      }
    } catch (_) {}
    if (mounted) {
      setState(() {
        msg = m;
        rel = found != null && found.code > code ? found : null;
      });
    }
  }

  @override
  Widget build(BuildContext c) => Scaffold(
      appBar: AppBar(title: const Text('تحديث التطبيق')),
      body: ListView(padding: const EdgeInsets.all(14), children: [
        card(c, Text('إصدارك: $current\n$msg', style: TextStyle(color: c.tx, height: 1.7))),
        if (rel != null) ...[
          card(c, Text('${rel!.name} (${rel!.code})\n\n${rel!.notes}', style: TextStyle(color: c.tx, height: 1.6))),
          btn(c, 'فتح صفحة التحديث الرسمية', () => launchUrl(Uri.parse(rel!.url), mode: LaunchMode.externalApplication), i: Icons.open_in_new),
          gap(8),
          Text('ثبّت الـ APK فوق التطبيق الحالي، من غير ما تمسحه.', style: TextStyle(color: c.mu)),
        ]
      ]));
}
