import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';

import 'search_query.dart';

part 'app_database.g.dart';

class ImageRecords extends Table {
  @override
  String get tableName => 'images';

  IntColumn get id => integer().autoIncrement()();
  TextColumn get assetId => text().unique()();
  TextColumn get title => text().withDefault(const Constant(''))();
  TextColumn get body => text().withDefault(const Constant(''))();
  IntColumn get takenAt => integer()();
  IntColumn get modifiedAt => integer()();
  IntColumn get width => integer().withDefault(const Constant(0))();
  IntColumn get height => integer().withDefault(const Constant(0))();

  TextColumn get status => text()();
  IntColumn get indexedAt => integer().nullable()();
}

class MetaEntries extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

class SearchHit {
  const SearchHit({
    required this.id,
    required this.assetId,
    required this.title,
    required this.text,
    required this.snippet,
    required this.takenAt,
  });

  final int id;
  final String assetId;
  final String title;
  final String text;

  // Matched words are wrapped in \u0001 ... \u0002 by FTS5 snippet().
  final String snippet;
  final DateTime takenAt;
}

class IndexedAsset {
  const IndexedAsset({required this.modifiedAt, required this.status});

  final int modifiedAt;
  final String status;
}

class DbCounts {
  const DbCounts({required this.done, required this.failed});

  final int done;
  final int failed;
}

@DriftDatabase(tables: [ImageRecords, MetaEntries])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  factory AppDatabase.open(String path) => AppDatabase(NativeDatabase(File(path)));

  AppDatabase.memory() : super(NativeDatabase.memory());

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await customStatement(
        "CREATE VIRTUAL TABLE images_fts USING fts5("
        "text, image_id UNINDEXED, tokenize='unicode61 remove_diacritics 2')",
      );
    },
  );

  Future<Map<String, IndexedAsset>> getIndexedAssets() async {
    final rows = await select(imageRecords).get();
    return {
      for (final r in rows)
        r.assetId: IndexedAsset(modifiedAt: r.modifiedAt, status: r.status),
    };
  }

  Future<DbCounts> getCounts() async {
    final rows = await customSelect(
      'SELECT status, COUNT(*) AS c FROM images GROUP BY status',
    ).get();
    var done = 0;
    var failed = 0;
    for (final row in rows) {
      final status = row.read<String>('status');
      final count = row.read<int>('c');
      if (status == 'done') done = count;
      if (status == 'failed') failed = count;
    }
    return DbCounts(done: done, failed: failed);
  }

  Future<int> _upsert(ImageRecordsCompanion row, String assetId) async {
    final existing = await (select(
      imageRecords,
    )..where((t) => t.assetId.equals(assetId))).getSingleOrNull();
    if (existing == null) return into(imageRecords).insert(row);
    await (update(imageRecords)..where((t) => t.id.equals(existing.id))).write(row);
    return existing.id;
  }

  Future<void> saveIndexed({
    required String assetId,
    required String title,
    required String text,
    required int takenAt,
    required int modifiedAt,
    int width = 0,
    int height = 0,
  }) async {
    await transaction(() async {
      final id = await _upsert(
        ImageRecordsCompanion.insert(
          assetId: assetId,
          title: Value(title),
          body: Value(text),
          takenAt: takenAt,
          modifiedAt: modifiedAt,
          width: Value(width),
          height: Value(height),
          status: 'done',
          indexedAt: Value(DateTime.now().millisecondsSinceEpoch),
        ),
        assetId,
      );
      await customStatement('DELETE FROM images_fts WHERE image_id = ?', [id]);
      await customStatement(
        'INSERT INTO images_fts(text, image_id) VALUES (?, ?)',
        [text, id],
      );
    });
  }

  Future<void> saveFailed({
    required String assetId,
    required int takenAt,
    required int modifiedAt,
  }) async {
    await transaction(() async {
      final id = await _upsert(
        ImageRecordsCompanion.insert(
          assetId: assetId,
          takenAt: takenAt,
          modifiedAt: modifiedAt,
          status: 'failed',
        ),
        assetId,
      );
      await customStatement('DELETE FROM images_fts WHERE image_id = ?', [id]);
    });
  }

  Future<void> deleteAssets(Iterable<String> assetIds) async {
    await transaction(() async {
      for (final assetId in assetIds) {
        final row = await (select(
          imageRecords,
        )..where((t) => t.assetId.equals(assetId))).getSingleOrNull();
        if (row == null) continue;
        await customStatement('DELETE FROM images_fts WHERE image_id = ?', [row.id]);
        await (delete(imageRecords)..where((t) => t.id.equals(row.id))).go();
      }
    });
  }

  Future<void> clearAll() async {
    await transaction(() async {
      await customStatement('DELETE FROM images_fts');
      await delete(imageRecords).go();
    });
  }

  Future<String?> getMeta(String key) async {
    final row = await (select(
      metaEntries,
    )..where((t) => t.key.equals(key))).getSingleOrNull();
    return row?.value;
  }

  Future<void> setMeta(String key, String value) async {
    await into(metaEntries).insertOnConflictUpdate(
      MetaEntriesCompanion.insert(key: key, value: value),
    );
  }

  Future<List<SearchHit>> search(String query, {bool newestFirst = false}) async {
    final tokens = parseQueryTokens(query);
    if (tokens.isEmpty) return const [];
    final match = buildFtsMatch(tokens);
    final orderBy = newestFirst ? 'i.taken_at DESC' : 'bm25(images_fts)';
    final rows = await customSelect(
      'SELECT i.id, i.asset_id, i.title, i.body, i.taken_at, '
      "snippet(images_fts, 0, char(1), char(2), '…', 12) AS snip "
      'FROM images_fts JOIN images i ON i.id = images_fts.image_id '
      "WHERE images_fts MATCH ? AND i.status = 'done' "
      'ORDER BY $orderBy LIMIT 100',
      variables: [Variable.withString(match)],
    ).get();
    return [
      for (final r in rows)
        SearchHit(
          id: r.read<int>('id'),
          assetId: r.read<String>('asset_id'),
          title: r.read<String>('title'),
          text: r.read<String>('body'),
          snippet: r.read<String>('snip'),
          takenAt: DateTime.fromMillisecondsSinceEpoch(r.read<int>('taken_at')),
        ),
    ];
  }
}
