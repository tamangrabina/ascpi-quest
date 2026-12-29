Future<String> applyPlatformUpdate({
  required String? windowsSetupUrl,
  required String? androidApkUrl,
  required String releasePageUrl,
  required String latestTag,
  required void Function(double progress) onProgress,
}) async {
  return 'Open $releasePageUrl to install $latestTag.';
}
