import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'background.dart';
import 'data/app_database.dart';
import 'screens/search_screen.dart';
import 'screens/welcome_screen.dart';
import 'services/media_source.dart';
import 'services/ocr_service.dart';
import 'state/app_state.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final dir = await getApplicationDocumentsDirectory();
  final state = AppState(
    db: AppDatabase.open(p.join(dir.path, 'shotsearch.db')),
    media: PhotoManagerMediaSource(),
    ocr: MlKitOcrService(),
  );
  await state.init();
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
