import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shotsearch/data/app_database.dart';
import 'package:shotsearch/debug_log.dart';
import 'package:shotsearch/services/media_source.dart';
import 'package:shotsearch/state/app_state.dart';

import 'fakes.dart';

void main() {
  late Directory temp;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('shotsearch_log_test');
    await DebugLog.init(directoryOverride: temp);
  });

  tearDown(() async {
    await DebugLog.flush();
    if (await temp.exists()) await temp.delete(recursive: true);
  });

  test('writes info and error lines to the log file', () async {
    DebugLog.info('test', 'hello operation');
    DebugLog.error('test', 'boom', StateError('bad'), StackTrace.current);
    await DebugLog.flush();

    final file = File(p.join(temp.path, 'logs', 'shotsearch-debug.log'));
    expect(file.existsSync(), isTrue);
    final text = await file.readAsString();
    expect(text, contains('Log file:'));
    expect(text, contains('I/test hello operation'));
    expect(text, contains('E/test boom :: Bad state: bad'));
  });

  test('indexing and search operations are logged', () async {
    final media = FakeMediaSource(
      permission: true,
      items: [
        MediaItem(
          assetId: 'a1',
          takenAt: DateTime(2026, 12, 1),
          modifiedAt: DateTime(2026, 12, 1),
          width: 10,
          height: 20,
        ),
      ],
    );
    final ocr = FakeOcrService({'/fake/a1.jpg': 'Electricity bill Total 1248'});
    final state = AppState(db: AppDatabase.memory(), media: media, ocr: ocr);
    await state.init();
    await state.waitForIdle();
    await state.search('total');
    state.dispose();
    await DebugLog.flush();

    final text = await File(DebugLog.filePath!).readAsString();
    expect(text, contains('I/app init: permissionGranted=true'));
    expect(text, contains('I/scan start: forceReindex=false'));
    expect(text, contains('I/ocr ok a1 chars='));
    expect(text, contains('I/scan done processed=1/1'));
    expect(text, contains('I/search query="total"'));
  });
}
