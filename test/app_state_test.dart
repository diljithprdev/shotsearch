import 'package:flutter_test/flutter_test.dart';
import 'package:shotsearch/data/app_database.dart';
import 'package:shotsearch/services/media_source.dart';
import 'package:shotsearch/state/app_state.dart';

import 'fakes.dart';

MediaItem item(String id, {int modified = 1, int day = 1}) => MediaItem(
  assetId: id,
  takenAt: DateTime(2026, 12, day),
  modifiedAt: DateTime.fromMillisecondsSinceEpoch(modified),
  width: 100,
  height: 200,
);

void main() {
  late FakeMediaSource media;
  late FakeOcrService ocr;
  late AppState state;

  setUp(() {
    media = FakeMediaSource(items: [item('a1'), item('a2')]);
    ocr = FakeOcrService({
      '/fake/a1.jpg': 'Electricity bill KSEB Total payable 1248',
      '/fake/a2.jpg': 'More Supermarket Total 862.50',
    });
    state = AppState(db: AppDatabase.memory(), media: media, ocr: ocr);
  });

  tearDown(() => state.dispose());

  Future<void> grantAndFinish() async {
    await state.init();
    media.permission = true;
    expect(await state.grantPermission(), isTrue);
    await state.waitForIdle();
  }

  test('without permission the app stays on Welcome and indexes nothing', () async {
    await state.init();
    expect(state.permissionGranted, isFalse);
    expect(state.indexedCount, 0);
    expect(ocr.calls, isEmpty);
  });

  test('granting permission indexes all screenshots and search works', () async {
    await grantAndFinish();
    expect(state.permissionGranted, isTrue);
    expect(state.totalCount, 2);
    expect(state.indexedCount, 2);
    expect(state.failedCount, 0);
    expect(state.pendingCount, 0);
    expect(state.lastScanAt, isNotNull);
    final hits = await state.search('total');
    expect(hits.length, 2);
    expect((await state.search('super')).single.assetId, 'a2');
  });

  test('incremental scan skips unchanged images and re-reads changed ones', () async {
    await grantAndFinish();
    expect(ocr.calls.length, 2);

    await state.startScan();
    await state.waitForIdle();
    expect(ocr.calls.length, 2);

    media.items = [item('a1', modified: 2), item('a2')];
    ocr.texts['/fake/a1.jpg'] = 'Updated electricity bill';
    await state.startScan();
    await state.waitForIdle();
    expect(ocr.calls.length, 3);
    expect(state.indexedCount, 2);
    expect((await state.search('updated')).single.assetId, 'a1');
  });

  test('deleted gallery images leave the index', () async {
    await grantAndFinish();
    media.items = [item('a2')];
    await state.startScan();
    await state.waitForIdle();
    expect(state.totalCount, 1);
    expect(state.indexedCount, 1);
    expect(await state.search('electricity'), isEmpty);
  });

  test('OCR failures are counted and do not stop the scan', () async {
    ocr.failPaths.add('/fake/a1.jpg');
    await grantAndFinish();
    expect(state.indexedCount, 1);
    expect(state.failedCount, 1);
    expect(state.pendingCount, 0);
    expect((await state.search('supermarket')).single.assetId, 'a2');
  });

  test('restartIndexing re-reads everything', () async {
    await grantAndFinish();
    expect(ocr.calls.length, 2);
    await state.restartIndexing();
    await state.waitForIdle();
    expect(ocr.calls.length, 4);
    expect(state.indexedCount, 2);
  });
}
