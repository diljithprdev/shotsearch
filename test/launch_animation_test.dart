import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shotsearch/data/app_database.dart';
import 'package:shotsearch/main.dart';
import 'package:shotsearch/screens/search_screen.dart';
import 'package:shotsearch/state/app_state.dart';
import 'package:shotsearch/widgets/search_field.dart';

import 'fakes.dart';

void main() {
  AppState homeState() =>
      AppState(
          db: AppDatabase.memory(),
          media: FakeMediaSource(),
          ocr: FakeOcrService({}),
        )
        ..permissionGranted = true
        ..indexedCount = 0
        ..totalCount = 0;

  testWidgets('launch splash plays then hands off to home', (tester) async {
    final state = homeState();
    addTearDown(state.dispose);
    await tester.pumpWidget(ShotsearchApp(state: state));

    expect(find.byKey(const ValueKey('launch-splash')), findsOneWidget);
    expect(find.text('Shotsearch'), findsNWidgets(2));

    await tester.pump(const Duration(milliseconds: 700));
    expect(find.byKey(const ValueKey('launch-splash')), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 700));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('launch-splash')), findsNothing);
    expect(find.text('Shotsearch'), findsOneWidget);
    expect(find.byType(SearchField), findsOneWidget);
  });

  testWidgets('reduced motion crossfades in 200 ms and skips the timeline', (
    tester,
  ) async {
    tester.binding.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(
      tester.binding.platformDispatcher.clearAccessibilityFeaturesTestValue,
    );
    final state = homeState();
    addTearDown(state.dispose);
    await tester.pumpWidget(ShotsearchApp(state: state));

    expect(find.byKey(const ValueKey('launch-splash')), findsOneWidget);
    expect(find.text('Shotsearch'), findsNWidgets(2));

    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const ValueKey('launch-splash')), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 120));
    await tester.pump();
    expect(find.byKey(const ValueKey('launch-splash')), findsNothing);
    expect(find.text('Shotsearch'), findsOneWidget);
  });

  test('title rect for the flight is keyed to the home title', () {
    expect(const SearchScreen().launch, isNull);
  });
}
