import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shotsearch/data/app_database.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase.memory());
  tearDown(() => db.close());

  Future<void> seed() async {
    final rows = <(String, String, String, DateTime)>[
      ('a1', 'Electricity bill, KSEB', 'KSEB Electricity bill Consumer no. 115 432 889 Total payable ₹1,248 due 24 Dec 2026', DateTime(2026, 12, 12)),
      ('a2', 'More Supermarket', 'More Supermarket 8 Dec 2026 Rice 5 kg 320.00 Total ₹862.50 paid by UPI', DateTime(2026, 12, 8)),
      ('a3', 'Order confirmed', 'Order confirmed USB-C cable × 2 order total ₹598', DateTime(2026, 11, 29)),
      ('a4', 'Bus ticket, KSRTC', 'Bus ticket, KSRTC Vyttila to Vaikom total fare ₹74', DateTime(2026, 11, 21)),
      ('a5', 'Pharmacy receipt', 'Pharmacy receipt Invoice 4471 net total ₹215', DateTime(2026, 11, 3)),
      ('a6', 'Home WiFi', 'Home WiFi Network: MTB-5G Password: sunrise4821', DateTime(2026, 12, 5)),
    ];
    for (final (assetId, title, text, date) in rows) {
      await db.saveIndexed(
        assetId: assetId,
        title: title,
        text: text,
        takenAt: date.millisecondsSinceEpoch,
        modifiedAt: 1,
      );
    }
  }

  test('finds every image containing the word, with highlighted snippets', () async {
    await seed();
    final hits = await db.search('total');
    expect(hits.length, 5);
    for (final hit in hits) {
      expect(hit.snippet, contains('\u0001'));
      expect(hit.snippet.toLowerCase(), contains('total'));
    }
  });

  test('the last token is a prefix query', () async {
    await seed();
    final hits = await db.search('super');
    expect(hits.single.assetId, 'a2');
  });

  test('newest sort orders by date descending', () async {
    await seed();
    final hits = await db.search('total', newestFirst: true);
    expect(hits.map((h) => h.assetId).toList(), ['a1', 'a2', 'a3', 'a4', 'a5']);
  });

  test('all tokens must match', () async {
    await seed();
    final hits = await db.search('TOTAL fare');
    expect(hits.single.assetId, 'a4');
  });

  test('FTS syntax characters are treated as plain text', () async {
    await seed();
    await expectLater(db.search('"total" OR (bad'), completes);
    expect(await db.search('***'), isEmpty);
    expect(await db.search('   '), isEmpty);
  });

  test('deleting an asset removes it from the index', () async {
    await seed();
    await db.deleteAssets(['a2']);
    expect(await db.search('supermarket'), isEmpty);
    expect((await db.getCounts()).done, 5);
  });

  test('re-saving an asset replaces its indexed text', () async {
    await seed();
    await db.saveIndexed(
      assetId: 'a2',
      title: 'Refund receipt',
      text: 'Refund receipt ₹200',
      takenAt: DateTime(2026, 12, 8).millisecondsSinceEpoch,
      modifiedAt: 2,
    );
    expect(await db.search('supermarket'), isEmpty);
    expect((await db.search('refund')).single.assetId, 'a2');
  });

  test('failed images are counted but never searchable', () async {
    await seed();
    await db.saveFailed(
      assetId: 'a7',
      takenAt: DateTime(2026, 12, 1).millisecondsSinceEpoch,
      modifiedAt: 1,
    );
    final counts = await db.getCounts();
    expect(counts.done, 6);
    expect(counts.failed, 1);
    expect(await db.search('a7'), isEmpty);
  });

  test('clearAll empties both tables', () async {
    await seed();
    await db.clearAll();
    final counts = await db.getCounts();
    expect(counts.done, 0);
    expect(await db.search('total'), isEmpty);
  });

  test('imported images are listed newest first with their paths', () async {
    await seed();
    await db.saveIndexed(
      assetId: 'import-1',
      title: 'Boarding pass',
      text: 'Boarding pass gate 12',
      takenAt: DateTime(2027, 1, 1).millisecondsSinceEpoch,
      modifiedAt: 1,
      source: 'import',
      localPath: '/data/imports/import-1.jpg',
      thumbPath: '/data/thumbs/import-1.png',
    );
    final items = await db.listIndexed();
    expect(items.first.assetId, 'import-1');
    expect(items.first.source, 'import');
    expect(items.first.localPath, '/data/imports/import-1.jpg');
    expect(items.first.thumbPath, '/data/thumbs/import-1.png');
    expect(items.length, 7);
    expect((await db.search('boarding')).single.assetId, 'import-1');
  });

  test('clearGallery keeps imported images, counts report them separately', () async {
    await seed();
    await db.saveIndexed(
      assetId: 'import-1',
      title: 'Boarding pass',
      text: 'Boarding pass gate 12',
      takenAt: DateTime(2027, 1, 1).millisecondsSinceEpoch,
      modifiedAt: 1,
      source: 'import',
      localPath: '/data/imports/import-1.jpg',
    );
    final before = await db.getCounts();
    expect(before.done, 7);
    expect(before.imported, 1);

    await db.clearGallery();
    final after = await db.getCounts();
    expect(after.done, 1);
    expect(after.imported, 1);
    expect(await db.search('total'), isEmpty);
    expect((await db.search('boarding')).single.assetId, 'import-1');
    final assets = await db.getIndexedAssets();
    expect(assets, isEmpty);
  });

  test('suggestions come from indexed content, without stopwords or bare numbers', () async {
    await seed();
    final suggestions = await db.suggestions();
    expect(suggestions, isNotEmpty);
    expect(suggestions, contains('total'));
    expect(suggestions.length, lessThanOrEqualTo(5));
    for (final word in suggestions) {
      expect(word.length, greaterThanOrEqualTo(3));
      expect(RegExp(r'^\d+$').hasMatch(word), isFalse);
    }
  });

  test('content suggestions drop single-image noise and non-letter tokens', () async {
    await seed();
    await db.saveIndexed(
      assetId: 'noise',
      title: 'Notes',
      text: 'oadd oadd qwxz abc123',
      takenAt: DateTime(2027, 2, 1).millisecondsSinceEpoch,
      modifiedAt: 1,
    );
    final suggestions = await db.suggestions();
    expect(suggestions, contains('total'));
    expect(suggestions, isNot(contains('oadd')));
    expect(suggestions, isNot(contains('qwxz')));
    expect(suggestions, isNot(contains('abc123')));
  });

  test('single-image words are used only for tiny libraries', () async {
    await db.saveIndexed(
      assetId: 'only',
      title: 'Solo',
      text: 'boarding pass gate',
      takenAt: 1,
      modifiedAt: 1,
    );
    final suggestions = await db.suggestions();
    expect(suggestions, containsAll(['boarding', 'pass', 'gate']));
  });

  test('search history is recorded and ranked ahead of content terms', () async {
    await seed();
    await db.recordSearch('  Invoice  ');
    await db.recordSearch('invoice');
    await db.recordSearch('Total');
    expect(await db.recentSearches(), ['total', 'invoice']);
    final suggestions = await db.suggestions();
    expect(suggestions.take(2).toList(), ['total', 'invoice']);
    expect(suggestions.toSet().length, suggestions.length);
    await db.recordSearch('x');
    expect(await db.recentSearches(), ['total', 'invoice']);
  });

  test('deleting search history drops the entry from recent searches', () async {
    await seed();
    await db.recordSearch('Invoice');
    await db.recordSearch('Total');
    expect(await db.recentSearches(), ['total', 'invoice']);
    await db.deleteSearch('  INVOICE ');
    expect(await db.recentSearches(), ['total']);
    expect(await db.recentSearches(limit: 8), isNot(contains('invoice')));
    expect((await db.search('invoice')).single.assetId, 'a5');
  });

  test('migrates a v1 database without losing indexed rows', () async {
    final dir = await Directory.systemTemp.createTemp('shotsearch_mig');
    final file = p.join(dir.path, 'old.db');
    final raw = sqlite3.open(file);
    raw.execute('''
      CREATE TABLE images (
        id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
        asset_id TEXT NOT NULL UNIQUE,
        title TEXT NOT NULL DEFAULT '',
        body TEXT NOT NULL DEFAULT '',
        taken_at INTEGER NOT NULL,
        modified_at INTEGER NOT NULL,
        width INTEGER NOT NULL DEFAULT 0,
        height INTEGER NOT NULL DEFAULT 0,
        status TEXT NOT NULL,
        indexed_at INTEGER
      )
    ''');
    raw.execute(
      'CREATE TABLE meta_entries (key TEXT NOT NULL PRIMARY KEY, value TEXT NOT NULL)',
    );
    raw.execute(
      "CREATE VIRTUAL TABLE images_fts USING fts5(text, image_id UNINDEXED, "
      "tokenize='unicode61 remove_diacritics 2')",
    );
    raw.execute(
      "INSERT INTO images(asset_id, title, body, taken_at, modified_at, status) "
      "VALUES ('a1', 'Old receipt', 'Old receipt total 500', 1, 1, 'done')",
    );
    raw.execute(
      "INSERT INTO images_fts(text, image_id) VALUES ('Old receipt total 500', 1)",
    );
    raw.execute('PRAGMA user_version = 1');
    raw.close();

    final upgraded = AppDatabase(NativeDatabase(File(file)));
    final hits = await upgraded.search('total');
    expect(hits.single.assetId, 'a1');
    expect(hits.single.source, 'gallery');
    final items = await upgraded.listIndexed();
    expect(items.single.assetId, 'a1');
    expect((await upgraded.getCounts()).done, 1);
    expect(await upgraded.suggestions(), contains('total'));
    await upgraded.recordSearch('receipt');
    expect((await upgraded.suggestions()).first, 'receipt');
    await upgraded.close();
    await dir.delete(recursive: true);
  });
}
