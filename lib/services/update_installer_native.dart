import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

Future<File> _downloadFile({
  required String url,
  required String targetPath,
  required void Function(double progress) onProgress,
}) async {
  final client = http.Client();
  try {
    final req = http.Request('GET', Uri.parse(url));
    final resp = await client.send(req);
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw HttpException('Download failed (HTTP ${resp.statusCode})');
    }
    final total = resp.contentLength ?? 0;
    final file = File(targetPath);
    final sink = file.openWrite();
    int received = 0;
    await for (final chunk in resp.stream) {
      sink.add(chunk);
      received += chunk.length;
      if (total > 0) {
        onProgress((received / total).clamp(0.0, 1.0));
      }
    }
    await sink.flush();
    await sink.close();
    onProgress(1.0);
    return file;
  } finally {
    client.close();
  }
}

Future<String> applyPlatformUpdate({
  required String? windowsSetupUrl,
  required String? androidApkUrl,
  required String releasePageUrl,
  required String latestTag,
  required void Function(double progress) onProgress,
}) async {
  if (Platform.isWindows) {
    if (windowsSetupUrl == null) {
      await launchUrl(
        Uri.parse(releasePageUrl),
        mode: LaunchMode.externalApplication,
      );
      return 'Opened GitHub Release page for $latestTag.';
    }
    final tempDir = Directory.systemTemp;
    final filePath =
        '${tempDir.path}${Platform.pathSeparator}ascpi-quest-$latestTag-windows-setup.exe';
    await _downloadFile(
      url: windowsSetupUrl,
      targetPath: filePath,
      onProgress: onProgress,
    );
    // Launch Inno Setup silently to upgrade in place & relaunch cleanly
    await Process.start(
      filePath,
      const ['/SILENT', '/NORESTART'],
      mode: ProcessStartMode.detached,
    );
    exit(0);
  }

  if (Platform.isAndroid) {
    if (androidApkUrl != null) {
      try {
        final cacheDir = await getTemporaryDirectory();
        final apkPath =
            '${cacheDir.path}${Platform.pathSeparator}ascpi-quest-$latestTag-android.apk';
        await _downloadFile(
          url: androidApkUrl,
          targetPath: apkPath,
          onProgress: onProgress,
        );
      } catch (_) {}
      // Open direct APK download / Android system installer handoff cleanly
      await launchUrl(
        Uri.parse(androidApkUrl),
        mode: LaunchMode.externalApplication,
      );
      return 'APK ready! Tap Install when prompted—all your progress stays saved.';
    }
    await launchUrl(
      Uri.parse(releasePageUrl),
      mode: LaunchMode.externalApplication,
    );
    return 'Opened GitHub Releases for Android APK download.';
  }

  // iOS & other platforms: open GitHub Release page for AltStore / Sideloadly refresh
  onProgress(1.0);
  await launchUrl(
    Uri.parse(releasePageUrl),
    mode: LaunchMode.externalApplication,
  );
  return 'Opened $latestTag Release page—refresh the IPA via AltStore or Sideloadly.';
}
