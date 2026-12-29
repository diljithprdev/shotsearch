import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

import '../data/app_database.dart';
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
    return [
      for (final item in items)
        {
          'assetId': item.assetId,
          'title': item.title,
          'tag': _tagFor(item, state.suggestions),
          'takenAt': item.takenAt.millisecondsSinceEpoch,
        },
    ];
  }

  static String _tagFor(SearchHit item, List<String> suggestions) {
    final lower = item.text.toLowerCase();
    for (final raw in suggestions) {
      final query = raw.trim();
      if (query.length < 2) continue;
      final pattern = RegExp(
        '(^|[^a-z0-9])${RegExp.escape(query.toLowerCase())}([^a-z0-9]|\$)',
      );
      if (pattern.hasMatch(lower)) return _titleCase(query);
    }
    final title = item.title.trim();
    if (title.isEmpty) return 'Screenshot';
    final first = title.split(RegExp(r'\s+')).first;
    final short = first.length > 14 ? first.substring(0, 14) : first;
    return _titleCase(short);
  }

  static String _titleCase(String value) {
    if (value.isEmpty) return value;
    if (value.length <= 3 && RegExp(r'^[A-Za-z]+$').hasMatch(value)) {
      return value.toUpperCase();
    }
    return value[0].toUpperCase() + value.substring(1);
  }

}
