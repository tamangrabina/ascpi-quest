import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

bool _isArm64Cpu() {
  final env = Platform.environment;
  final arch = (env['PROCESSOR_ARCHITECTURE'] ??
          env['PROCESSOR_ARCHITEW6432'] ??
          Platform.version)
      .toLowerCase();
  return arch.contains('arm64') || arch.contains('aarch64');
}

String detectPlatformArchLabel() {
  if (Platform.isWindows) {
    return _isArm64Cpu() ? 'Windows ARM64' : 'Windows x64';
  }
  if (Platform.isMacOS) return 'macOS';
  if (Platform.isLinux) return 'Linux x64';
  if (Platform.isAndroid) return 'Android';
  if (Platform.isIOS) return 'iOS';
  return Platform.operatingSystem;
}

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
  required String? windowsX64SetupUrl,
  required String? windowsArm64Url,
  required String? macosDmgUrl,
  required String? linuxTarUrl,
  required String? androidApkUrl,
  required String releasePageUrl,
  required String latestTag,
  required void Function(double progress) onProgress,
}) async {
  if (Platform.isWindows) {
    final isArm64 = _isArm64Cpu();
    final targetUrl = isArm64
        ? (windowsArm64Url ?? windowsX64SetupUrl)
        : windowsX64SetupUrl;
    if (targetUrl == null) {
      await launchUrl(
        Uri.parse(releasePageUrl),
        mode: LaunchMode.externalApplication,
      );
      return 'Opened GitHub Release page for $latestTag.';
    }

    if (targetUrl.toLowerCase().endsWith('.exe')) {
      final tempDir = Directory.systemTemp;
      final archTag = isArm64 ? 'arm64' : 'x64';
      final filePath =
          '${tempDir.path}${Platform.pathSeparator}ascpi-quest-$latestTag-windows-$archTag-setup.exe';
      await _downloadFile(
        url: targetUrl,
        targetPath: filePath,
        onProgress: onProgress,
      );
      await Process.start(
        filePath,
        const ['/SILENT', '/NORESTART'],
        mode: ProcessStartMode.detached,
      );
      exit(0);
    }

    await launchUrl(Uri.parse(targetUrl), mode: LaunchMode.externalApplication);
    onProgress(1.0);
    return 'Downloading Windows ARM64 package for $latestTag...';
  }

  if (Platform.isMacOS) {
    final url = macosDmgUrl ?? releasePageUrl;
    if (macosDmgUrl != null && macosDmgUrl.toLowerCase().endsWith('.dmg')) {
      final tempDir = await getTemporaryDirectory();
      final dmgPath = '${tempDir.path}/ascpi-quest-$latestTag-macos.dmg';
      await _downloadFile(
        url: macosDmgUrl,
        targetPath: dmgPath,
        onProgress: onProgress,
      );
      await Process.start('open', [dmgPath], mode: ProcessStartMode.detached);
      return 'Opened $latestTag macOS disk image — drag ASCPi Quest to Applications!';
    }
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    onProgress(1.0);
    return 'Opened macOS release download for $latestTag.';
  }

  if (Platform.isLinux) {
    final url = linuxTarUrl ?? releasePageUrl;
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    onProgress(1.0);
    return 'Opened Linux x64 release package for $latestTag.';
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
