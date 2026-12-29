import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shotsearch/data/app_database.dart';
import 'package:shotsearch/screens/search_screen.dart';
import 'package:shotsearch/state/app_state.dart';
import 'package:shotsearch/theme/app_theme.dart';

import 'fakes.dart';

void main() {
  testWidgets('widget search action runs the query and records history', (
    tester,
  ) async {
    final db = AppDatabase.memory();
    await db.saveIndexed(
      assetId: 'a1',
      title: 'Electricity bill, KSEB',
      text: 'KSEB Electricity bill Total payable 1248',
      takenAt: DateTime(2026, 12, 12).millisecondsSinceEpoch,
      modifiedAt: 1,
    );
    final state = AppState(
      db: db,
      media: FakeMediaSource(permission: true),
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

    state.setWidgetAction({
      'id': 'tap-1',
      'action': 'search',
      'query': 'total',
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pumpAndSettle();

    expect(find.text('1 match'), findsOneWidget);
    expect(find.text('Electricity bill, KSEB'), findsOneWidget);
    expect(state.suggestions.first, 'total');
    expect(state.takeWidgetAction(), isNull);
  });

  testWidgets('widget focus action focuses the search field', (tester) async {
    final state = AppState(
      db: AppDatabase.memory(),
      media: FakeMediaSource(permission: true),
      ocr: FakeOcrService({}),
    )..permissionGranted = true;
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

    state.setWidgetAction({'id': 'tap-2', 'action': 'focus_search'});
    await tester.pump();
    await tester.pump();

    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.focusNode?.hasFocus, isTrue);
  });
}
