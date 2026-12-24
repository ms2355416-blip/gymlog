import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../ui.dart';
import 'engine.dart';
import 'model_manager.dart';
import 'model_spec.dart';

class ModelPage extends StatefulWidget {
  const ModelPage({super.key});
  @override
  State<ModelPage> createState() => _MP();
}

class _MP extends State<ModelPage> {
  @override
  void initState() {
    super.initState();
    modelManager.refresh();
  }

  Future<bool> _confirm(String title, String body, String ok) async =>
      await showDialog<bool>(
          context: context,
          builder: (d) => AlertDialog(title: Text(title), content: Text(body), actions: [
                TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('إلغاء')),
                TextButton(onPressed: () => Navigator.pop(d, true), child: Text(ok))
              ])) ??
      false;

  Future<void> _download() async {
    final s = modelManager.target;
    if (await _confirm('تنزيل النموذج', 'الحجم ${(s.fileSize / 1e9).toStringAsFixed(2)} GB. يفضّل Wi-Fi والشاحن. الشاشة هتفضل مفتوحة، ولو خرجت من التطبيق ممكن يقف وتكمله بعدين.\n\nبالتنزيل أنت بتوافق على شروط استخدام Gemma.', 'أوافق ونزّل')) {
      await modelManager.download();
    }
  }

  Future<void> _edit() async {
    final s = modelManager.target;
    final url = TextEditingController(text: s.downloadUrl);
    final size = TextEditingController(text: '${s.fileSize}');
    final sha = TextEditingController(text: s.sha256);
    Widget f(TextEditingController c, String l) => TextField(controller: c, textDirection: TextDirection.ltr, decoration: InputDecoration(labelText: l));
    final act = await showDialog<String>(
        context: context,
        builder: (d) => AlertDialog(
                title: const Text('مصدر النموذج'),
                content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [f(url, 'الرابط (https)'), f(size, 'الحجم بالبايت'), f(sha, 'SHA-256')])),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(d, 'reset'), child: const Text('الافتراضي')),
                  TextButton(onPressed: () => Navigator.pop(d, 'save'), child: const Text('حفظ'))
                ]));
    if (act == null) return;
    String? err;
    if (act == 'reset') {
      err = await modelManager.setCustom(null);
    } else {
      final u = Uri.tryParse(url.text.trim());
      final h = sha.text.trim().toLowerCase();
      err = await modelManager.setCustom(ModelSpec(
          modelId: 'custom',
          modelVersion: h.length >= 8 ? h.substring(0, 8) : h,
          fileName: u != null && u.pathSegments.isNotEmpty ? u.pathSegments.last : '',
          fileSize: int.tryParse(size.text.trim()) ?? 0,
          sha256: h,
          downloadUrl: url.text.trim()));
    }
    if (err != null && mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
  }

  @override
  Widget build(BuildContext c) => Scaffold(
      appBar: AppBar(title: const Text('نموذج الذكاء الاصطناعي')),
      body: ListenableBuilder(
          listenable: modelManager,
          builder: (ctx, _) {
            final m = modelManager;
            const names = {
              ModelStatus.unknown: 'غير معروف',
              ModelStatus.missing: 'مش منزّل',
              ModelStatus.partial: 'تنزيل غير مكتمل',
              ModelStatus.downloading: 'جاري التنزيل',
              ModelStatus.verifying: 'جاري التحقق من الملف',
              ModelStatus.ready: 'جاهز ✓',
              ModelStatus.corrupt: 'الملف تالف',
              ModelStatus.incompatible: 'غير متوافق',
            };
            final shown = m.installed ?? m.target;
            return ListView(padding: const EdgeInsets.all(14), children: [
              card(
                  c,
                  Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('الحالة: ${names[m.status]}', style: TextStyle(fontWeight: FontWeight.w800, color: c.tx)),
                    Text('${shown.modelId} • ${shown.modelVersion}\n${(shown.fileSize / 1e9).toStringAsFixed(2)} GB', style: TextStyle(color: c.mu)),
                    if (m.status == ModelStatus.downloading) ...[gap(8), LinearProgressIndicator(value: m.progress), Text('${(m.progress * 100).toStringAsFixed(1)}%', style: TextStyle(color: c.mu))],
                    if (m.status == ModelStatus.verifying) ...[gap(8), const LinearProgressIndicator()],
                    if (m.message.isNotEmpty) Text(m.message, style: const TextStyle(color: kWarn)),
                  ])),
              if (m.status == ModelStatus.downloading)
                btn(c, 'إيقاف مؤقت', m.cancel, ghost: true, i: Icons.pause)
              else if (!m.busy && m.status != ModelStatus.verifying) ...[
                if (m.status != ModelStatus.ready) btn(c, m.status == ModelStatus.partial ? 'استكمال التنزيل' : 'تنزيل النموذج', _download, i: Icons.download),
                if (m.status == ModelStatus.ready && m.updateAvailable) btn(c, 'تحديث اختياري للنموذج', _download, i: Icons.upgrade),
                if (m.installed != null) ...[
                  gap(8),
                  btn(c, 'فحص كامل للملف', () => m.refresh(fullCheck: true), ghost: true, i: Icons.verified_outlined),
                ],
                if (m.installed != null || m.status == ModelStatus.partial) ...[
                  gap(8),
                  btn(c, 'حذف النموذج', () async {
                    if (await _confirm('حذف النموذج', 'هتحتاج تنزله تاني لو عايزه.', 'احذف')) {
                      await llm.unload();
                      await m.delete();
                    }
                  }, ghost: true, i: Icons.delete_outline),
                ],
                gap(8),
                btn(c, 'تغيير مصدر النموذج', _edit, ghost: true, i: Icons.link),
              ],
              TextButton(onPressed: () => launchUrl(Uri.parse('https://ai.google.dev/gemma/terms'), mode: LaunchMode.externalApplication), child: const Text('شروط استخدام Gemma')),
            ]);
          }));
}
