import 'dart:js_interop';
import 'package:web/web.dart' as web;

String detectPlatformArchLabel() => 'Web Preview';

Future<String> applyPlatformUpdate({
  required String? windowsX64SetupUrl,
  required String? windowsArm64Url,
  required String? macosDmgUrl,
  required String? linuxTarUrl,
  required String? androidApkUrl,
  required String releasePageUrl,
  required String latestTag,
  required void Function(double progress) onProgress,
}) async {
  onProgress(0.4);
  try {
    final sw = web.window.navigator.serviceWorker;
    final regs = (await sw.getRegistrations().toDart).toDart;
    for (final reg in regs) {
      await reg.unregister().toDart;
    }
  } catch (_) {}
  onProgress(1.0);
  try {
    web.window.location.reload();
  } catch (_) {}
  return 'Reloading latest Web version ($latestTag)...';
}
