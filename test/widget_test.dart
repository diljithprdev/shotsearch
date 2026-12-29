import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shotsearch/data/app_database.dart';
import 'package:shotsearch/main.dart';
import 'package:shotsearch/screens/search_screen.dart';
import 'package:shotsearch/state/app_state.dart';
import 'package:shotsearch/theme/app_theme.dart';

import 'fakes.dart';

void main() {
  testWidgets('Welcome screen explains privacy and asks for photo access', (
    tester,
  ) async {
    final state = AppState(
      db: AppDatabase.memory(),
      media: FakeMediaSource(),
      ocr: FakeOcrService({}),
    );
    addTearDown(state.dispose);
    await tester.pumpWidget(ShotsearchApp(state: state));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('launch-splash')), findsNothing);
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
    final db = AppDatabase.memory();
    await db.saveIndexed(
      assetId: 'a1',
      title: 'Electricity bill, KSEB',
      text: 'KSEB Electricity bill Total payable ₹1,248',
      takenAt: DateTime(2026, 12, 12).millisecondsSinceEpoch,
      modifiedAt: 1,
    );
    await db.saveIndexed(
      assetId: 'a2',
      title: 'More Supermarket',
      text: 'More Supermarket Rice Total ₹862.50 paid by UPI',
      takenAt: DateTime(2026, 12, 8).millisecondsSinceEpoch,
      modifiedAt: 1,
    );
    final state =
        AppState(db: db, media: FakeMediaSource(), ocr: FakeOcrService({}))
          ..permissionGranted = true
          ..indexedCount = 2
          ..totalCount = 2;
    await state.refreshIndexed();
    addTearDown(state.dispose);

    await tester.pumpWidget(
      AppScope(
        notifier: state,
        child: MaterialApp(theme: AppTheme.light(), home: const SearchScreen()),
      ),
    );
    expect(find.text('Your screenshots'), findsOneWidget);
    expect(find.text('2 indexed'), findsOneWidget);
    expect(find.text('Camera'), findsOneWidget);
    expect(find.text('Upload'), findsOneWidget);
    expect(find.text('total'), findsOneWidget);
    expect(find.text('wifi'), findsNothing);
    expect(state.suggestions.first, 'total');

    // Typing (debounced search) must not create history entries.
    await tester.enterText(find.byType(TextField), 'bil');
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pumpAndSettle();
    expect(find.text('1 match'), findsOneWidget);
    expect(state.suggestions, isNot(contains('bil')));
    expect(state.suggestions.first, 'total');

    // Submitting the search commits it to history.
    await tester.enterText(find.byType(TextField), 'bill');
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pumpAndSettle();
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(state.suggestions.first, 'bill');
    expect(state.suggestions, isNot(contains('bil')));

    await tester.tap(find.byTooltip('Clear search'));
    await tester.pumpAndSettle();
    expect(find.text('bill'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'total');
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pumpAndSettle();
    expect(find.text('2 matches'), findsOneWidget);
    expect(find.text('Electricity bill, KSEB'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'passport');
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pumpAndSettle();
    expect(find.text('No matches for “passport”'), findsOneWidget);
    expect(find.text('Open settings'), findsOneWidget);
  });
}
