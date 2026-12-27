import 'package:flutter_test/flutter_test.dart';
import 'package:shotsearch/data/app_database.dart';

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
}
