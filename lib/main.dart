import 'dart:async';
import 'dart:io';
import 'dart:ui' show PlatformDispatcher;

import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'app_info.dart';
import 'background.dart';
import 'data/app_database.dart';
import 'debug_log.dart';
import 'screens/search_screen.dart';
import 'screens/welcome_screen.dart';
import 'services/media_source.dart';
import 'services/ocr_service.dart';
import 'services/widget_bridge.dart';
import 'state/app_state.dart';
import 'theme/app_theme.dart';
import 'widgets/launch_motion.dart';
import 'widgets/launch_splash.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await DebugLog.init();

  FlutterError.onError = (details) {
    DebugLog.error(
      'flutter',
      'uncaught framework error',
      details.exception,
      details.stack,
    );
    FlutterError.presentError(details);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    DebugLog.error('platform', 'uncaught platform error', error, stack);
    return true;
  };

  DebugLog.info(
    'app',
    'starting Shotsearch $kAppVersion on ${Platform.operatingSystem} ${Platform.operatingSystemVersion}',
  );
  await _warmLaunchAssets();

  final dir = await getApplicationDocumentsDirectory();
  final dbPath = p.join(dir.path, 'shotsearch.db');
  DebugLog.info('db', 'opening $dbPath');
  final state = AppState(
    db: AppDatabase.open(dbPath),
    media: PhotoManagerMediaSource(),
    ocr: MlKitOcrService(),
  );
  await state.init();
  unawaited(WidgetBridge.init(state.setWidgetAction));
  WidgetBridge.attach(state);
  unawaited(initBackgroundIndexing());
  runApp(ShotsearchApp(state: state));
}

Future<void> _warmLaunchAssets() async {
  Future<void> warm(String name) {
    final completer = Completer<void>();
    final stream = AssetImage(name).resolve(ImageConfiguration.empty);
    late final ImageStreamListener listener;
    listener = ImageStreamListener(
      (_, _) {
        stream.removeListener(listener);
        if (!completer.isCompleted) completer.complete();
      },
      onError: (_, _) {
        stream.removeListener(listener);
        if (!completer.isCompleted) completer.complete();
      },
    );
    stream.addListener(listener);
    return completer.future;
  }

  try {
    await Future.wait([
      warm('assets/brand/logo_icon_light.png'),
      warm('assets/brand/logo_icon_dark.png'),
    ]).timeout(const Duration(milliseconds: 500));
  } catch (_) {}
}

class ShotsearchApp extends StatelessWidget {
  const ShotsearchApp({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      notifier: state,
      child: MaterialApp(
        title: 'Shotsearch',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: ThemeMode.system,
        home: const _RootGate(),
      ),
    );
  }
}

class _RootGate extends StatefulWidget {
  const _RootGate();

  @override
  State<_RootGate> createState() => _RootGateState();
}

class _RootGateState extends State<_RootGate>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: kLaunchTotalMs),
    animationBehavior: AnimationBehavior.preserve,
  );
  LaunchMotion? _motion;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final reduce = MediaQuery.disableAnimationsOf(context);
    _motion = LaunchMotion(controller: _controller, reduceMotion: reduce);
    if (reduce) {
      _controller.duration = const Duration(milliseconds: kLaunchReducedFadeMs);
    }
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final motion = _motion!;
    final screen = state.permissionGranted
        ? SearchScreen(launch: motion)
        : const WelcomeScreen();
    return AnimatedBuilder(
      animation: _controller,
      child: screen,
      builder: (context, child) => Stack(
        children: [
          child!,
          if (!_controller.isCompleted)
            Positioned.fill(
              child: AbsorbPointer(
                child: LaunchSplash(
                  key: const ValueKey('launch-splash'),
                  motion: motion,
                  flyToTitle: state.permissionGranted,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
