import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shotsearch/main.dart';
import 'package:shotsearch/screens/search_screen.dart';
import 'package:shotsearch/state/app_state.dart';
import 'package:shotsearch/theme/app_theme.dart';

void main() {
  testWidgets('Welcome screen explains privacy and asks for photo access', (
    tester,
  ) async {
    await tester.pumpWidget(const ShotsearchApp());
    expect(find.text('Find any screenshot by what it says'), findsOneWidget);
    expect(find.textContaining('never leave this phone'), findsOneWidget);

    await tester.tap(find.text('Allow photos'));
    await tester.pumpAndSettle();
    expect(
      find.text('Allow Shotsearch to access your photos?'),
      findsOneWidget,
    );
  });

  testWidgets('Search screen shows ready, results and no-results states', (
    tester,
  ) async {
    final state = AppState(permissionGranted: true)..indexedCount = 207;
    addTearDown(state.dispose);
    await tester.pumpWidget(
      AppScope(
        notifier: state,
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const SearchScreen(),
        ),
      ),
    );

    // Ready state (nothing typed yet, indexing finished).
    expect(find.textContaining('screenshots are ready'), findsOneWidget);

    // Results state.
    await tester.enterText(find.byType(TextField), 'total');
    await tester.pump();
    expect(find.text('5 matches'), findsOneWidget);
    expect(find.text('Electricity bill, KSEB'), findsOneWidget);

    // No-results state.
    await tester.enterText(find.byType(TextField), 'passport');
    await tester.pump();
    expect(find.text('No matches for “passport”'), findsOneWidget);
    expect(find.text('Open settings'), findsOneWidget);
  });
}
