import 'package:flutter_test/flutter_test.dart';
import 'package:shotsearch/data/search_query.dart';

void main() {
  group('parseQueryTokens', () {
    test('lowercases and splits on whitespace and punctuation', () {
      expect(parseQueryTokens('  Total, DUE 24-Dec '), [
        'total',
        'due',
        '24',
        'dec',
      ]);
    });

    test('drops punctuation-only input', () {
      expect(parseQueryTokens('"" ** ---'), isEmpty);
    });

    test('keeps unicode letters and digits', () {
      expect(parseQueryTokens('₹1,248 café'), ['1', '248', 'café']);
    });
  });

  group('buildFtsMatch', () {
    test('quotes every token and prefix-matches the last one', () {
      expect(buildFtsMatch(['order', '598']), '"order" "598"*');
    });

    test('neutralises FTS operators', () {
      expect(buildFtsMatch(['or', 'not']), '"or" "not"*');
    });
  });
}
