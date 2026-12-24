import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymlog/ai/model_manager.dart';
import 'package:gymlog/ai/model_spec.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

List<int> gguf(int fill) => [71, 71, 85, 70, 3, 0, 0, 0, ...List.filled(100, fill)];
ModelSpec spec(List<int> b, String v) => ModelSpec(modelId: 'm', modelVersion: v, fileName: 'm.gguf', fileSize: b.length, sha256: sha256.convert(b).toString(), downloadUrl: 'https://example.com/m.gguf');

void main() {
  late Directory dir;
  var calls = 0;
  List<int> served = gguf(1);
  String? range;

  ModelManager mgr(ModelSpec s) => ModelManager(
      baseDir: () async => dir,
      free: (_) => null,
      builtin: s,
      client: () => MockClient((req) async {
            calls++;
            range = req.headers['Range'] ?? req.headers['range'];
            if (range == null) return http.Response.bytes(served, 200);
            final from = int.parse(RegExp(r'\d+').firstMatch(range!)!.group(0)!);
            return http.Response.bytes(served.sublist(from), 206, headers: {'content-range': 'bytes $from-${served.length - 1}/${served.length}'});
          }));

  setUp(() {
    dir = Directory.systemTemp.createTempSync('models');
    calls = 0;
    served = gguf(1);
  });
  tearDown(() => dir.deleteSync(recursive: true));

  test('بعد تحديث التطبيق: النموذج موجود ولا يُنزّل مرة أخرى', () async {
    await mgr(spec(served, '1')).download();
    expect(calls, 1);
    final after = mgr(spec(served, '1')); // تشغيل جديد على نفس التخزين
    await after.refresh();
    expect(after.status, ModelStatus.ready);
    await after.download();
    expect(calls, 1);
  });

  test('تحديث التطبيق بنموذج أحدث: القديم يظل شغالًا حتى ينجح الجديد', () async {
    final v1 = spec(served, '1');
    await mgr(v1).download();
    final next = mgr(spec(gguf(2), '2'));
    await next.refresh();
    expect(next.status, ModelStatus.ready);
    expect(next.updateAvailable, true);
    final oldPath = next.modelPath!;
    served = gguf(9); // ملف غلط
    await next.download();
    expect(next.status, ModelStatus.ready);
    expect(next.modelPath, oldPath);
    expect(File(oldPath).existsSync(), true);
    served = gguf(2);
    await next.download();
    expect(next.updateAvailable, false);
    expect(File(oldPath).existsSync(), false);
  });

  test('استكمال تنزيل ناقص بـ Range', () async {
    final s = spec(served, '1');
    Directory('${dir.path}/models').createSync(recursive: true);
    File('${dir.path}/models/${s.localName}.part').writeAsBytesSync(served.sublist(0, 40));
    final m = mgr(s);
    await m.download();
    expect(range, 'bytes=40-');
    expect(m.status, ModelStatus.ready);
    expect(File(m.modelPath!).readAsBytesSync(), served);
  });

  test('ملف اتغير بعد التحقق يُكتشف', () async {
    final s = spec(served, '1');
    final m = mgr(s);
    await m.download();
    File(m.modelPath!).writeAsBytesSync(gguf(7));
    await m.refresh(fullCheck: true);
    expect(m.status, ModelStatus.corrupt);
  });

  test('الرابط لازم https', () {
    final j = spec(served, '1').toJson()..['download_url'] = 'http://example.com/m.gguf';
    expect(ModelSpec.fromJson(jsonDecode(jsonEncode(j)) as Map<String, dynamic>).validate(), isNotNull);
    expect(ModelSpec.builtin.validate(), isNull);
  });
}
