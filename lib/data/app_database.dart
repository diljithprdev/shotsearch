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
  TextColumn get source => text().withDefault(const Constant('gallery'))();
  TextColumn get localPath => text().nullable()();
  TextColumn get thumbPath => text().nullable()();
}

class MetaEntries extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

class SearchHistory extends Table {
  TextColumn get query => text()();
  IntColumn get lastUsedAt => integer()();
  IntColumn get useCount => integer().withDefault(const Constant(1))();

  @override
  Set<Column> get primaryKey => {query};
}

const Set<String> _stopwords = {
  'the', 'and', 'for', 'you', 'your', 'with', 'that', 'this', 'have', 'from',
  'are', 'was', 'were', 'will', 'not', 'but', 'can', 'has', 'had', 'they',
  'them', 'their', 'there', 'here', 'what', 'when', 'where', 'which', 'who',
  'how', 'all', 'any', 'our', 'out', 'use', 'using', 'more', 'most', 'other',
  'into', 'than', 'then', 'too', 'very', 'just', 'also', 'only', 'over',
  'such', 'some', 'about', 'after', 'before', 'between', 'under', 'again',
  'further', 'once', 'each', 'few', 'both', 'own', 'same',
  'per', 'via', 'its', 'his', 'her', 'she', 'him', 'one', 'two', 'may',
  'new', 'now', 'get', 'got', 'see', 'off', 'day', 'today', 'www', 'http',
  'https', 'com', 'org', 'net',
};

class SearchHit {
  const SearchHit({
    required this.id,
    required this.assetId,
    required this.title,
    required this.text,
    required this.snippet,
    required this.takenAt,
    this.source = 'gallery',
    this.localPath,
    this.thumbPath,
  });

  final int id;
  final String assetId;
  final String title;
  final String text;

  // Matched words are wrapped in \u0001 ... \u0002 by FTS5 snippet().
  final String snippet;
  final DateTime takenAt;
  final String source;
  final String? localPath;
  final String? thumbPath;
}

class IndexedAsset {
  const IndexedAsset({required this.modifiedAt, required this.status});

  final int modifiedAt;
  final String status;
}

class DbCounts {
  const DbCounts({
    required this.done,
    required this.failed,
    this.imported = 0,
  });

  final int done;
  final int failed;
  final int imported;
}

@DriftDatabase(tables: [ImageRecords, MetaEntries, SearchHistory])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  factory AppDatabase.open(String path) =>
      AppDatabase(NativeDatabase(File(path)));

  AppDatabase.memory() : super(NativeDatabase.memory());

  @override
  int get schemaVersion => 3;

  Future<void> _createSearchObjects() async {
    await customStatement(
      "CREATE VIRTUAL TABLE images_fts_vocab USING fts5vocab(images_fts, 'row')",
    );
    await customStatement(
      'CREATE TABLE IF NOT EXISTS search_history ('
      'query TEXT NOT NULL PRIMARY KEY, '
      'last_used_at INTEGER NOT NULL, '
      'use_count INTEGER NOT NULL DEFAULT 1)',
    );
  }

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await customStatement(
        "CREATE VIRTUAL TABLE images_fts USING fts5("
        "text, image_id UNINDEXED, tokenize='unicode61 remove_diacritics 2')",
      );
      await _createSearchObjects();
    },
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await customStatement(
          "ALTER TABLE images ADD COLUMN source TEXT NOT NULL DEFAULT 'gallery'",
        );
        await customStatement('ALTER TABLE images ADD COLUMN local_path TEXT');
        await customStatement('ALTER TABLE images ADD COLUMN thumb_path TEXT');
      }
      if (from < 3) {
        await _createSearchObjects();
      }
    },
  );

  Future<Map<String, IndexedAsset>> getIndexedAssets() async {
    final rows = await (select(
      imageRecords,
    )..where((t) => t.source.equals('gallery'))).get();
    return {
      for (final r in rows)
        r.assetId: IndexedAsset(modifiedAt: r.modifiedAt, status: r.status),
    };
  }

  Future<DbCounts> getCounts() async {
    final rows = await customSelect(
      'SELECT status, source, COUNT(*) AS c FROM images GROUP BY status, source',
    ).get();
    var done = 0;
    var failed = 0;
    var imported = 0;
    for (final row in rows) {
      final status = row.read<String>('status');
      final source = row.read<String>('source');
      final count = row.read<int>('c');
      if (status == 'done') {
        done += count;
        if (source == 'import') imported += count;
      }
      if (status == 'failed') failed += count;
    }
    return DbCounts(done: done, failed: failed, imported: imported);
  }

  Future<int> _upsert(ImageRecordsCompanion row, String assetId) async {
    final existing = await (select(
      imageRecords,
    )..where((t) => t.assetId.equals(assetId))).getSingleOrNull();
    if (existing == null) return into(imageRecords).insert(row);
    await (update(
      imageRecords,
    )..where((t) => t.id.equals(existing.id))).write(row);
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
    String source = 'gallery',
    String? localPath,
    String? thumbPath,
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
          source: Value(source),
          localPath: Value(localPath),
          thumbPath: Value(thumbPath),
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
        await customStatement('DELETE FROM images_fts WHERE image_id = ?', [
          row.id,
        ]);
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

  Future<void> clearGallery() async {
    await transaction(() async {
      await customStatement(
        "DELETE FROM images_fts WHERE image_id IN "
        "(SELECT id FROM images WHERE source = 'gallery')",
      );
      await (delete(
        imageRecords,
      )..where((t) => t.source.equals('gallery'))).go();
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

  static SearchHit _hitFromRow(QueryRow r, String snippet) => SearchHit(
    id: r.read<int>('id'),
    assetId: r.read<String>('asset_id'),
    title: r.read<String>('title'),
    text: r.read<String>('body'),
    snippet: snippet,
    takenAt: DateTime.fromMillisecondsSinceEpoch(r.read<int>('taken_at')),
    source: r.read<String>('source'),
    localPath: r.readNullable<String>('local_path'),
    thumbPath: r.readNullable<String>('thumb_path'),
  );

  Future<List<SearchHit>> search(String query, {bool newestFirst = false}) async {
    final tokens = parseQueryTokens(query);
    if (tokens.isEmpty) return const [];
    final match = buildFtsMatch(tokens);
    final orderBy = newestFirst ? 'i.taken_at DESC' : 'bm25(images_fts)';
    final rows = await customSelect(
      'SELECT i.id, i.asset_id, i.title, i.body, i.taken_at, i.source, '
      'i.local_path, i.thumb_path, '
      "snippet(images_fts, 0, char(1), char(2), '…', 12) AS snip "
      'FROM images_fts JOIN images i ON i.id = images_fts.image_id '
      "WHERE images_fts MATCH ? AND i.status = 'done' "
      'ORDER BY $orderBy LIMIT 100',
      variables: [Variable.withString(match)],
    ).get();
    return [for (final r in rows) _hitFromRow(r, r.read<String>('snip'))];
  }

  Future<List<SearchHit>> listIndexed({int limit = 300}) async {
    final rows = await customSelect(
      'SELECT i.id, i.asset_id, i.title, i.body, i.taken_at, i.source, '
      'i.local_path, i.thumb_path '
      "FROM images i WHERE i.status = 'done' ORDER BY i.taken_at DESC LIMIT ?",
      variables: [Variable.withInt(limit)],
    ).get();
    return [for (final r in rows) _hitFromRow(r, '')];
  }

  Future<void> recordSearch(String query) async {
    final clean = query.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();
    if (clean.length < 2 || clean.length > 60) return;
    final now = DateTime.now().microsecondsSinceEpoch;
    final existing = await (select(
      searchHistory,
    )..where((t) => t.query.equals(clean))).getSingleOrNull();
    if (existing == null) {
      await into(searchHistory).insert(
        SearchHistoryCompanion.insert(query: clean, lastUsedAt: now),
      );
    } else {
      await (update(searchHistory)..where((t) => t.query.equals(clean))).write(
        SearchHistoryCompanion(
          lastUsedAt: Value(now),
          useCount: Value(existing.useCount + 1),
        ),
      );
    }
  }

  Future<void> deleteSearch(String query) async {
    final clean = query.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();
    await (delete(searchHistory)..where((t) => t.query.equals(clean))).go();
  }

  Future<List<String>> recentSearches({int limit = 4}) async {
    final rows = await (select(searchHistory)
          ..orderBy([(t) => OrderingTerm.desc(t.lastUsedAt)])
          ..limit(limit))
        .get();
    return [for (final r in rows) r.query];
  }

  Future<List<String>> topIndexedTerms({int limit = 8}) async {
    final rows = await customSelect(
      'SELECT term, doc, cnt FROM images_fts_vocab '
      'WHERE doc > 0 ORDER BY doc DESC, cnt DESC LIMIT 200',
    ).get();
    final wordsOnly = RegExp(r'^[\p{L}]+$', unicode: true);
    final counts = await getCounts();
    final allowSingle = counts.done < 3;
    final shared = <String>[];
    final single = <String>[];
    for (final r in rows) {
      final term = r.read<String>('term');
      final doc = r.read<int>('doc');
      if (term.length < 3 || term.length > 20) continue;
      if (_stopwords.contains(term)) continue;
      if (!wordsOnly.hasMatch(term)) continue;
      final bucket = doc >= 2 ? shared : single;
      if (!bucket.contains(term)) bucket.add(term);
    }
    final terms = [...shared, if (allowSingle) ...single];
    return terms.take(limit).toList();
  }

  Future<List<String>> suggestions({int limit = 5}) async {
    final result = <String>[];
    final seen = <String>{};
    for (final q in await recentSearches(limit: limit)) {
      final clean = q.trim();
      if (clean.length < 2) continue;
      if (seen.add(clean.toLowerCase())) result.add(clean);
      if (result.length >= limit) return result;
    }
    for (final term in await topIndexedTerms(limit: limit)) {
      if (seen.add(term.toLowerCase())) result.add(term);
      if (result.length >= limit) break;
    }
    return result;
  }
}
