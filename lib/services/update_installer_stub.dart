String detectPlatformArchLabel() => 'Unknown';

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
  return 'Open $releasePageUrl to install $latestTag.';
}
