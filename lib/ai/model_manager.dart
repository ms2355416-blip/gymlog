import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'free_space.dart';
import 'model_spec.dart';

enum ModelStatus { unknown, missing, partial, downloading, verifying, ready, corrupt, incompatible }

Future<String> hashFile(String path) => Isolate.run(() async => (await sha256.bind(File(path).openRead()).first).toString());

/// يدير ملف النموذج داخل مساحة التطبيق الدائمة (ليست cache)، فيبقى بعد تحديث التطبيق.
class ModelManager extends ChangeNotifier {
  ModelManager({Future<Directory> Function()? baseDir, http.Client Function()? client, int? Function(String)? free, this.builtin = ModelSpec.builtin})
      : _baseDir = baseDir ?? getApplicationSupportDirectory,
        _client = client ?? http.Client.new,
        _free = free ?? freeBytes;

  final Future<Directory> Function() _baseDir;
  final http.Client Function() _client;
  final int? Function(String) _free;
  final ModelSpec builtin;

  ModelStatus status = ModelStatus.unknown;
  ModelSpec? installed, custom;
  String message = '';
  double progress = 0;
  bool _cancel = false, _busy = false;
  Future<void>? _refreshing;
  late Directory _dir;

  /// النسخة المعروضة للتنزيل (من الإعدادات أو المدمجة).
  ModelSpec get target => custom ?? builtin;
  bool get busy => _busy;
  bool get updateAvailable => installed != null && installed!.sha256 != target.sha256;
  String? get modelPath => status == ModelStatus.ready && installed != null ? '${_dir.path}/${installed!.localName}' : null;

  File get _manifest => File('${_dir.path}/manifest.json');
  File get _customFile => File('${_dir.path}/custom.json');
  File _final(ModelSpec s) => File('${_dir.path}/${s.localName}');
  File _part(ModelSpec s) => File('${_dir.path}/${s.localName}.part');

  void _set(ModelStatus s, [String m = '']) {
    status = s;
    message = m;
    notifyListeners();
  }

  Future<void> _open() async {
    _dir = Directory('${(await _baseDir()).path}/models');
    await _dir.create(recursive: true);
  }

  Future<Map<String, dynamic>?> _readJson(File f) async {
    try {
      return await f.exists() ? jsonDecode(await f.readAsString()) as Map<String, dynamic> : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> _writeJson(File f, Object o) async {
    final t = File('${f.path}.tmp');
    await t.writeAsString(jsonEncode(o), flush: true);
    await t.rename(f.path);
  }

  Future<bool> _isGguf(File f) async {
    final raf = await f.open();
    try {
      final b = await raf.read(8);
      if (b.length < 8 || String.fromCharCodes(b.sublist(0, 4)) != 'GGUF') return false;
      final v = ByteData.sublistView(b, 4, 8).getUint32(0, Endian.little);
      return v == 2 || v == 3;
    } finally {
      await raf.close();
    }
  }

  /// يُستدعى عند فتح التطبيق. لا ينزّل أي شيء.
  Future<void> refresh({bool fullCheck = false}) => _refreshing ??= _refresh(fullCheck).whenComplete(() => _refreshing = null);

  Future<void> _refresh(bool fullCheck) async {
    if (_busy) return;
    try {
      await _open();
      final c = await _readJson(_customFile);
      custom = c == null ? null : ModelSpec.fromJson(c);
      final m = await _readJson(_manifest);
      installed = m == null ? null : ModelSpec.fromJson(m['spec'] as Map<String, dynamic>);
      // ملف كامل موجود بدون manifest (انقطاع بعد التنزيل): تبنّاه بعد التحقق.
      var spec = installed;
      if (spec == null && await _final(target).exists()) spec = target;
      if (spec == null || !await _final(spec).exists()) {
        installed = null;
        final part = _part(target);
        if (await part.exists()) {
          progress = await part.length() / target.fileSize;
          return _set(ModelStatus.partial);
        }
        return _set(ModelStatus.missing);
      }
      installed = spec;
      final f = _final(spec);
      final st = await f.stat();
      if (st.size != spec.fileSize || !await _isGguf(f)) return _set(ModelStatus.corrupt, 'الملف ناقص أو مش GGUF سليم.');
      if (spec.minEngine > ModelSpec.engineAbi) return _set(ModelStatus.incompatible, 'النموذج محتاج إصدار أحدث من التطبيق.');
      // البصمة الكاملة لـ2.5GB تُحسب فقط لو الملف اتغير منذ آخر تحقق أو بطلب المستخدم.
      final same = m != null && m['mtime'] == st.modified.millisecondsSinceEpoch;
      if (fullCheck || !same) {
        _set(ModelStatus.verifying);
        if (await hashFile(f.path) != spec.sha256) return _set(ModelStatus.corrupt, 'بصمة SHA-256 مش مطابقة.');
        await _saveInstalled(spec);
      }
      _set(ModelStatus.ready);
    } catch (e) {
      _set(ModelStatus.unknown, 'تعذر فحص النموذج: $e');
    }
  }

  Future<void> _saveInstalled(ModelSpec s) async => _writeJson(_manifest, {'spec': s.toJson(), 'mtime': (await _final(s).stat()).modified.millisecondsSinceEpoch});

  Future<String?> setCustom(ModelSpec? s) async {
    if (_busy) return 'استنى لما التنزيل يخلص أو الغيه.';
    final err = s?.validate();
    if (err != null) return err;
    await _open();
    if (s == null) {
      if (await _customFile.exists()) await _customFile.delete();
    } else {
      await _writeJson(_customFile, s.toJson());
    }
    await refresh();
    return null;
  }

  void cancel() => _cancel = true;

  /// يُستدعى فقط بعد موافقة المستخدم. النسخة القديمة تظل حتى تنجح الجديدة.
  Future<void> download() async {
    if (_busy) return;
    await refresh();
    if (_busy) return; // ضغطتين ورا بعض
    final spec = target;
    final old = installed;
    final oldReady = status == ModelStatus.ready;
    if (oldReady && old!.sha256 == spec.sha256) return;
    _busy = true;
    _cancel = false;
    http.Client? client;
    // لو فشل تحديث، النسخة القديمة تفضل شغالة.
    void fail(ModelStatus s, String m) {
      _set(oldReady ? ModelStatus.ready : s, m);
    }
    try {
      final part = _part(spec);
      var have = await part.exists() ? await part.length() : 0;
      if (have > spec.fileSize) {
        await part.delete();
        have = 0;
      }
      final free = _free(_dir.path);
      final need = spec.fileSize - have + 200 * 1024 * 1024;
      if (free != null && free < need) {
        return fail(have > 0 ? ModelStatus.partial : ModelStatus.missing, 'المساحة مش كفاية: محتاج ${(need / 1e9).toStringAsFixed(1)} GB والمتاح ${(free / 1e9).toStringAsFixed(1)} GB.');
      }
      progress = have / spec.fileSize;
      _set(ModelStatus.downloading);
      if (have < spec.fileSize) {
        client = _client();
        final req = http.Request('GET', Uri.parse(spec.downloadUrl));
        if (have > 0) req.headers['Range'] = 'bytes=$have-';
        final res = await client.send(req).timeout(const Duration(seconds: 30));
        if (res.statusCode == 200) {
          have = 0; // السيرفر تجاهل الاستكمال
        } else if (res.statusCode != 206 || !(res.headers['content-range'] ?? '').startsWith('bytes $have-')) {
          return fail(have > 0 ? ModelStatus.partial : ModelStatus.missing, 'السيرفر رد بـ ${res.statusCode}.');
        }
        final sink = part.openWrite(mode: have > 0 ? FileMode.append : FileMode.write);
        var shown = DateTime.now();
        try {
          await for (final chunk in res.stream.timeout(const Duration(seconds: 30))) {
            if (_cancel) break;
            have += chunk.length;
            if (have > spec.fileSize) throw const FormatException('oversize');
            sink.add(chunk);
            await sink.flush(); // يمنع تكدس الملف في الذاكرة
            if (DateTime.now().difference(shown).inMilliseconds > 500) {
              shown = DateTime.now();
              progress = have / spec.fileSize;
              notifyListeners();
            }
          }
        } finally {
          await sink.close();
        }
      }
      if (_cancel) return fail(ModelStatus.partial, 'التنزيل وقف. تقدر تكمله.');
      if (await part.length() != spec.fileSize) return fail(ModelStatus.partial, 'التنزيل ما اكتملش. اضغط استكمال.');
      _set(ModelStatus.verifying);
      if (await hashFile(part.path) != spec.sha256 || !await _isGguf(part)) {
        await part.delete();
        return fail(ModelStatus.missing, 'الملف المنزّل فشل في التحقق واتحذف.');
      }
      await part.rename(_final(spec).path);
      await _saveInstalled(spec);
      installed = spec;
      // الحذف آخر خطوة، بعد نجاح الجديد.
      if (old != null && old.localName != spec.localName && await _final(old).exists()) await _final(old).delete();
      _set(ModelStatus.ready);
    } on FormatException {
      if (await _part(spec).exists()) await _part(spec).delete();
      fail(ModelStatus.missing, 'حجم الملف أكبر من المتوقع. اتحذف الملف الناقص.');
    } catch (_) {
      final has = await _part(spec).exists();
      fail(has ? ModelStatus.partial : ModelStatus.missing, 'الاتصال انقطع. تقدر تكمل من نفس النقطة.');
    } finally {
      client?.close();
      _busy = false;
      notifyListeners();
    }
  }

  /// حذف بطلب المستخدم فقط.
  Future<void> delete() async {
    if (_busy) return;
    await _open();
    await for (final f in _dir.list()) {
      if (f is File && f.path != _customFile.path) await f.delete();
    }
    installed = null;
    progress = 0;
    _set(ModelStatus.missing);
  }
}

final modelManager = ModelManager();
