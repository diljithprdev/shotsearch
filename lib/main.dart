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

class _RootGate extends StatelessWidget {
  const _RootGate();

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    return state.permissionGranted
        ? const SearchScreen()
        : const WelcomeScreen();
  }
}
