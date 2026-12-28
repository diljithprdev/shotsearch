import 'dart:io';
import 'dart:ui';

import 'package:flutter/widgets.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:workmanager/workmanager.dart';

import 'data/app_database.dart';
import 'debug_log.dart';
import 'services/media_source.dart';
import 'services/ocr_service.dart';
import 'state/app_state.dart';

const String backgroundScanTask = 'shotsearchBackgroundScan';
const String _periodicTaskName = 'shotsearchPeriodicIndex';

// Best-effort: the OS decides when, and whether, this runs.
@pragma('vm:entry-point')
void backgroundCallbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    try {
      WidgetsFlutterBinding.ensureInitialized();
      DartPluginRegistrant.ensureInitialized();
      await DebugLog.init();
      DebugLog.info('bg', 'task=$task started');
      final dir = await getApplicationDocumentsDirectory();
      final state = AppState(
        db: AppDatabase.open(p.join(dir.path, 'shotsearch.db')),
        media: PhotoManagerMediaSource(),
        ocr: MlKitOcrService(),
      );
      await state.runBackgroundScan();
      await state.waitForIdle();
      DebugLog.info('bg', 'task=$task finished');
      await DebugLog.flush();
      state.dispose();
      return true;
    } catch (e, s) {
      DebugLog.error('bg', 'task=$task crashed', e, s);
      return true;
    }
  });
}

Future<void> initBackgroundIndexing() async {
  if (!Platform.isAndroid) return;
  try {
    await Workmanager().initialize(backgroundCallbackDispatcher);
    await Workmanager().registerPeriodicTask(
      _periodicTaskName,
      backgroundScanTask,
      frequency: const Duration(hours: 6),
      initialDelay: const Duration(minutes: 30),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
      constraints: Constraints(requiresBatteryNotLow: true),
    );
    DebugLog.info('bg', 'periodic task registered (6h, battery not low)');
  } catch (e, s) {
    DebugLog.error('bg', 'background indexing setup failed', e, s);
  }
}
