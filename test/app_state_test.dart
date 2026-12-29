import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shotsearch/data/app_database.dart';
import 'package:shotsearch/services/media_source.dart';
import 'package:shotsearch/state/app_state.dart';

import 'fakes.dart';

MediaItem item(String id, {int modified = 1, int day = 1, String? album}) =>
    MediaItem(
      assetId: id,
      takenAt: DateTime(2026, 12, day),
      modifiedAt: DateTime.fromMillisecondsSinceEpoch(modified),
      width: 100,
      height: 200,
      albumId: album,
    );

void main() {
  late FakeMediaSource media;
  late FakeOcrService ocr;
  late FakeImportService importer;
  late AppState state;

  setUp(() {
    media = FakeMediaSource(items: [item('a1'), item('a2')]);
    ocr = FakeOcrService({
      '/fake/a1.jpg': 'Electricity bill KSEB Total payable 1248',
      '/fake/a2.jpg': 'More Supermarket Total 862.50',
    });
    importer = FakeImportService();
    state = AppState(
      db: AppDatabase.memory(),
      media: media,
      ocr: ocr,
      importer: importer,
    );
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

  test('granting permission indexes all screenshots and fills the home grid', () async {
    await grantAndFinish();
    expect(state.permissionGranted, isTrue);
    expect(state.totalCount, 2);
    expect(state.indexedCount, 2);
    expect(state.failedCount, 0);
    expect(state.pendingCount, 0);
    expect(state.lastScanAt, isNotNull);
    expect(state.indexedItems.map((h) => h.assetId).toList(), ['a1', 'a2']);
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

  test('imported image is indexed, searchable and survives rescans', () async {
    await grantAndFinish();
    ocr.texts['/fake/imports/import-1.jpg'] = 'Boarding pass gate 12 seat 4A';

    final hit = await state.importImage(
      Uint8List.fromList([1, 2, 3]),
      extension: 'jpg',
    );
    expect(hit, isNotNull);
    expect(hit!.source, 'import');
    expect(hit.assetId, 'import-1');
    expect(state.importing, isFalse);
    expect(state.indexedCount, 3);
    expect(state.indexedItems.first.assetId, 'import-1');
    expect((await state.search('boarding')).single.assetId, 'import-1');

    await state.startScan();
    await state.waitForIdle();
    expect((await state.search('boarding')), isNotEmpty);

    await state.restartIndexing();
    await state.waitForIdle();
    expect((await state.search('boarding')), isNotEmpty);
    expect(state.indexedCount, 3);
    expect(state.indexedItems.length, 3);
  });

  test('failed import returns null and leaves the index unchanged', () async {
    await grantAndFinish();
    ocr.failPaths.add('/fake/imports/import-1.jpg');
    final hit = await state.importImage(
      Uint8List.fromList([1, 2, 3]),
      extension: 'jpg',
    );
    expect(hit, isNull);
    expect(state.importing, isFalse);
    expect(state.indexedCount, 2);
    expect(state.indexedItems.length, 2);
  });

  test('default selection scans screenshots and is labelled so', () async {
    await grantAndFinish();
    expect(state.selectedAlbumIds, isNull);
    expect(state.albumSelectionLabel, 'Screenshots only');
    expect(media.listImagesCalls.last, isNull);
  });

  test('selected albums filter the scan and persist', () async {
    media.items = [
      item('a1', day: 2, album: 'screens'),
      item('a2', day: 1, album: 'receipts'),
    ];
    ocr.texts['/fake/a1.jpg'] = 'Screenshot note';
    ocr.texts['/fake/a2.jpg'] = 'Receipt total 500';
    await grantAndFinish();
    expect(state.indexedCount, 2);

    await state.setSelectedAlbums({'receipts'});
    await state.waitForIdle();
    expect(state.selectedAlbumIds, {'receipts'});
    expect(state.albumSelectionLabel, '1 album selected');
    expect(media.listImagesCalls.last, {'receipts'});
    expect(state.totalCount, 1);
    expect(state.indexedCount, 1);
    expect(state.indexedItems.single.assetId, 'a2');
    expect(await state.search('screenshot'), isEmpty);
    expect((await state.search('receipt')).single.assetId, 'a2');
    expect(await state.db.getMeta('selected_albums'), contains('receipts'));

    await state.setSelectedAlbums({'screens', 'receipts'});
    await state.waitForIdle();
    expect(state.albumSelectionLabel, '2 albums selected');
    expect(state.totalCount, 2);
    expect(state.indexedCount, 2);
  });

  test('saved album selection is restored on next launch', () async {
    await state.db.setMeta('selected_albums', '["receipts","screens"]');
    await state.init();
    expect(state.selectedAlbumIds, {'receipts', 'screens'});
    expect(state.albumSelectionLabel, '2 albums selected');
  });

  test('an empty album selection is ignored', () async {
    await grantAndFinish();
    await state.setSelectedAlbums({});
    expect(state.selectedAlbumIds, isNull);
    expect(state.albumSelectionLabel, 'Screenshots only');
  });

  test('suggestions follow indexed content and committed searches only', () async {
    await state.init();
    expect(state.suggestions, isEmpty);
    media.permission = true;
    await state.grantPermission();
    await state.waitForIdle();
    expect(state.suggestions, contains('total'));
    expect(state.suggestions, isNot(contains('wifi')));

    expect(await state.search('super'), isNotEmpty);
    expect(state.suggestions.first, isNot('super'));

    await state.commitSearch('super');
    expect(state.suggestions.first, 'super');

    await state.commitSearch('zzzz');
    expect(state.suggestions.first, 'super');

    await state.commitSearch('electricity');
    expect(state.suggestions.take(2).toList(), ['electricity', 'super']);
  });

  test('removeHistory updates recent searches and suggestions', () async {
    await grantAndFinish();
    await state.commitSearch('total');
    await state.commitSearch('super');
    expect(state.recentSearches.take(2).toList(), ['super', 'total']);
    await state.removeHistory('super');
    expect(state.recentSearches, ['total']);
    expect(state.recentSearches, isNot(contains('super')));
    expect(state.suggestions.first, 'total');
  });

  test('imported thumbnail is read from its thumb file when present', () async {
    await grantAndFinish();
    final hit = await state.importImage(
      Uint8List.fromList([1, 2, 3]),
      extension: 'jpg',
    );
    expect(hit, isNotNull);
    expect(await state.thumbnailFor(hit!), isNull);
  });
}
