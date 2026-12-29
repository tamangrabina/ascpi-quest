import 'dart:js_interop';
import 'package:web/web.dart' as web;

Future<String> applyPlatformUpdate({
  required String? windowsSetupUrl,
  required String? androidApkUrl,
  required String releasePageUrl,
  required String latestTag,
  required void Function(double progress) onProgress,
}) async {
  onProgress(0.4);
  try {
    // Clear cached Flutter service worker so the latest build loads cleanly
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
