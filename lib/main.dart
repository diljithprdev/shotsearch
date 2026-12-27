import 'package:material_ui/material_ui.dart';

import 'screens/search_screen.dart';
import 'screens/welcome_screen.dart';
import 'state/app_state.dart';
import 'theme/app_theme.dart';

void main() => runApp(const ShotsearchApp());

class ShotsearchApp extends StatefulWidget {
  const ShotsearchApp({super.key});

  @override
  State<ShotsearchApp> createState() => _ShotsearchAppState();
}

class _ShotsearchAppState extends State<ShotsearchApp> {
  late final AppState _state = AppState();

  @override
  void dispose() {
    _state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      notifier: _state,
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

/// Permission is the only gate: no permission -> Welcome, otherwise Search.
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
