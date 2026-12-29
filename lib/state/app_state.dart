import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';

import '../data/app_database.dart';
import '../debug_log.dart';
import '../services/import_service.dart';
import '../services/media_source.dart';
import '../services/ocr_service.dart';
import '../util/format.dart';

class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState notifier, required super.child})
    : super(notifier: notifier);

  static AppState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;
}

class AppState extends ChangeNotifier {
  AppState({
    required this.db,
    required this.media,
    required this.ocr,
    ImportService? importer,
  }) : importer = importer ?? FileImportService();

  final AppDatabase db;
  final MediaSource media;
  final OcrService ocr;
  final ImportService importer;

  bool permissionGranted = false;
  bool indexing = false;
  bool importing = false;
  int totalCount = 0;
  int indexedCount = 0;
  int failedCount = 0;
  DateTime? lastScanAt;
  Set<String>? selectedAlbumIds;
  List<SearchHit> indexedItems = const [];
  List<String> suggestions = const [];
  List<String> recentSearches = const [];
  Map<String, dynamic>? _widgetAction;

  bool _scanning = false;
  bool _disposed = false;
  final Map<String, Future<Uint8List?>> _thumbFutures = {};
  final Map<String, Future<Uint8List?>> _albumThumbFutures = {};
  final Map<String, Future<String?>> _pathFutures = {};

  String get albumSelectionLabel {
    final ids = selectedAlbumIds;
    if (ids == null) return 'Screenshots only';
    return ids.length == 1 ? '1 album selected' : '${ids.length} albums selected';
  }

  int get pendingCount =>
      (totalCount - indexedCount - failedCount).clamp(0, totalCount);

  double get progress => totalCount == 0 ? 0 : indexedCount / totalCount;

  int get percent => (progress * 100).round();

  String get lastScanLabel =>
      lastScanAt == null ? 'never' : formatLastScan(lastScanAt!);

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> init() async {
    try {
      permissionGranted = await media.hasPermission();
      DebugLog.info('app', 'init: permissionGranted=$permissionGranted');
      await _loadState();
      await refreshIndexed();
      _notify();
      if (permissionGranted) unawaited(startScan());
    } catch (e, s) {
      DebugLog.error('app', 'init failed', e, s);
    }
  }

  Future<void> _loadState() async {
    final counts = await db.getCounts();
    indexedCount = counts.done;
    failedCount = counts.failed;
    totalCount = counts.done + counts.failed;
    final stored = await db.getMeta('lastScanAt');
    if (stored != null) lastScanAt = DateTime.tryParse(stored);
    final storedAlbums = await db.getMeta('selected_albums');
    if (storedAlbums != null && storedAlbums.isNotEmpty) {
      try {
        final ids = (jsonDecode(storedAlbums) as List).whereType<String>().toSet();
        if (ids.isNotEmpty) selectedAlbumIds = ids;
      } catch (e, s) {
        DebugLog.error('db', 'selected_albums parse failed', e, s);
      }
    }
    DebugLog.info(
      'db',
      'state loaded: indexed=$indexedCount failed=$failedCount imported=${counts.imported} '
      'selectedAlbums=$selectedAlbumIds lastScan=$stored',
    );
  }

  Future<void> refreshIndexed() async {
    try {
      indexedItems = await db.listIndexed();
      suggestions = await db.suggestions();
      recentSearches = await db.recentSearches(limit: 8);
    } catch (e, s) {
      DebugLog.error('db', 'refreshIndexed failed', e, s);
    }
    _notify();
  }

  void setWidgetAction(Map<String, dynamic> action) {
    _widgetAction = action;
    _notify();
  }

  Map<String, dynamic>? takeWidgetAction() {
    final action = _widgetAction;
    _widgetAction = null;
    return action;
  }

  Future<bool> grantPermission() async {
    DebugLog.info('perm', 'requestPermission called');
    try {
      final granted = await media.requestPermission();
      DebugLog.info('perm', 'requestPermission result: granted=$granted');
      if (granted) {
        permissionGranted = true;
        _notify();
        unawaited(startScan());
      }
      return granted;
    } catch (e, s) {
      DebugLog.error('perm', 'requestPermission failed', e, s);
      return false;
    }
  }

  Future<void> waitForIdle() async {
    while (_scanning) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
  }

  Future<void> runBackgroundScan() async {
    try {
      await _loadState();
      await startScan();
    } catch (e, s) {
      DebugLog.error('bg', 'background scan failed', e, s);
    }
  }

  Future<void> startScan({bool forceReindex = false}) async {
    if (_scanning || _disposed) {
      DebugLog.info(
        'scan',
        'startScan skipped (scanning=$_scanning disposed=$_disposed)',
      );
      return;
    }
    _scanning = true;
    indexing = true;
    _notify();
    final scanWatch = Stopwatch()..start();
    DebugLog.info(
      'scan',
      'start: forceReindex=$forceReindex selectedAlbums=$selectedAlbumIds',
    );
    try {
      if (forceReindex) await db.clearGallery();
      final items = await media.listImages(albumIds: selectedAlbumIds);
      final existing = await db.getIndexedAssets();
      final currentIds = {for (final m in items) m.assetId};
      final removed = existing.keys
          .where((id) => !currentIds.contains(id))
          .toList();
      if (removed.isNotEmpty) await db.deleteAssets(removed);

      final counts = await db.getCounts();
      totalCount = items.length + counts.imported;
      indexedCount = counts.done;
      failedCount = counts.failed;
      _notify();

      final pending = items.where((m) {
        final e = existing[m.assetId];
        return e == null || e.modifiedAt != m.modifiedAt.millisecondsSinceEpoch;
      }).toList();
      DebugLog.info(
        'scan',
        'gallery=${items.length} imported=${counts.imported} existing=${existing.length} '
        'removed=${removed.length} pending=${pending.length} indexed=$indexedCount failed=$failedCount',
      );

      var done = 0;
      for (final item in pending) {
        if (_disposed) break;
        final prev = existing[item.assetId];
        final itemWatch = Stopwatch()..start();
        try {
          final path = await media.filePath(item.assetId);
          if (path == null) throw StateError('No file for ${item.assetId}');
          final text = (await ocr.recognizeFile(path)).trim();
          await db.saveIndexed(
            assetId: item.assetId,
            title: deriveTitle(text),
            text: text,
            takenAt: item.takenAt.millisecondsSinceEpoch,
            modifiedAt: item.modifiedAt.millisecondsSinceEpoch,
            width: item.width,
            height: item.height,
          );
          if (prev == null) {
            indexedCount++;
          } else if (prev.status == 'failed') {
            failedCount = (failedCount - 1).clamp(0, totalCount);
            indexedCount++;
          }
          done++;
          DebugLog.info(
            'ocr',
            'ok ${item.assetId} chars=${text.length} ms=${itemWatch.elapsedMilliseconds}',
          );
          await refreshIndexed();
        } catch (e, s) {
          try {
            await db.saveFailed(
              assetId: item.assetId,
              takenAt: item.takenAt.millisecondsSinceEpoch,
              modifiedAt: item.modifiedAt.millisecondsSinceEpoch,
            );
          } catch (dbError, dbStack) {
            DebugLog.error(
              'db',
              'saveFailed ${item.assetId} failed',
              dbError,
              dbStack,
            );
          }
          if (prev == null) {
            failedCount++;
          } else if (prev.status == 'done') {
            indexedCount = (indexedCount - 1).clamp(0, totalCount);
            failedCount++;
          }
          DebugLog.error(
            'ocr',
            'failed ${item.assetId} ms=${itemWatch.elapsedMilliseconds}',
            e,
            s,
          );
          _notify();
        }
      }

      lastScanAt = DateTime.now();
      await db.setMeta('lastScanAt', lastScanAt!.toIso8601String());
      DebugLog.info(
        'scan',
        'done processed=$done/${pending.length} indexed=$indexedCount '
        'failed=$failedCount ms=${scanWatch.elapsedMilliseconds}',
      );
    } catch (e, s) {
      DebugLog.error('scan', 'scan aborted', e, s);
    } finally {
      _scanning = false;
      indexing = false;
      if (!_disposed) {
        final counts = await db.getCounts();
        indexedCount = counts.done;
        failedCount = counts.failed;
        await refreshIndexed();
      }
    }
  }

  Future<void> restartIndexing() async {
    DebugLog.info('scan', 'restartIndexing requested');
    if (_scanning) return;
    await startScan(forceReindex: true);
  }

  Future<void> setSelectedAlbums(Set<String> ids) async {
    if (ids.isEmpty) return;
    DebugLog.info('settings', 'selectedAlbums=$ids');
    selectedAlbumIds = {...ids};
    await db.setMeta('selected_albums', jsonEncode(selectedAlbumIds!.toList()));
    _notify();
    if (!_scanning) unawaited(startScan());
  }

  Future<List<AlbumInfo>> listAlbums() => media.listAlbums();

  Future<Uint8List?> albumThumbnail(String albumId) =>
      _albumThumbFutures.putIfAbsent(albumId, () async {
        try {
          return await media.albumThumbnail(albumId);
        } catch (e, s) {
          DebugLog.error('media', 'albumThumbnail failed for $albumId', e, s);
          return null;
        }
      });

  Future<SearchHit?> importImage(
    Uint8List bytes, {
    required String extension,
  }) async {
    if (_disposed || importing) return null;
    importing = true;
    _notify();
    final watch = Stopwatch()..start();
    try {
      final prepared = await importer.save(bytes, extension: extension);
      DebugLog.info(
        'import',
        'saved ${prepared.assetId} local=${prepared.localPath} thumb=${prepared.thumbPath}',
      );
      final text = (await ocr.recognizeFile(prepared.localPath)).trim();
      final now = DateTime.now().millisecondsSinceEpoch;
      await db.saveIndexed(
        assetId: prepared.assetId,
        title: deriveTitle(text),
        text: text,
        takenAt: now,
        modifiedAt: now,
        source: 'import',
        localPath: prepared.localPath,
        thumbPath: prepared.thumbPath,
      );
      await _loadState();
      await refreshIndexed();
      DebugLog.info(
        'import',
        'ok ${prepared.assetId} chars=${text.length} ms=${watch.elapsedMilliseconds}',
      );
      for (final hit in indexedItems) {
        if (hit.assetId == prepared.assetId) return hit;
      }
      return null;
    } catch (e, s) {
      DebugLog.error('import', 'failed', e, s);
      return null;
    } finally {
      importing = false;
      _notify();
    }
  }

  Future<List<SearchHit>> search(String query, {bool newestFirst = false}) async {
    final watch = Stopwatch()..start();
    try {
      final hits = await db.search(query, newestFirst: newestFirst);
      DebugLog.info(
        'search',
        'query="$query" newest=$newestFirst hits=${hits.length} ms=${watch.elapsedMilliseconds}',
      );
      return hits;
    } catch (e, s) {
      DebugLog.error('search', 'query="$query" failed', e, s);
      return const [];
    }
  }

  Future<void> commitSearch(String query) async {
    final clean = query.trim();
    if (clean.length < 2) return;
    try {
      final hits = await db.search(clean);
      if (hits.isEmpty) {
        DebugLog.info('search', 'commit skipped (no hits): "$clean"');
        return;
      }
      await db.recordSearch(clean);
      suggestions = await db.suggestions();
      recentSearches = await db.recentSearches(limit: 8);
      DebugLog.info(
        'search',
        'commit="$clean" suggestions=${suggestions.join(",")}',
      );
      _notify();
    } catch (e, s) {
      DebugLog.error('search', 'commit "$clean" failed', e, s);
    }
  }

  Future<void> removeHistory(String query) async {
    try {
      await db.deleteSearch(query);
      recentSearches = await db.recentSearches(limit: 8);
      suggestions = await db.suggestions();
      DebugLog.info(
        'search',
        'history removed="$query" suggestions=${suggestions.join(",")}',
      );
      _notify();
    } catch (e, s) {
      DebugLog.error('search', 'remove history "$query" failed', e, s);
    }
  }

  Future<Uint8List?> thumbnailFor(SearchHit item) =>
      _thumbFutures.putIfAbsent(item.assetId, () async {
        try {
          final thumb = item.thumbPath;
          if (thumb != null && thumb.isNotEmpty) {
            final file = File(thumb);
            if (await file.exists()) return await file.readAsBytes();
          }
          if (item.source == 'import') {
            final local = item.localPath;
            if (local != null) {
              final file = File(local);
              if (await file.exists()) return await file.readAsBytes();
            }
            return null;
          }
          return await media.thumbnail(item.assetId, 120, 160);
        } catch (e, s) {
          DebugLog.error('thumb', 'thumbnail failed for ${item.assetId}', e, s);
          return null;
        }
      });

  Future<String?> filePathFor(SearchHit item) =>
      _pathFutures.putIfAbsent(item.assetId, () async {
        try {
          if (item.source == 'import' && item.localPath != null) {
            return item.localPath;
          }
          final path = await media.filePath(item.assetId);
          if (path == null) {
            DebugLog.info('media', 'filePath not found for ${item.assetId}');
          }
          return path;
        } catch (e, s) {
          DebugLog.error('media', 'filePath failed for ${item.assetId}', e, s);
          return null;
        }
      });

  @override
  void dispose() {
    DebugLog.info('app', 'dispose');
    _disposed = true;
    unawaited(ocr.close());
    unawaited(db.close());
    super.dispose();
  }
}
