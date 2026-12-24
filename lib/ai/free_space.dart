import 'dart:ffi';
import 'package:ffi/ffi.dart';

typedef _C = Int32 Function(Pointer<Utf8>, Pointer<Uint64>);
typedef _D = int Function(Pointer<Utf8>, Pointer<Uint64>);

/// المساحة المتاحة بالبايت عبر statvfs (أندرويد 64-بت فقط). null = غير معروفة.
int? freeBytes(String path) {
  if (Abi.current() != Abi.androidArm64 && Abi.current() != Abi.androidX64) return null;
  final p = path.toNativeUtf8();
  final buf = calloc<Uint64>(32); // أكبر من struct statvfs
  try {
    final f = DynamicLibrary.process().lookupFunction<_C, _D>('statvfs');
    if (f(p, buf) != 0) return null;
    return buf[1] * buf[4]; // f_frsize * f_bavail
  } catch (_) {
    return null;
  } finally {
    calloc.free(p);
    calloc.free(buf);
  }
}
