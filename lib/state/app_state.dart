import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';

import '../data/app_database.dart';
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
  AppState({required this.db, required this.media, required this.ocr});

  final AppDatabase db;
  final MediaSource media;
  final OcrService ocr;

  bool permissionGranted = false;
  bool indexing = false;
  int totalCount = 0;
  int indexedCount = 0;
  int failedCount = 0;
  DateTime? lastScanAt;
  bool includeOtherAlbums = false;

  bool _scanning = false;
  bool _disposed = false;
  final Map<String, Future<Uint8List?>> _thumbFutures = {};
  final Map<String, Future<String?>> _pathFutures = {};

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
    permissionGranted = await media.hasPermission();
    await _loadState();
    _notify();
    if (permissionGranted) unawaited(startScan());
  }

  Future<void> _loadState() async {
    final counts = await db.getCounts();
    indexedCount = counts.done;
    failedCount = counts.failed;
    totalCount = counts.done + counts.failed;
    final stored = await db.getMeta('lastScanAt');
    if (stored != null) lastScanAt = DateTime.tryParse(stored);
  }

  Future<bool> grantPermission() async {
    final granted = await media.requestPermission();
    if (granted) {
      permissionGranted = true;
      _notify();
      unawaited(startScan());
    }
    return granted;
  }

  Future<void> waitForIdle() async {
    while (_scanning) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
  }

  Future<void> startScan({bool forceReindex = false}) async {
    if (_scanning || _disposed) return;
    _scanning = true;
    indexing = true;
    _notify();
    try {
      if (forceReindex) await db.clearAll();
      final items = await media.listImages(
        includeAllAlbums: includeOtherAlbums,
      );
      final existing = await db.getIndexedAssets();
      final currentIds = {for (final m in items) m.assetId};
      final removed = existing.keys
          .where((id) => !currentIds.contains(id))
          .toList();
      if (removed.isNotEmpty) await db.deleteAssets(removed);

      totalCount = items.length;
      final counts = await db.getCounts();
      indexedCount = counts.done;
      failedCount = counts.failed;
      _notify();

      final pending = items.where((m) {
        final e = existing[m.assetId];
        return e == null || e.modifiedAt != m.modifiedAt.millisecondsSinceEpoch;
      }).toList();

      for (final item in pending) {
        if (_disposed) break;
        final prev = existing[item.assetId];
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
        } catch (_) {
          await db.saveFailed(
            assetId: item.assetId,
            takenAt: item.takenAt.millisecondsSinceEpoch,
            modifiedAt: item.modifiedAt.millisecondsSinceEpoch,
          );
          if (prev == null) {
            failedCount++;
          } else if (prev.status == 'done') {
            indexedCount = (indexedCount - 1).clamp(0, totalCount);
            failedCount++;
          }
        }
        _notify();
      }

      lastScanAt = DateTime.now();
      await db.setMeta('lastScanAt', lastScanAt!.toIso8601String());
    } catch (_) {
    } finally {
      _scanning = false;
      indexing = false;
      if (!_disposed) {
        final counts = await db.getCounts();
        indexedCount = counts.done;
        failedCount = counts.failed;
        _notify();
      }
    }
  }

  Future<void> restartIndexing() async {
    if (_scanning) return;
    await startScan(forceReindex: true);
  }

  Future<void> setIncludeOtherAlbums(bool value) async {
    if (includeOtherAlbums == value) return;
    includeOtherAlbums = value;
    _notify();
    if (!_scanning) unawaited(startScan());
  }

  Future<List<SearchHit>> search(String query, {bool newestFirst = false}) =>
      db.search(query, newestFirst: newestFirst);

  Future<Uint8List?> thumbnail(String assetId) => _thumbFutures.putIfAbsent(
    assetId,
    () => media.thumbnail(assetId, 120, 160),
  );

  Future<String?> filePath(String assetId) =>
      _pathFutures.putIfAbsent(assetId, () => media.filePath(assetId));

  @override
  void dispose() {
    _disposed = true;
    unawaited(ocr.close());
    unawaited(db.close());
    super.dispose();
  }
}
