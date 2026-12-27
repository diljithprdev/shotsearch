import 'package:material_ui/material_ui.dart';

import '../debug_log.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/primary_button.dart';

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  bool _denied = false;

  Future<void> _askPermission() async {
    DebugLog.info('ui', 'welcome: allow photos tapped');
    final state = AppScope.of(context);
    final allowed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final p = AppPalette.of(dialogContext);
        return AlertDialog(
          backgroundColor: p.surface,
          titleTextStyle: TextStyle(
            fontFamily: AppTheme.fontFamily,
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: p.ink,
          ),
          contentTextStyle: TextStyle(
            fontFamily: AppTheme.fontFamily,
            fontSize: 15,
            height: 1.45,
            color: p.muted,
          ),
          title: const Text('Allow Shotsearch to access your photos?'),
          content: const Text(
            'Shotsearch reads text from your screenshots on this device. '
            'Nothing is uploaded.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(
                "Don't allow",
                style: TextStyle(color: p.muted, fontWeight: FontWeight.w500),
              ),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: p.primary,
                foregroundColor: p.onPrimary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Allow'),
            ),
          ],
        );
      },
    );
    DebugLog.info('ui', 'welcome: explainer dialog result=$allowed');
    if (!mounted) return;
    if (allowed == true) {
      final granted = await state.grantPermission();
      DebugLog.info('ui', 'welcome: permission granted=$granted');
      if (!mounted) return;
      if (!granted) setState(() => _denied = true);
    } else if (allowed == false) {
      setState(() => _denied = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Image.asset(
                      Theme.of(context).brightness == Brightness.dark
                          ? 'assets/brand/logo_mark_dark.png'
                          : 'assets/brand/logo_mark_light.png',
                      width: 280,
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
              ),
              Text(
                'Find any screenshot by what it says',
                style: TextStyle(
                  fontSize: 36,
                  height: 1.1,
                  letterSpacing: -1.1,
                  fontWeight: FontWeight.w700,
                  color: p.ink,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Search receipts, tickets and chats by the words inside them.',
                style: TextStyle(fontSize: 16, height: 1.45, color: p.muted),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: p.tint,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Icon(Icons.lock_outline, size: 22, color: p.primary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Your photos never leave this phone. '
                        'The app has no internet access.',
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.45,
                          color: p.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (_denied)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    'Photo access is needed to search your screenshots.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: p.muted),
                  ),
                ),
              PrimaryButton(label: 'Allow photos', onPressed: _askPermission),
            ],
          ),
        ),
      ),
    );
  }
}
