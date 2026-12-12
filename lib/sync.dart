import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'foodsearch.dart' show registerCustomFoods;
import 'store.dart';
import 'ui.dart';

/// مزامنة سحابية اختيارية عبر Gist خاص في حسابك على GitHub (من غير سيرفر).
/// - مش بتشتغل إلا بعد ما إنت تحط التوكن بنفسك.
/// - الدمج بيضيف السجلات الناقصة من الجهازين (مش بيمسح حاجة محليًا).
/// - الحذف مش بيتزامن: لو حذفت سجل على جهاز وهو موجود على التاني، هيرجع.
/// - الداتا غير مشفّرة، والـ Gist الخاص بيتفتح فقط لمن يملك الرابط/التوكن.
const _file = 'gymlog.json', _desc = 'Gym Log sync';
const _skip = {'photos', 'live', 'restAsked', 'progMig', 'onboarded'};

Map<String, String> _h(String t) => {'Authorization': 'Bearer $t', 'Accept': 'application/vnd.github+json', 'X-GitHub-Api-Version': '2022-11-28', 'User-Agent': 'gymlog-app'};

String _id(dynamic x) => (x is Map && x['id'] != null) ? 'i${x['id']}' : jsonEncode(x);

String _payload() => jsonEncode({for (final e in store.db.entries) if (!_skip.contains(e.key)) e.key: e.value});

/// يدمج بيانات الجهاز التاني في المحلي. يرجع عدد السجلات المضافة.
int mergeRemote(Map remote) {
  var added = 0;
  remote.forEach((k, rv) {
    if (_skip.contains(k)) return;
    final lv = store.db[k];
    if (rv is List) {
      final List local = lv is List ? lv : [];
      final seen = <String>{for (final x in local) _id(x)};
      for (final x in rv) {
        if (!seen.add(_id(x))) continue;
        // الجداول القديمة المرحّلة: لا نكررها لو نفس الاسم موجود
        if (k == 'programs' && x is Map && '${x['name']}'.contains('(قديم)') && local.any((p) => p is Map && p['name'] == x['name'])) continue;
        local.add(x);
        added++;
      }
      if (lv is! List) store.db[k] = local;
    } else if (rv is Map) {
      if (lv is Map) {
        rv.forEach((a, b) {
          if (!lv.containsKey(a)) {
            lv[a] = b;
            added++;
          }
        });
      } else if (lv == null) {
        store.db[k] = rv;
      }
    } else if (lv == null) {
      store.db[k] = rv;
    }
  });
  return added;
}

Future<String?> _find(String tok) async {
  final r = await http.get(Uri.parse('https://api.github.com/gists?per_page=100'), headers: _h(tok)).timeout(const Duration(seconds: 20));
  if (r.statusCode != 200) return null;
  final l = jsonDecode(r.body);
  if (l is! List) return null;
  for (final g in l) {
    if (g is Map && g['description'] == _desc && g['files'] is Map && (g['files'] as Map).containsKey(_file)) return '${g['id']}';
  }
  return null;
}

Future<String> syncNow() async {
  final sp = store.sp;
  final tok = sp.getString('syncTok');
  if (tok == null || tok.isEmpty) return 'اكتب التوكن الأول.';
  try {
    var id = sp.getString('syncGist') ?? await _find(tok);
    var added = 0;
    if (id != null) {
      final r = await http.get(Uri.parse('https://api.github.com/gists/$id'), headers: _h(tok)).timeout(const Duration(seconds: 20));
      if (r.statusCode == 401 || r.statusCode == 403) return 'التوكن غير صالح أو منتهي أو ما فيهوش صلاحية gist.';
      if (r.statusCode == 404) {
        id = null;
        await sp.remove('syncGist');
      } else if (r.statusCode != 200) {
        return 'GitHub رد بخطأ (${r.statusCode}). بياناتك المحلية سليمة.';
      } else {
        final fs = (jsonDecode(r.body) as Map)['files'];
        final f = fs is Map ? fs[_file] : null;
        if (f is Map) {
          var content = '${f['content'] ?? ''}';
          if (f['truncated'] == true && f['raw_url'] != null) {
            final rr = await http.get(Uri.parse('${f['raw_url']}'), headers: _h(tok)).timeout(const Duration(seconds: 40));
            if (rr.statusCode == 200) content = utf8.decode(rr.bodyBytes);
          }
          final remote = content.isEmpty ? null : jsonDecode(content);
          if (remote is Map) {
            await sp.setString('db.preSync', jsonEncode(store.db)); // نسخة أمان قبل أول دمج
            added = mergeRemote(remote);
          }
        }
      }
    }
    final files = {_file: {'content': _payload()}};
    final http.Response w = id == null
        ? await http.post(Uri.parse('https://api.github.com/gists'), headers: {..._h(tok), 'Content-Type': 'application/json'}, body: jsonEncode({'description': _desc, 'public': false, 'files': files})).timeout(const Duration(seconds: 60))
        : await http.patch(Uri.parse('https://api.github.com/gists/$id'), headers: {..._h(tok), 'Content-Type': 'application/json'}, body: jsonEncode({'files': files})).timeout(const Duration(seconds: 60));
    if (w.statusCode != 200 && w.statusCode != 201) return 'الرفع فشل (${w.statusCode}). بياناتك المحلية سليمة.';
    if (id == null) await sp.setString('syncGist', '${(jsonDecode(w.body) as Map)['id']}');
    registerCustomFoods();
    store.touch();
    await sp.setInt('syncAt', DateTime.now().millisecondsSinceEpoch + 1);
    return added > 0 ? 'تمت المزامنة ✓ اتضاف $added سجل من الجهاز التاني.' : 'تمت المزامنة ✓ مفيش جديد من الجهاز التاني.';
  } catch (_) {
    return 'مفيش اتصال أو حصلت مشكلة. بياناتك المحلية سليمة وهتتزامن لما الإنترنت يرجع.';
  }
}

/// مزامنة تلقائية صامتة عند فتح التطبيق (لو مفعّلة ومرّ أكتر من 15 دقيقة).
Future<void> syncMaybe() async {
  final sp = store.sp;
  if (sp.getBool('syncAuto') != true || (sp.getString('syncTok') ?? '').isEmpty) return;
  final last = sp.getInt('syncAt') ?? 0;
  if (DateTime.now().millisecondsSinceEpoch - last < 15 * 60000) return;
  await syncNow();
}

class SyncPage extends StatefulWidget {
  const SyncPage({super.key});
  @override
  State<SyncPage> createState() => _SYS();
}

class _SYS extends State<SyncPage> {
  final tok = TextEditingController();
  bool busy = false;
  String msg = '';

  @override
  void initState() {
    super.initState();
    tok.text = store.sp.getString('syncTok') ?? '';
  }

  @override
  void dispose() {
    tok.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    final t = tok.text.trim();
    if (t.isEmpty) {
      setState(() => msg = 'اكتب التوكن الأول.');
      return;
    }
    await store.sp.setString('syncTok', t);
    setState(() {
      busy = true;
      msg = '';
    });
    final r = await syncNow();
    if (mounted) {
      setState(() {
        busy = false;
        msg = r;
      });
    }
  }

  @override
  Widget build(BuildContext c) {
    final at = store.sp.getInt('syncAt') ?? 0;
    final connected = (store.sp.getString('syncTok') ?? '').isNotEmpty;
    final dirty = connected && store.changedAt > at + 2000;
    String ago() {
      if (at == 0) return 'ما اتزامنش لسه';
      final m = ((DateTime.now().millisecondsSinceEpoch - at) / 60000).round();
      return m < 1 ? 'دلوقتي' : (m < 60 ? 'من $m دقيقة' : (m < 1440 ? 'من ${m ~/ 60} ساعة' : 'من ${m ~/ 1440} يوم'));
    }

    return Scaffold(
        appBar: AppBar(title: const Text('المزامنة السحابية')),
        body: ListView(padding: const EdgeInsets.all(14), children: [
          card(c, Text('بتحفظ نسخة من بياناتك (تمارين، أكل، برامج، أطعمتك…) في Gist خاص على حسابك في GitHub، وتزامنها بين أجهزتك. مفيش حاجة بتترفع إلا بعد ما تحط التوكن وتضغط مزامنة. البيانات غير مشفّرة، فما تشاركش التوكن ولا رابط الـ Gist مع حد. صور التقدم مش بتترفع. الحذف مش بيتزامن: أي سجل حذفته على جهاز وهو موجود على التاني هيرجع.', style: TextStyle(color: c.mu, height: 1.6, fontSize: 13))),
          h2(c, 'خطوات الربط'),
          Text('1) في GitHub: Settings ← Developer settings ← Personal access tokens ← Tokens (classic) ← Generate new token.\n2) اختار صلاحية gist فقط، وانسخ التوكن.\n3) الصقه هنا واضغط «مزامنة الآن». على جهازك التاني كرر نفس الخطوات بنفس التوكن (أو نفس الحساب) وهيلاقي النسخة لوحده.', style: TextStyle(color: c.mu, height: 1.7, fontSize: 13)),
          gap(10),
          TextField(controller: tok, obscureText: true, style: TextStyle(color: c.tx), decoration: InputDecoration(hintText: 'GitHub token (ghp_…)', filled: true, fillColor: c.c2, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none))),
          gap(10),
          btn(c, busy ? 'جاري المزامنة…' : 'مزامنة الآن', busy ? () {} : _go, i: Icons.cloud_sync),
          if (msg.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text(msg, style: TextStyle(color: msg.contains('✓') ? kGood : kWarn, height: 1.5))),
          if (connected) ...[
            gap(10),
            Text('آخر مزامنة: ${ago()}${dirty ? ' • فيه تغييرات لسه ما اترفعتش' : ''}', style: TextStyle(color: dirty ? kWarn : c.mu, fontSize: 12.5)),
            SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('مزامنة تلقائية عند فتح التطبيق'),
                subtitle: const Text('مرة كل 15 دقيقة على الأكتر'),
                value: store.sp.getBool('syncAuto') == true,
                onChanged: (v) async {
                  await store.sp.setBool('syncAuto', v);
                  setState(() {});
                }),
            TextButton(
                onPressed: () async {
                  await store.sp.remove('syncTok');
                  await store.sp.remove('syncGist');
                  await store.sp.remove('syncAuto');
                  tok.clear();
                  setState(() => msg = 'اتفصلت المزامنة من الجهاز ده. النسخة على GitHub لسه موجودة، احذفها من gist.github.com لو عايز.');
                },
                child: const Text('فصل المزامنة من الجهاز ده', style: TextStyle(color: kBad)))
          ]
        ]));
  }
}
