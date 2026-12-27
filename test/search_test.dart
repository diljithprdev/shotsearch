import 'package:flutter_test/flutter_test.dart';
import 'package:shotsearch/data/mock_data.dart';

void main() {
  group('mock search', () {
    test('"total" finds the five receipt-like screenshots', () {
      expect(searchMock('total').length, 5);
    });

    test('all words must match, case-insensitively', () {
      final results = searchMock('TOTAL fare');
      expect(results.length, 1);
      expect(results.single.title, 'Bus ticket, KSRTC');
    });

    test('suggestion chips all find at least one screenshot', () {
      for (final word in const ['invoice', 'OTP', 'ticket', 'wifi']) {
        expect(searchMock(word), isNotEmpty, reason: 'query "$word"');
      }
    });

    test('unmatched query returns nothing', () {
      expect(searchMock('passport'), isEmpty);
    });
  });

  group('snippet', () {
    test('keeps the matched word and trims the start with an ellipsis', () {
      final s = buildSnippet(
        'KSEB Electricity bill Consumer no. 115 432 889 Total payable ₹1,248 due 24 Dec 2026',
        'total',
      );
      expect(s.toLowerCase(), contains('total'));
      expect(s.startsWith('…'), isTrue);
      expect(s, endsWith('2026'));
    });

    test('short text is returned whole', () {
      expect(buildSnippet('Order confirmed', 'order'), 'Order confirmed');
    });
  });
}
