import 'dart:async';

import 'package:flutter/widgets.dart';

/// Makes [AppState] available to every widget below it and rebuilds them
/// when it notifies.
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState notifier, required super.child})
      : super(notifier: notifier);

  static AppState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;
}

/// Phase 1 mock state: permission flag, simulated indexing progress and a few
/// settings. Real gallery/OCR/database services replace the fake numbers later.
class AppState extends ChangeNotifier {
  AppState({this.permissionGranted = false});

  bool permissionGranted;
  bool indexing = false;
  int totalCount = 210;
  int failedCount = 3;
  int indexedCount = 34;
  String lastScanLabel = 'today at 9:14 am';
  bool includeOtherAlbums = false;

  Timer? _timer;

  int get pendingCount =>
      (totalCount - indexedCount - failedCount).clamp(0, totalCount);

  double get progress => totalCount == 0 ? 0 : indexedCount / totalCount;

  int get percent => (progress * 100).round();

  /// Called from the Welcome screen after the user allows photo access.
  void grantPermission() {
    permissionGranted = true;
    _startIndexing();
    notifyListeners();
  }

  void _startIndexing() {
    indexing = true;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(milliseconds: 200), (_) {
      final target = totalCount - failedCount;
      if (indexedCount + 3 >= target) {
        indexedCount = target;
        _timer?.cancel();
        _timer = null;
        indexing = false;
        lastScanLabel = 'just now';
      } else {
        indexedCount += 3;
      }
      notifyListeners();
    });
  }

  void restartIndexing() {
    indexedCount = 0;
    _startIndexing();
    notifyListeners();
  }

  void toggleOtherAlbums(bool value) {
    includeOtherAlbums = value;
    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
