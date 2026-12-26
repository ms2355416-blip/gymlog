import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _purple = Color(0xFF9B6DFF);

/// الهوية فقط. لا يقرأ ولا يعدّل أي بيانات تمارين أو تغذية.
class Auth extends ChangeNotifier {
  static const _apiKey = String.fromEnvironment('FB_API_KEY'),
      _appId = String.fromEnvironment('FB_APP_ID'),
      _sender = String.fromEnvironment('FB_SENDER_ID'),
      _project = String.fromEnvironment('FB_PROJECT_ID'),
      _webClient = String.fromEnvironment('FB_WEB_CLIENT_ID');

  bool ready = false, entered = false, busy = false;
  SharedPreferences? _sp;
  User? get user => ready ? FirebaseAuth.instance.currentUser : null;

  Future<void> init() async {
    _sp = await SharedPreferences.getInstance();
    entered = _sp!.getBool('auth_entered') ?? false;
    if ([_apiKey, _appId, _sender, _project, _webClient].any((v) => v.isEmpty)) return;
    try {
      await Firebase.initializeApp(options: const FirebaseOptions(apiKey: _apiKey, appId: _appId, messagingSenderId: _sender, projectId: _project))
          .timeout(const Duration(seconds: 8));
      await GoogleSignIn.instance.initialize(serverClientId: _webClient).timeout(const Duration(seconds: 8));
      ready = true;
    } catch (e) {
      debugPrint('auth init: $e');
    }
  }

  Future<void> enter() async {
    entered = true;
    await _sp?.setBool('auth_entered', true);
    notifyListeners();
  }

  /// يرجّع رسالة خطأ للمستخدم، أو null عند النجاح أو الإلغاء.
  Future<String?> signIn() async {
    if (busy) return null;
    if (!ready) return 'تسجيل الدخول غير متاح حاليًا. تقدر تكمل كضيف.';
    busy = true;
    notifyListeners();
    try {
      final g = await GoogleSignIn.instance.authenticate();
      final r = await FirebaseAuth.instance.signInWithCredential(GoogleAuthProvider.credential(idToken: g.authentication.idToken));
      final owner = _sp?.getString('auth_owner');
      if (owner != null && owner != r.user!.uid) {
        await _out();
        return 'بيانات الجهاز ده مرتبطة بحساب تاني. سجّل الدخول بنفس الحساب.';
      }
      await _sp?.setString('auth_owner', r.user!.uid);
      await enter();
      return null;
    } on GoogleSignInException catch (e) {
      return e.code == GoogleSignInExceptionCode.canceled ? null : 'تعذّر تسجيل الدخول. حاول تاني.';
    } on FirebaseAuthException catch (e) {
      return e.code == 'network-request-failed' ? 'مفيش اتصال بالإنترنت.' : 'تعذّر تسجيل الدخول. حاول تاني.';
    } catch (_) {
      return 'تعذّر تسجيل الدخول. اتأكد من الإنترنت وحاول تاني.';
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<void> _out() async {
    await FirebaseAuth.instance.signOut();
    await GoogleSignIn.instance.signOut();
  }

  Future<String?> signOut() async {
    try {
      await _out();
      return null;
    } catch (_) {
      return 'تعذّر تسجيل الخروج.';
    } finally {
      notifyListeners();
    }
  }

  Future<String?> deleteAccount() async {
    try {
      await user?.delete();
      await _sp?.remove('auth_owner');
      await _out();
      return null;
    } on FirebaseAuthException catch (e) {
      return e.code == 'requires-recent-login' ? 'للأمان: سجّل خروج وادخل تاني، وبعدها احذف الحساب.' : 'تعذّر حذف الحساب.';
    } catch (_) {
      return 'تعذّر إكمال العملية.';
    } finally {
      notifyListeners();
    }
  }
}

final auth = Auth();

Future<void> _run(BuildContext c, Future<String?> Function() f) async {
  final m = ScaffoldMessenger.of(c);
  final e = await f();
  if (e != null) m.showSnackBar(SnackBar(content: Text(e)));
}

Widget _googleButton(BuildContext c) => FilledButton(
    style: FilledButton.styleFrom(backgroundColor: _purple, foregroundColor: Colors.white, minimumSize: const Size.fromHeight(50)),
    onPressed: auth.busy || !auth.ready ? null : () => _run(c, auth.signIn),
    child: auth.busy
        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
        : const Text('المتابعة باستخدام Google'));

class WelcomePage extends StatelessWidget {
  const WelcomePage({super.key});
  @override
  Widget build(BuildContext c) => Scaffold(
      backgroundColor: const Color(0xFF0A101C),
      body: SafeArea(
          child: ListenableBuilder(
              listenable: auth,
              builder: (ctx, _) => Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Expanded(child: Center(child: Image.asset('assets/logo.png', width: 220))),
                    const Text('سجّل تمارينك وأكلك', textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 24),
                    _googleButton(ctx),
                    const SizedBox(height: 8),
                    OutlinedButton(
                        style: OutlinedButton.styleFrom(foregroundColor: Colors.white, minimumSize: const Size.fromHeight(50)),
                        onPressed: auth.busy ? null : auth.enter,
                        child: const Text('المتابعة كضيف')),
                    const SizedBox(height: 12),
                    Text(auth.ready ? 'تسجيل الدخول لا يعمل نسخة احتياطية لبياناتك.' : 'تسجيل الدخول غير متاح حاليًا.',
                        textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFF8B95A5), fontSize: 12))
                  ])))));
}

class AccountPage extends StatelessWidget {
  const AccountPage({super.key});

  Future<void> _delete(BuildContext c) async {
    final ok = await showDialog<bool>(
        context: c,
        builder: (d) => AlertDialog(title: const Text('حذف الحساب؟'), content: const Text('هيتحذف حساب الدخول فقط. تمارينك وأكلك هيفضلوا على الجهاز.'), actions: [
              TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('إلغاء')),
              TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('حذف الحساب'))
            ]));
    if (ok == true && c.mounted) await _run(c, auth.deleteAccount);
  }

  @override
  Widget build(BuildContext c) => Scaffold(
      appBar: AppBar(title: const Text('الحساب')),
      body: ListenableBuilder(
          listenable: auth,
          builder: (ctx, _) {
            final u = auth.user;
            return ListView(padding: const EdgeInsets.all(20), children: [
              ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                      foregroundImage: u?.photoURL == null ? null : NetworkImage(u!.photoURL!),
                      onForegroundImageError: u?.photoURL == null ? null : (_, __) {},
                      child: const Icon(Icons.person)),
                  title: Text(u?.displayName ?? 'ضيف'),
                  subtitle: Text(u?.email ?? 'مش مسجّل دخول')),
              const SizedBox(height: 8),
              const Text('بياناتك محفوظة على الجهاز، ومفيش مزامنة مع حسابك.'),
              const SizedBox(height: 20),
              if (u == null) _googleButton(ctx) else ...[
                OutlinedButton(onPressed: () => _run(ctx, auth.signOut), child: const Text('تسجيل الخروج')),
                TextButton(onPressed: () => _delete(ctx), child: const Text('حذف الحساب', style: TextStyle(color: Colors.redAccent)))
              ]
            ]);
          }));
}
