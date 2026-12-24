/// وصف نسخة نموذج. الملف نفسه لا يدخل في APK أبدًا.
class ModelSpec {
  /// رقم توافق محرك التشغيل: ارفعه لما المحرك يدعم صيغة جديدة.
  static const engineAbi = 1;

  final String modelId, modelVersion, fileName, sha256, downloadUrl;
  final int fileSize, minEngine;

  const ModelSpec({
    required this.modelId,
    required this.modelVersion,
    required this.fileName,
    required this.fileSize,
    required this.sha256,
    required this.downloadUrl,
    this.minEngine = 1,
  });

  /// مصدر مثبت على commit محدد حتى لا يتغير الملف من تحتنا.
  static const builtin = ModelSpec(
    modelId: 'gemma-3-4b-it',
    modelVersion: 'q4_k_m-ab31416',
    fileName: 'gemma-3-4b-it-Q4_K_M.gguf',
    fileSize: 2489757856,
    sha256: '882e8d2db44dc554fb0ea5077cb7e4bc49e7342a1f0da57901c0802ea21a0863',
    downloadUrl: 'https://huggingface.co/ggml-org/gemma-3-4b-it-GGUF/resolve/ab31416aceb30cd095cb34cc27eea120940964e4/gemma-3-4b-it-Q4_K_M.gguf',
  );

  /// اسم الملف على الجهاز يحمل بصمته، فالنسخة الجديدة لا تكتب فوق القديمة.
  String get localName => '${sha256.substring(0, 8)}-$fileName';

  /// null = صالح، وإلا رسالة الخطأ.
  String? validate() {
    final u = Uri.tryParse(downloadUrl);
    if (u == null || u.scheme != 'https' || u.host.isEmpty) return 'الرابط لازم يبدأ بـ https.';
    if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(sha256)) return 'SHA-256 لازم 64 حرف (0-9 و a-f).';
    if (fileSize <= 0) return 'حجم الملف لازم يكون بالبايت وأكبر من صفر.';
    if (!RegExp(r'^[A-Za-z0-9._-]+\.gguf$').hasMatch(fileName)) return 'اسم الملف لازم ينتهي بـ .gguf من غير مسافات.';
    return null;
  }

  Map<String, dynamic> toJson() => {
        'model_id': modelId,
        'model_version': modelVersion,
        'file_name': fileName,
        'file_size': fileSize,
        'sha256': sha256,
        'download_url': downloadUrl,
        'min_engine': minEngine,
      };

  static ModelSpec fromJson(Map<String, dynamic> j) => ModelSpec(
        modelId: j['model_id'] as String,
        modelVersion: j['model_version'] as String,
        fileName: j['file_name'] as String,
        fileSize: (j['file_size'] as num).toInt(),
        sha256: j['sha256'] as String,
        downloadUrl: j['download_url'] as String,
        minEngine: (j['min_engine'] as num?)?.toInt() ?? 1,
      );
}
