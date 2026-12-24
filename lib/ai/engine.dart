import 'package:llamadart/llamadart.dart';

/// الملف الوحيد الذي يلمس مكتبة llamadart. CPU فقط على Mali.
class LlmEngine {
  LlamaEngine? _e;
  String? _path;
  bool busy = false, _stopped = false;

  Future<void> _load(String path) async {
    if (_e != null && _path == path) return;
    await _dispose();
    final e = LlamaEngine(LlamaBackend());
    try {
      await e.loadModel(path,
          modelParams: const ModelParams(contextSize: 2048, gpuLayers: 0, preferredBackend: GpuBackend.cpu, numberOfThreads: 4));
    } catch (_) {
      await e.dispose();
      rethrow;
    }
    _e = e;
    _path = path;
  }

  /// Gemma 3 ليس له دور system، فالتعليمات داخل رسالة المستخدم.
  Stream<String> reply(String modelPath, String prompt, {int maxTokens = 350, double temp = 0.4}) async* {
    if (busy) throw StateError('busy');
    busy = true;
    _stopped = false;
    try {
      await _load(modelPath);
      final chunks = _e!.create(
        [LlamaChatMessage.fromText(role: LlamaChatRole.user, text: prompt)],
        params: GenerationParams(maxTokens: maxTokens, temp: temp),
      );
      await for (final c in chunks) {
        if (_stopped) break;
        final t = c.choices.first.delta.content;
        if (t != null && t.isNotEmpty) yield t;
      }
    } finally {
      busy = false;
    }
  }

  void stop() {
    _stopped = true; // يغطي الإيقاف قبل ما التوليد يبدأ فعلًا
    _e?.cancelGeneration();
  }

  /// يوقف أي توليد وينتظره قبل تحرير الذاكرة.
  Future<void> unload() async {
    if (busy) stop();
    while (busy) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    await _dispose();
  }

  Future<void> _dispose() async {
    final e = _e;
    _e = null;
    _path = null;
    await e?.dispose();
  }
}

final llm = LlmEngine();
