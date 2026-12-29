import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../debug_log.dart';
import '../state/app_state.dart';

const MethodChannel widgetChannel = MethodChannel(
  'com.shotsearch.shotsearch/widget',
);

class WidgetBridge {
  WidgetBridge._();

  static const int maxSuggestions = 8;
  static const int maxRecent = 6;
  static const _debounceDelay = Duration(milliseconds: 800);

  static Timer? _debounce;
  static String? _lastActionId;

  static void attach(AppState state) {
    state.addListener(() => _schedule(state));
    _schedule(state);
  }

  static void _schedule(AppState state) {
    _debounce?.cancel();
    _debounce = Timer(_debounceDelay, () {
      unawaited(sync(state));
    });
  }

  static Future<void> init(ValueChanged<Map<String, dynamic>> onAction) async {
    widgetChannel.setMethodCallHandler((call) async {
      if (call.method == 'onWidgetAction' && call.arguments is Map) {
        _deliver(Map<String, dynamic>.from(call.arguments as Map), onAction);
      }
      return null;
    });
    try {
      final pending = await widgetChannel.invokeMethod<dynamic>(
        'getPendingAction',
      );
      if (pending is Map) {
        _deliver(Map<String, dynamic>.from(pending), onAction);
      }
    } on MissingPluginException {
      // No native bridge (iOS, tests without a mock).
    } catch (e, s) {
      DebugLog.error('widget', 'getPendingAction failed', e, s);
    }
  }

  static void _deliver(
    Map<String, dynamic> action,
    ValueChanged<Map<String, dynamic>> onAction,
  ) {
    final id = action['id']?.toString();
    if (id != null && id == _lastActionId) return;
    _lastActionId = id;
    DebugLog.info(
      'widget',
      'action=${action['action']} query=${action['query']} assetId=${action['assetId']}',
    );
    onAction(action);
  }

  static Future<void> sync(AppState state) async {
    if (!Platform.isAndroid) return;
    try {
      final recent = await _recentPayload(state);
      await push(buildPayload(state, recent: recent));
    } catch (e, s) {
      DebugLog.error('widget', 'sync failed', e, s);
    }
  }

  static Map<String, dynamic> buildPayload(
    AppState state, {
    List<Map<String, dynamic>> recent = const [],
  }) => {
    'version': 1,
    'updatedAt': DateTime.now().millisecondsSinceEpoch,
    'permissionGranted': state.permissionGranted,
    'indexing': state.indexing,
    'importing': state.importing,
    'indexed': state.indexedCount,
    'total': state.totalCount,
    'failed': state.failedCount,
    'pending': state.pendingCount,
    'percent': state.percent,
    'lastScanAt': state.lastScanAt?.toIso8601String(),
    'suggestions': state.suggestions.take(maxSuggestions).toList(),
    'recentSearches': state.recentSearches.take(maxSuggestions).toList(),
    'recent': recent,
  };

  static Future<void> push(Map<String, dynamic> payload) async {
    await widgetChannel.invokeMethod<void>('updateWidget', {
      'payload': jsonEncode(payload),
    });
  }

  static Future<List<Map<String, dynamic>>> _recentPayload(
    AppState state,
  ) async {
    final items = state.indexedItems.take(maxRecent).toList();
    final thumbs = <String, String>{};
    if (!state.indexing) {
      try {
        final base = await getApplicationDocumentsDirectory();
        final dir = Directory(p.join(base.path, 'widget_thumbs'));
        if (!await dir.exists()) await dir.create(recursive: true);
        final wanted = <String>{};
        for (final item in items) {
          final name = _thumbName(item.assetId);
          wanted.add(name);
          final file = File(p.join(dir.path, name));
          if (!await file.exists()) {
            final bytes = await state.thumbnailFor(item);
            if (bytes != null) await file.writeAsBytes(bytes, flush: true);
          }
          if (await file.exists()) thumbs[item.assetId] = file.path;
        }
        await for (final entity in dir.list()) {
          if (entity is File && !wanted.contains(p.basename(entity.path))) {
            try {
              await entity.delete();
            } catch (_) {}
          }
        }
      } catch (e, s) {
        DebugLog.error('widget', 'thumbnail export failed', e, s);
      }
    }
    return [
      for (final item in items)
        {
          'assetId': item.assetId,
          'title': item.title,
          'takenAt': item.takenAt.millisecondsSinceEpoch,
          'thumbPath': thumbs[item.assetId],
        },
    ];
  }

  static String _thumbName(String assetId) {
    final safe = assetId.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    final short = safe.length > 40 ? safe.substring(0, 40) : safe;
    var hash = 0;
    for (final unit in assetId.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    return '${short}_$hash.png';
  }
}
