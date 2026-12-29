import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:ascpi_quest/config/app_version.dart';
import 'package:ascpi_quest/models/category_info.dart';
import 'package:ascpi_quest/models/mascot.dart';
import 'package:ascpi_quest/services/sync_service.dart';
import 'package:ascpi_quest/state/app_state.dart';
import 'package:ascpi_quest/theme/app_theme.dart';
import 'package:ascpi_quest/widgets/mascot_widgets.dart';

class SettingsScreen extends StatelessWidget {
  final AppState appState;

  const SettingsScreen({super.key, required this.appState});

  @override
  Widget build(BuildContext context) {
    final p = appState.progress;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 780),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Settings, Updates & Voices',
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
                  ),
                  Chip(
                    avatar: const Icon(Icons.verified_rounded,
                        size: 16, color: AppColors.primaryGreenDark),
                    label: Text(
                      'ASCPi Quest v${appState.updater.currentVersion}',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // 0. App Updates Card (GitHub Releases Auto-Updater — ALL Platforms)
              _AppUpdatesCard(appState: appState),
              const SizedBox(height: 14),

              // 1. Track Selector
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Active ASCPi Study Track',
                        style: TextStyle(
                            fontWeight: FontWeight.w900, fontSize: 16),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: StudyTrack.values.map((track) {
                          final selected = p.activeTrack == track;
                          return ChoiceChip(
                            label: Text(track.title),
                            selected: selected,
                            onSelected: (_) => appState.setTrack(track),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // 2. Sound Effects, Haptics & Sherpa-ONNX Offline Voice Tutor
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Audio, Haptics & Offline Voice Tutor',
                        style: TextStyle(
                            fontWeight: FontWeight.w900, fontSize: 16),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Layered Sound Effects (SFX)'),
                        subtitle: const Text(
                          'Ascending combo chimes, power-up SFX & boss battle audio',
                        ),
                        value: p.sfxEnabled,
                        onChanged: appState.toggleSfx,
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Light Haptic Feedback (Mobile)'),
                        subtitle: const Text('Subtle taps on Android & iOS'),
                        value: p.hapticsEnabled,
                        onChanged: appState.toggleHaptics,
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Spoken Voice Tutor & Mascot Cheers'),
                        subtitle: Text('Active Engine: ${appState.voice.engineLabel}'),
                        value: p.voiceEnabled,
                        onChanged: appState.toggleVoice,
                      ),
                      const Divider(),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Sherpa-ONNX Offline Voice Engine (kokoro-en-v0_19)',
                            style: TextStyle(fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: appState.voice.lastError != null
                                  ? const Color(0xFFFEF2F2)
                                  : (appState.voice.isModelReady
                                      ? const Color(0xFFF0FDF4)
                                      : const Color(0xFFF8FAFC)),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: appState.voice.lastError != null
                                    ? AppColors.heartRed
                                    : (appState.voice.isModelReady
                                        ? AppColors.primaryGreen
                                        : AppColors.borderSoft),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  appState.voice.diagnosticSummary,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: appState.voice.lastError != null
                                        ? AppColors.heartRed
                                        : (appState.voice.isModelReady
                                            ? AppColors.primaryGreenDark
                                            : AppColors.inkDark),
                                  ),
                                ),
                                if (appState.voice.isDownloading &&
                                    appState.voice.downloadStatusText.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    appState.voice.downloadStatusText,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.skyBlueDark,
                                    ),
                                  ),
                                ],
                                if (appState.voice.lastError != null) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    appState.voice.lastError!,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.heartRed,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          if (appState.voice.isDownloading) ...[
                            const SizedBox(height: 10),
                            LinearProgressIndicator(
                              value: appState.voice.downloadProgress > 0
                                  ? appState.voice.downloadProgress
                                  : null,
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ],
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 10,
                            runSpacing: 8,
                            children: [
                              QuestButton(
                                label: appState.voice.isDownloading
                                    ? '${(appState.voice.downloadProgress * 100).round()}%'
                                    : (appState.voice.lastError != null
                                        ? 'Retry Download'
                                        : (appState.voice.isModelReady
                                            ? 'Voice Engine Ready'
                                            : 'Download Offline Voice Engine')),
                                icon: appState.voice.lastError != null
                                    ? Icons.refresh_rounded
                                    : (appState.voice.isModelReady
                                        ? Icons.verified_rounded
                                        : Icons.download_rounded),
                                color: appState.voice.lastError != null
                                    ? AppColors.heartRed
                                    : (appState.voice.isModelReady
                                        ? AppColors.primaryGreen
                                        : AppColors.skyBlue),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                onPressed: (!appState.voice.isDownloading)
                                    ? () => appState.downloadVoiceTutorModel()
                                    : null,
                              ),
                              if (!kIsWeb &&
                                  (appState.voice.isModelReady ||
                                      appState.voice.verifiedFileCount > 0 ||
                                      appState.voice.lastError != null))
                                OutlinedButton.icon(
                                  onPressed: appState.voice.isDownloading
                                      ? null
                                      : () => appState
                                          .deleteAndRedownloadVoiceModel(
                                            redownload: true,
                                          ),
                                  icon: const Icon(
                                    Icons.delete_sweep_rounded,
                                    size: 18,
                                  ),
                                  label: const Text('Delete / Re-download'),
                                ),
                              OutlinedButton.icon(
                                onPressed: appState.voice.isDownloading
                                    ? null
                                    : () async {
                                        if (!appState.voice.isModelReady) {
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(
                                            const SnackBar(
                                              content: Text(
                                                'Tap "Download Offline Voice Engine" first to install kokoro-en-v0_19.',
                                              ),
                                            ),
                                          );
                                          return;
                                        }
                                        await appState.voice.testAudioOutput();
                                      },
                                icon: const Icon(Icons.volume_up_rounded),
                                label: const Text('Test Audio Output'),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Preview Mascot Voices (All 12 Characters)',
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 14.5,
                            ),
                          ),
                          Text(
                            'Model speakers: ${appState.voice.numSpeakers}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: AppColors.inkMuted,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Permanently locked to kokoro-en-v0_19 voices (Kale uses authentic bark SFX only). Tap Test Voice to hear real audio.',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.inkMuted,
                        ),
                      ),
                      const SizedBox(height: 10),
                      ...MascotId.values.map((m) {
                        final mascot = kMascots[m]!;
                        final vp = appState.voice.profileFor(m);
                        final safeSid = appState.voice.resolvedSpeakerIdFor(m);
                        final isActive = appState.voice.activeSpeaker == m &&
                            appState.voice.isSpeaking;
                        final hasOverride =
                            p.voiceOverrides.containsKey(m.folderName);

                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          decoration: BoxDecoration(
                            color: isActive
                                ? mascot.primaryColor.withValues(alpha: 0.08)
                                : const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isActive
                                  ? mascot.primaryColor
                                  : AppColors.borderSoft,
                            ),
                          ),
                          child: ExpansionTile(
                            tilePadding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 2,
                            ),
                            childrenPadding: const EdgeInsets.fromLTRB(
                              14,
                              0,
                              14,
                              12,
                            ),
                            leading: MascotFaceBadge(
                              mascotId: m,
                              size: 36,
                              animatePop: false,
                            ),
                            title: Text(
                              mascot.displayName,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 14,
                              ),
                            ),
                            subtitle: Text(
                              '${vp.lockedVoiceSummary} · ${vp.personalityTag}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: AppColors.inkMuted,
                              ),
                            ),
                            trailing: TextButton.icon(
                              onPressed: () {
                                if (!vp.soundEffectOnly &&
                                    !appState.voice.isModelReady) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Tap "Download Voice Engine" above to install Kokoro-82M offline audio first.',
                                      ),
                                    ),
                                  );
                                  return;
                                }
                                appState.voice.previewMascot(m);
                              },
                              icon: Icon(
                                isActive
                                    ? Icons.graphic_eq_rounded
                                    : Icons.play_arrow_rounded,
                                color: mascot.primaryColor,
                                size: 18,
                              ),
                              label: Text(
                                vp.soundEffectOnly ? 'Test Bark' : 'Test Voice',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: mascot.primaryColor,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                            children: vp.soundEffectOnly
                                ? const [
                                    Align(
                                      alignment: Alignment.centerLeft,
                                      child: Text(
                                        'Kale uses playful Black Bhote Kukur barking SFX only (no spoken narration).',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: AppColors.inkMuted,
                                        ),
                                      ),
                                    ),
                                  ]
                                : [
                              Row(
                                children: [
                                  const Text(
                                    'Speed:',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                  Expanded(
                                    child: Slider(
                                      value: vp.speed.clamp(0.75, 1.30),
                                      min: 0.75,
                                      max: 1.30,
                                      divisions: 11,
                                      label: '${vp.speed.toStringAsFixed(2)}x',
                                      onChanged: (val) => appState
                                          .updateMascotVoiceOverride(
                                        m,
                                        speed: val,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    '${vp.speed.toStringAsFixed(2)}x',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    children: [
                                      const Text(
                                        'Speaker ID:',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 12.5,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      IconButton(
                                        visualDensity: VisualDensity.compact,
                                        onPressed: () {
                                          final maxSid =
                                              appState.voice.numSpeakers;
                                          final prevSid = (safeSid - 1) < 0
                                              ? maxSid - 1
                                              : safeSid - 1;
                                          appState.updateMascotVoiceOverride(
                                            m,
                                            speakerId: prevSid,
                                          );
                                        },
                                        icon: const Icon(
                                            Icons.remove_circle_outline_rounded),
                                      ),
                                      Text(
                                        '#$safeSid',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                      IconButton(
                                        visualDensity: VisualDensity.compact,
                                        onPressed: () {
                                          final maxSid =
                                              appState.voice.numSpeakers;
                                          final nextSid =
                                              (safeSid + 1) % maxSid;
                                          appState.updateMascotVoiceOverride(
                                            m,
                                            speakerId: nextSid,
                                          );
                                        },
                                        icon: const Icon(
                                            Icons.add_circle_outline_rounded),
                                      ),
                                    ],
                                  ),
                                  if (hasOverride)
                                    TextButton(
                                      onPressed: () => appState
                                          .resetMascotVoiceOverride(m),
                                      child: const Text('Reset Default'),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // 3. Dual-Layer Automatic Sync (Native Only — Disabled on Web)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Multi-Device Progress Sync',
                        style: TextStyle(
                            fontWeight: FontWeight.w900, fontSize: 16),
                      ),
                      const SizedBox(height: 6),
                      if (kIsWeb)
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Text(
                            'Automatic LAN & Cloud sync is strictly disabled on Flutter Web Preview. Your progress is saved locally in this browser, and you can transfer it anytime using the 1-tap Export / Import Progress JSON buttons below!',
                            style: TextStyle(fontSize: 13),
                          ),
                        )
                      else ...[
                        Text(
                          'Status: ${appState.sync.statusMessage}',
                          style: const TextStyle(
                            color: AppColors.skyBlueDark,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text(
                              'Layer 1: Local Wi-Fi (mDNS / LAN Auto-Discovery)'),
                          subtitle: const Text(
                            'Exchanges ascpi_quest_progress.json automatically on the same Wi-Fi (Android WorkManager / iOS Background Refresh)',
                          ),
                          value: appState.sync.lanAutoDiscoveryEnabled,
                          onChanged: appState.sync.setLanAutoDiscovery,
                        ),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text(
                              'Windows x64 System Tray Background Listener'),
                          subtitle: const Text(
                            'Keep syncing silently on home Wi-Fi when minimized to tray',
                          ),
                          value: appState.sync.windowsTrayListenerEnabled,
                          onChanged: appState.sync.setWindowsTrayListener,
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Layer 2 Fallback: Cloud Drive App-Folder',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          children: CloudProviderType.values.map((cp) {
                            final label = cp == CloudProviderType.none
                                ? 'Off'
                                : (cp == CloudProviderType.googleDrive
                                    ? 'Google Drive'
                                    : 'OneDrive');
                            return ChoiceChip(
                              label: Text(label),
                              selected: appState.sync.cloudProvider == cp,
                              onSelected: (_) =>
                                  appState.sync.setCloudProvider(cp),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 12),
                        QuestButton(
                          label: 'Sync Now',
                          icon: Icons.sync_rounded,
                          color: AppColors.skyBlue,
                          onPressed: () => appState.triggerManualSync(),
                        ),
                      ],
                      const Divider(height: 24),
                      const Text(
                        'Layer 3 Safety Net: Manual Progress Backup',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () => _exportJsonDialog(context),
                            icon: const Icon(Icons.upload_file_rounded),
                            label: const Text('Export Progress JSON'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => _importJsonDialog(context),
                            icon: const Icon(Icons.download_for_offline_rounded),
                            label: const Text('Import & Merge JSON'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // 4. Preview / Demo Helper for Lord Amnesia Boss Battle
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      const MascotFaceBadge(
                        mascotId: MascotId.lordAmnesia,
                        expression: MascotExpression.dramatic,
                        size: 46,
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Test Lord Amnesia Revision Battle',
                              style: TextStyle(fontWeight: FontWeight.w900),
                            ),
                            Text(
                              'Simulates 4 days without reviewing Blood Banking so you can preview the Memory Decay alert and 5-HP Boss Battle immediately.',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: AppColors.inkMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      QuestButton(
                        label: 'Trigger Boss',
                        color: AppColors.bossPurple,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        onPressed: () {
                          appState.simulateAmnesiaAttack('blood_banking');
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Lord Amnesia attacked Blood Banking! Check the Learn Path to battle him!',
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _exportJsonDialog(BuildContext context) async {
    final jsonText = appState.progress.toJsonString();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Export ascpi_quest_progress.json'),
        content: SizedBox(
          width: 480,
          child: SingleChildScrollView(
            child: SelectableText(
              jsonText,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 11.5),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
          FilledButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: jsonText));
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                    content: Text('Copied progress JSON to clipboard!')),
              );
            },
            icon: const Icon(Icons.copy_rounded),
            label: const Text('Copy JSON'),
          ),
        ],
      ),
    );
  }

  Future<void> _importJsonDialog(BuildContext context) async {
    final ctrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Import & Merge Progress JSON'),
        content: SizedBox(
          width: 480,
          child: TextField(
            controller: ctrl,
            maxLines: 10,
            decoration: const InputDecoration(
              hintText: 'Paste ascpi_quest_progress.json contents here...',
              border: OutlineInputBorder(),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              try {
                await appState.importProgressJson(ctrl.text);
                if (ctx.mounted) Navigator.pop(ctx);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Progress merged cleanly using latest timestamps!',
                      ),
                    ),
                  );
                }
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Invalid JSON: $e')),
                  );
                }
              }
            },
            child: const Text('Merge Progress'),
          ),
        ],
      ),
    );
  }
}

class _AppUpdatesCard extends StatelessWidget {
  final AppState appState;

  const _AppUpdatesCard({required this.appState});

  @override
  Widget build(BuildContext context) {
    final updater = appState.updater;
    final latest = updater.latestRelease;
    final hasUpdate = updater.isUpdateAvailable;

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: hasUpdate ? AppColors.primaryGreen : AppColors.borderSoft,
          width: hasUpdate ? 2 : 1.5,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: (hasUpdate
                            ? AppColors.primaryGreen
                            : AppColors.skyBlue)
                        .withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    hasUpdate
                        ? Icons.system_update_alt_rounded
                        : Icons.verified_outlined,
                    color: hasUpdate
                        ? AppColors.primaryGreenDark
                        : AppColors.skyBlueDark,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Text(
                            'App Updates',
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 16,
                            ),
                          ),
                          if (hasUpdate) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.primaryGreen,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Text(
                                'NEW',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 10.5,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const Text(
                        'GitHub Releases · $kGitHubOwner/$kGitHubRepo',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.inkMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                _VersionPill(
                  label: 'Installed',
                  value: 'v${updater.currentVersion}',
                  color: const Color(0xFF334155),
                ),
                _VersionPill(
                  label: 'Latest Release',
                  value: latest != null
                      ? latest.tagName
                      : (updater.isChecking ? 'Checking...' : 'Tap Check'),
                  color: hasUpdate
                      ? AppColors.primaryGreenDark
                      : AppColors.skyBlueDark,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              updater.statusMessage,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: hasUpdate
                    ? AppColors.primaryGreenDark
                    : AppColors.inkMuted,
              ),
            ),
            if (latest != null && latest.releaseNotes.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                constraints: const BoxConstraints(maxHeight: 110),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.borderSoft),
                ),
                child: SingleChildScrollView(
                  child: Text(
                    latest.releaseNotes,
                    style: const TextStyle(
                      fontSize: 12,
                      height: 1.4,
                      color: AppColors.inkDark,
                    ),
                  ),
                ),
              ),
            ],
            if (updater.isUpdating) ...[
              const SizedBox(height: 10),
              LinearProgressIndicator(
                value: updater.downloadProgress > 0
                    ? updater.downloadProgress
                    : null,
                borderRadius: BorderRadius.circular(8),
              ),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: updater.isChecking || updater.isUpdating
                      ? null
                      : () => updater.checkForUpdates(silent: false),
                  icon: updater.isChecking
                      ? const SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.refresh_rounded, size: 18),
                  label: Text(
                    updater.isChecking ? 'Checking...' : 'Check for Updates',
                  ),
                ),
                if (hasUpdate)
                  QuestButton(
                    label: kIsWeb
                        ? 'New version live — Reload'
                        : (updater.isUpdating ? 'Updating...' : 'Update Now'),
                    icon: kIsWeb
                        ? Icons.restart_alt_rounded
                        : Icons.download_rounded,
                    color: AppColors.primaryGreen,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    onPressed: updater.isUpdating
                        ? null
                        : () async {
                            final msg = await updater.performUpdate();
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(msg)),
                              );
                            }
                          },
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _VersionPill extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _VersionPill({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$label: ',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.inkMuted,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w900,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
