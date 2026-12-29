import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shotsearch/data/app_database.dart';
import 'package:shotsearch/screens/search_screen.dart';
import 'package:shotsearch/state/app_state.dart';
import 'package:shotsearch/theme/app_theme.dart';

import 'fakes.dart';

void main() {
  testWidgets('history icon shows and long press can cancel or remove entry', (
    tester,
  ) async {
    final db = AppDatabase.memory();
    await db.saveIndexed(
      assetId: 'a1',
      title: 'KSEB office note',
      text: 'Electricity office note',
      takenAt: DateTime(2026, 12, 12).millisecondsSinceEpoch,
      modifiedAt: 1,
    );
    await db.recordSearch('bill');
    final state = AppState(
      db: db,
      media: FakeMediaSource(),
      ocr: FakeOcrService({}),
    )
      ..permissionGranted = true
      ..indexedCount = 1
      ..totalCount = 1;
    await state.refreshIndexed();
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
    await tester.pump();

    final billChip = find.ancestor(
      of: find.text('bill'),
      matching: find.byType(OutlinedButton),
    );
    expect(
      find.descendant(
        of: billChip,
        matching: find.byIcon(Icons.history_rounded),
      ),
      findsOneWidget,
    );
    expect(find.text('bill'), findsOneWidget);

    await tester.longPress(find.text('bill'));
    await tester.pumpAndSettle();
    expect(find.text('Remove from history?'), findsOneWidget);
    expect(find.text('“bill” will be removed from your recent searches.'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);
    expect(find.text('Remove'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Remove from history?'), findsNothing);
    expect(find.text('bill'), findsOneWidget);
    expect(state.recentSearches, ['bill']);

    await tester.longPress(find.text('bill'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();

    expect(find.text('Remove from history?'), findsNothing);
    expect(find.text('bill'), findsNothing);
    expect(state.recentSearches, isEmpty);
  });
}
