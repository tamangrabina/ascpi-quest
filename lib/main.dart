import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:ascpi_quest/screens/home_shell.dart';
import 'package:ascpi_quest/screens/onboarding_screen.dart';
import 'package:ascpi_quest/services/desktop_window_stub.dart'
    if (dart.library.io) 'package:ascpi_quest/services/desktop_window_native.dart';
import 'package:ascpi_quest/state/app_state.dart';
import 'package:ascpi_quest/theme/app_theme.dart';
import 'package:ascpi_quest/widgets/fullscreen_mascot_overlay.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await configureDesktopWindow();
  runApp(const AscpiQuestApp());
}

class AscpiQuestApp extends StatefulWidget {
  const AscpiQuestApp({super.key});

  @override
  State<AscpiQuestApp> createState() => _AscpiQuestAppState();
}

class _AscpiQuestAppState extends State<AscpiQuestApp> {
  final AppState _appState = AppState();

  @override
  void initState() {
    super.initState();
    _appState.init();
  }

  @override
  void dispose() {
    _appState.sound.dispose();
    _appState.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        _appState,
        _appState.voice,
        _appState.sync,
        _appState.updater,
      ]),
      builder: (context, _) {
        return CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.escape): () =>
                _appState.overlay.clear(),
          },
          child: MaterialApp(
            title: 'ASCPi Quest — Study RPG for Raveena',
            debugShowCheckedModeBanner: false,
            theme: buildAscpiTheme(),
            builder: (context, child) {
              return Stack(
                children: [
                  ?child,
                  if (_appState.isInitialized &&
                      _appState.progress.onboardingComplete)
                    Positioned.fill(
                      child: FullScreenMascotOverlay(
                        controller: _appState.overlay,
                      ),
                    ),
                ],
              );
            },
            home: !_appState.isInitialized
                ? const _SplashLoadingView()
                : (_appState.progress.onboardingComplete
                    ? HomeShell(appState: _appState)
                    : OnboardingScreen(appState: _appState)),
          ),
        );
      },
    );
  }
}

class _SplashLoadingView extends StatelessWidget {
  const _SplashLoadingView();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: AppColors.primaryGreen),
            SizedBox(height: 16),
            Text(
              'Loading ASCPi Quest...',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
          ],
        ),
      ),
    );
  }
}
