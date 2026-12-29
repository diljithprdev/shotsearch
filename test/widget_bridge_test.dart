import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shotsearch/data/app_database.dart';
import 'package:shotsearch/services/widget_bridge.dart';
import 'package:shotsearch/state/app_state.dart';

import 'fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('buildPayload carries status, suggestions, history and recents', () async {
    final db = AppDatabase.memory();
    await db.saveIndexed(
      assetId: 'a1',
      title: 'Electricity bill, KSEB',
      text: 'KSEB Electricity bill Total payable 1248',
      takenAt: DateTime(2026, 12, 12).millisecondsSinceEpoch,
      modifiedAt: 1,
    );
    await db.recordSearch('total');
    final state = AppState(
      db: db,
      media: FakeMediaSource(permission: true),
      ocr: FakeOcrService({}),
    );
    addTearDown(state.dispose);
    state
      ..permissionGranted = true
      ..indexedCount = 1
      ..failedCount = 0
      ..totalCount = 3
      ..lastScanAt = DateTime(2026, 12, 29, 10, 30);
    await state.refreshIndexed();

    expect(state.recentSearches, ['total']);
    final payload = WidgetBridge.buildPayload(
      state,
      recent: const [
        {
          'assetId': 'a1',
          'title': 'Electricity bill, KSEB',
          'takenAt': 1000,
          'thumbPath': '/tmp/a1.png',
        },
      ],
    );
    expect(payload['version'], 1);
    expect(payload['permissionGranted'], true);
    expect(payload['indexed'], 1);
    expect(payload['total'], 3);
    expect(payload['pending'], 2);
    expect(payload['percent'], 33);
    expect(payload['lastScanAt'], startsWith('2026-12-29T10:30'));
    expect(payload['suggestions'], contains('total'));
    expect(payload['recentSearches'], ['total']);
    final recent = payload['recent'] as List;
    expect(recent.single, {
      'assetId': 'a1',
      'title': 'Electricity bill, KSEB',
      'takenAt': 1000,
      'thumbPath': '/tmp/a1.png',
    });

    state.suggestions = List.generate(12, (i) => 'word$i');
    state.recentSearches = List.generate(12, (i) => 'q$i');
    final capped = WidgetBridge.buildPayload(state);
    expect((capped['suggestions'] as List).length, WidgetBridge.maxSuggestions);
    expect((capped['recentSearches'] as List).length, WidgetBridge.maxSuggestions);
  });

  test('push sends JSON payload over the widget channel', () async {
    MethodCall? captured;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(widgetChannel, (call) async {
          captured = call;
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(widgetChannel, null),
    );

    await WidgetBridge.push({'indexed': 4, 'suggestions': ['total']});

    expect(captured?.method, 'updateWidget');
    final args = captured!.arguments as Map;
    final decoded = jsonDecode(args['payload'] as String) as Map;
    expect(decoded['indexed'], 4);
    expect(decoded['suggestions'], ['total']);
  });

  test('init delivers pending and warm widget actions once', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(widgetChannel, (call) async {
          if (call.method == 'getPendingAction') {
            return {
              'id': 'cold-1',
              'action': 'search',
              'query': 'total',
            };
          }
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(widgetChannel, null),
    );

    final received = <Map<String, dynamic>>[];
    await WidgetBridge.init(received.add);
    expect(received.single['action'], 'search');
    expect(received.single['query'], 'total');

    Future<void> nativeCall(Map<String, dynamic> action) async {
      final data = const StandardMethodCodec().encodeMethodCall(
        MethodCall('onWidgetAction', action),
      );
      await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .handlePlatformMessage(widgetChannel.name, data, (_) {});
    }

    await nativeCall({'id': 'cold-1', 'action': 'search', 'query': 'total'});
    expect(received.length, 1);

    await nativeCall({'id': 'warm-2', 'action': 'camera'});
    expect(received.length, 2);
    expect(received.last['action'], 'camera');
  });
}
