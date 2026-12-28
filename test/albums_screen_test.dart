import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shotsearch/data/app_database.dart';
import 'package:shotsearch/screens/albums_screen.dart';
import 'package:shotsearch/services/media_source.dart';
import 'package:shotsearch/state/app_state.dart';
import 'package:shotsearch/theme/app_theme.dart';

import 'fakes.dart';

const _albums = [
  AlbumInfo(id: 'screens', name: 'Screenshots', count: 5),
  AlbumInfo(id: 'receipts', name: 'Receipts', count: 3),
];

Future<void> _pumpUntilIdle(WidgetTester tester, AppState state) async {
  for (var i = 0; i < 100 && state.indexing; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  testWidgets('albums screen lists albums and saves toggled selection', (
    tester,
  ) async {
    final media = FakeMediaSource(
      permission: true,
      albums: _albums,
      items: [
        MediaItem(
          assetId: 'a1',
          takenAt: DateTime(2026, 12, 1),
          modifiedAt: DateTime(2026, 12, 1),
          width: 10,
          height: 10,
          albumId: 'screens',
        ),
        MediaItem(
          assetId: 'a2',
          takenAt: DateTime(2026, 12, 2),
          modifiedAt: DateTime(2026, 12, 2),
          width: 10,
          height: 10,
          albumId: 'receipts',
        ),
      ],
    );
    final ocr = FakeOcrService({
      '/fake/a1.jpg': 'screenshot note',
      '/fake/a2.jpg': 'receipt total 500',
    });
    final state = AppState(
      db: AppDatabase.memory(),
      media: media,
      ocr: ocr,
    );
    await state.init();
    addTearDown(state.dispose);

    await tester.pumpWidget(
      AppScope(
        notifier: state,
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const AlbumsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _pumpUntilIdle(tester, state);

    expect(find.text('Screenshots'), findsOneWidget);
    expect(find.text('Receipts'), findsOneWidget);
    expect(find.text('5 photos'), findsOneWidget);
    expect(find.text('3 photos'), findsOneWidget);

    final checkboxes = tester
        .widgetList<Checkbox>(find.byType(Checkbox))
        .toList();
    expect(checkboxes[0].value, isTrue);
    expect(checkboxes[1].value, isFalse);

    await tester.tap(find.text('Receipts'));
    await tester.pumpAndSettle();
    await _pumpUntilIdle(tester, state);

    expect(state.selectedAlbumIds, {'screens', 'receipts'});
    final after = tester.widgetList<Checkbox>(find.byType(Checkbox)).toList();
    expect(after[0].value, isTrue);
    expect(after[1].value, isTrue);
    expect(state.totalCount, 2);
    expect(state.indexedCount, 2);
  });

  testWidgets('the last selected album cannot be deselected', (tester) async {
    final media = FakeMediaSource(permission: true, albums: _albums);
    final state = AppState(
      db: AppDatabase.memory(),
      media: media,
      ocr: FakeOcrService({}),
    );
    await state.db.setMeta('selected_albums', '["screens"]');
    await state.init();
    addTearDown(state.dispose);

    await tester.pumpWidget(
      AppScope(
        notifier: state,
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const AlbumsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Screenshots'));
    await tester.pump();

    expect(find.text('Keep at least one album selected'), findsOneWidget);
    expect(state.selectedAlbumIds, {'screens'});
  });
}
