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
                    'Settings, Voice Tutor & Sync',
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
                  ),
                  Chip(
                    avatar: const Icon(Icons.verified_rounded,
                        size: 16, color: AppColors.primaryGreenDark),
                    label: const Text(
                      'ASCPi Quest $kAppBuildLabel',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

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
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Sherpa-ONNX Multi-Speaker Voice Pack (int8)',
                                  style: TextStyle(fontWeight: FontWeight.w800),
                                ),
                                Text(
                                  kIsWeb
                                      ? 'Web WASM bridge ready (${appState.voice.numSpeakers} speakers auto-tagged + Web Speech emergency fallback).'
                                      : (appState.voice.isModelReady
                                          ? 'Auto-Tagged 12/12 distinct voices (${appState.voice.numSpeakers} speakers cached locally).'
                                          : 'Downloads 1 quantized int8 model and auto-tags all 12 mascots automatically.'),
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: AppColors.inkMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          QuestButton(
                            label: appState.voice.isDownloading
                                ? '${(appState.voice.downloadProgress * 100).round()}%'
                                : (appState.voice.isModelReady
                                    ? 'Auto-Tagged (12/12)'
                                    : 'Download & Auto-Tag'),
                            icon: Icons.auto_awesome_rounded,
                            color: appState.voice.isModelReady
                                ? AppColors.primaryGreen
                                : AppColors.skyBlue,
                            onPressed: (!appState.voice.isDownloading)
                                ? () => appState.downloadVoiceTutorModel()
                                : null,
                          ),
                        ],
                      ),
                      if (appState.voice.isDownloading) ...[
                        const SizedBox(height: 10),
                        LinearProgressIndicator(
                          value: appState.voice.downloadProgress,
                        ),
                      ],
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
                        'Uses one shared multi-speaker Sherpa-ONNX model (Web Speech fallback on Web). Tap Play to audition or Tune to customize speed & speaker ID.',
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
                              '${vp.personalityTag} · SID #$safeSid · ${vp.speed.toStringAsFixed(2)}x',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: AppColors.inkMuted,
                              ),
                            ),
                            trailing: IconButton.filledTonal(
                              tooltip: 'Preview ${mascot.displayName} voice',
                              onPressed: () => appState.voice.previewMascot(m),
                              icon: Icon(
                                isActive
                                    ? Icons.graphic_eq_rounded
                                    : Icons.play_arrow_rounded,
                                color: mascot.primaryColor,
                              ),
                            ),
                            children: [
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
