import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:ascpi_quest/config/app_version.dart';
import 'package:ascpi_quest/services/update_installer_stub.dart'
    if (dart.library.js_interop) 'package:ascpi_quest/services/update_installer_web.dart'
    if (dart.library.io) 'package:ascpi_quest/services/update_installer_native.dart';

class ReleaseUpdateInfo {
  final String tagName;
  final String cleanVersion;
  final String releaseNotes;
  final String releasePageUrl;
  final String? windowsX64SetupUrl;
  final String? windowsArm64Url;
  final String? macosDmgUrl;
  final String? linuxTarUrl;
  final String? androidApkUrl;
  final String? iosIpaUrl;

  const ReleaseUpdateInfo({
    required this.tagName,
    required this.cleanVersion,
    required this.releaseNotes,
    required this.releasePageUrl,
    this.windowsX64SetupUrl,
    this.windowsArm64Url,
    this.macosDmgUrl,
    this.linuxTarUrl,
    this.androidApkUrl,
    this.iosIpaUrl,
  });
}

/// Cross-platform in-app GitHub Releases updater querying Raveena's repo
/// (`tamangrabina/ascpi-quest/releases/latest`) and matching the exact OS & CPU architecture.
class UpdateService extends ChangeNotifier {
  static const String latestReleaseApiUrl =
      'https://api.github.com/repos/$kGitHubOwner/$kGitHubRepo/releases/latest';
  static const String releasesPageFallback =
      'https://github.com/$kGitHubOwner/$kGitHubRepo/releases/latest';

  String _currentVersion = kAppVersion;
  ReleaseUpdateInfo? _latestRelease;
  bool _checking = false;
  bool _updating = false;
  double _downloadProgress = 0.0;
  String _statusMessage = 'Not checked yet';
  bool _hasCheckedOnce = false;

  String get currentVersion => _currentVersion;
  ReleaseUpdateInfo? get latestRelease => _latestRelease;
  bool get isChecking => _checking;
  bool get isUpdating => _updating;
  double get downloadProgress => _downloadProgress;
  String get statusMessage => _statusMessage;
  bool get hasCheckedOnce => _hasCheckedOnce;
  String get currentPlatformLabel => detectPlatformArchLabel();

  bool get isUpdateAvailable {
    final latest = _latestRelease;
    if (latest == null) return false;
    return compareSemver(latest.cleanVersion, _currentVersion) > 0;
  }

  /// Compares semantic version strings like `1.5.0` vs `1.4.0`.
  /// Returns >0 if [a] > [b], 0 if equal, <0 if [a] < [b].
  static int compareSemver(String a, String b) {
    List<int> parse(String raw) {
      final clean = raw
          .trim()
          .replaceFirst(RegExp(r'^[vV]'), '')
          .split('+')
          .first
          .split('-')
          .first;
      return clean.split('.').map((p) => int.tryParse(p) ?? 0).toList();
    }

    final pa = parse(a);
    final pb = parse(b);
    final len = pa.length > pb.length ? pa.length : pb.length;
    for (int i = 0; i < len; i++) {
      final va = i < pa.length ? pa[i] : 0;
      final vb = i < pb.length ? pb[i] : 0;
      if (va != vb) return va.compareTo(vb);
    }
    return 0;
  }

  Future<void> initInstalledVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (info.version.trim().isNotEmpty) {
        _currentVersion = info.version.trim();
      }
    } catch (_) {
      _currentVersion = kAppVersion;
    }
  }

  /// Checks Raveena's GitHub Releases API quietly (silent on offline startup).
  Future<void> checkForUpdates({bool silent = false}) async {
    if (_checking) return;
    _checking = true;
    if (!silent) {
      _statusMessage = 'Checking Raveena\'s GitHub Releases...';
      notifyListeners();
    }

    try {
      await initInstalledVersion();
      final resp = await http
          .get(
            Uri.parse(latestReleaseApiUrl),
            headers: const {'Accept': 'application/vnd.github+json'},
          )
          .timeout(const Duration(seconds: 10));

      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        final tag = (data['tag_name'] as String? ?? '').trim();
        final cleanVer = tag.replaceFirst(RegExp(r'^[vV]'), '');
        final htmlUrl = (data['html_url'] as String?) ?? releasesPageFallback;
        final notes = (data['body'] as String? ?? '').trim();

        String? winX64Exe;
        String? winArm64;
        String? macDmg;
        String? linuxTar;
        String? apk;
        String? ipa;

        final assets = data['assets'] as List<dynamic>? ?? const [];
        for (final raw in assets) {
          final a = raw as Map<String, dynamic>;
          final name = (a['name'] as String? ?? '').toLowerCase();
          final url = a['browser_download_url'] as String?;
          if (url == null) continue;
          if (name.contains('arm64') &&
              (name.endsWith('.exe') || name.endsWith('.zip'))) {
            winArm64 = url;
          } else if (name.endsWith('-windows-x64-setup.exe') ||
              name.endsWith('-windows-setup.exe') ||
              (name.contains('windows') && name.endsWith('.exe'))) {
            winX64Exe = url;
          } else if (name.endsWith('.dmg') ||
              (name.contains('macos') && name.endsWith('.zip'))) {
            macDmg = url;
          } else if (name.endsWith('.tar.gz') || name.endsWith('.appimage')) {
            linuxTar = url;
          } else if (name.endsWith('.apk')) {
            apk = url;
          } else if (name.endsWith('.ipa')) {
            ipa = url;
          }
        }

        _latestRelease = ReleaseUpdateInfo(
          tagName: tag.isEmpty ? 'v$_currentVersion' : tag,
          cleanVersion: cleanVer.isEmpty ? _currentVersion : cleanVer,
          releaseNotes: notes.isEmpty
              ? 'Bug fixes, performance polish, and updated ASCPi lessons.'
              : notes,
          releasePageUrl: htmlUrl,
          windowsX64SetupUrl: winX64Exe,
          windowsArm64Url: winArm64,
          macosDmgUrl: macDmg,
          linuxTarUrl: linuxTar,
          androidApkUrl: apk,
          iosIpaUrl: ipa,
        );
        _hasCheckedOnce = true;

        if (isUpdateAvailable) {
          _statusMessage = kIsWeb
              ? 'New version ${_latestRelease!.tagName} is live — reload to update!'
              : 'Update available: ${_latestRelease!.tagName} for $currentPlatformLabel';
        } else {
          _statusMessage =
              'You are up to date (v$_currentVersion · $currentPlatformLabel).';
        }
      } else if (!silent) {
        _statusMessage =
            'Could not check updates right now (HTTP ${resp.statusCode}).';
      }
    } catch (_) {
      if (!silent) {
        _statusMessage = 'Offline — connect to Wi-Fi to check for updates.';
      }
    } finally {
      _checking = false;
      notifyListeners();
    }
  }

  Future<String> performUpdate() async {
    final release = _latestRelease;
    if (release == null || _updating) {
      return 'Check for updates first.';
    }
    _updating = true;
    _downloadProgress = 0.0;
    _statusMessage = kIsWeb
        ? 'Refreshing Web app to ${release.tagName}...'
        : 'Downloading ${release.tagName} for $currentPlatformLabel...';
    notifyListeners();

    try {
      final msg = await applyPlatformUpdate(
        windowsX64SetupUrl: release.windowsX64SetupUrl,
        windowsArm64Url: release.windowsArm64Url,
        macosDmgUrl: release.macosDmgUrl,
        linuxTarUrl: release.linuxTarUrl,
        androidApkUrl: release.androidApkUrl,
        releasePageUrl: release.releasePageUrl,
        latestTag: release.tagName,
        onProgress: (p) {
          _downloadProgress = p;
          notifyListeners();
        },
      );
      _statusMessage = msg;
      return msg;
    } catch (e) {
      _statusMessage = 'Update failed: $e';
      return _statusMessage;
    } finally {
      _updating = false;
      notifyListeners();
    }
  }
}
