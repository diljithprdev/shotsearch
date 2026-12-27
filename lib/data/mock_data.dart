/// Mock screenshots and pure search/snippet helpers used while the real
/// OCR + database pipeline is not wired up yet (Phase 1).
class MockScreenshot {
  const MockScreenshot({
    required this.id,
    required this.title,
    required this.text,
    required this.date,
    this.paperTitle,
    this.paperSubtitle,
    this.paperLines,
  });

  final String id;
  final String title;

  /// Full OCR-like text of the screenshot.
  final String text;
  final DateTime date;

  /// Optional overrides for the receipt artwork on the detail screen.
  final String? paperTitle;
  final String? paperSubtitle;
  final List<String>? paperLines;
}

final List<MockScreenshot> mockScreenshots = [
  MockScreenshot(
    id: 'kseb',
    title: 'Electricity bill, KSEB',
    date: DateTime(2026, 12, 12),
    text:
        'KSEB Electricity bill Consumer no. 115 432 889 Total payable ₹1,248 due 24 Dec 2026',
  ),
  MockScreenshot(
    id: 'supermarket',
    title: 'More Supermarket',
    date: DateTime(2026, 12, 8),
    text:
        'More Supermarket 8 Dec 2026, 6:42 pm Rice 5 kg 320.00 Coconut oil 1 L 286.50 Tea powder 256.00 Total ₹862.50 paid by UPI',
    paperTitle: 'MORE SUPERMARKET',
    paperSubtitle: '8 Dec 2026, 6:42 pm',
    paperLines: [
      'Rice 5 kg ........ 320.00',
      'Coconut oil 1 L .. 286.50',
      'Tea powder ....... 256.00',
      'Total ₹862.50',
    ],
  ),
  MockScreenshot(
    id: 'order',
    title: 'Order confirmed',
    date: DateTime(2026, 11, 29),
    text:
        'Order confirmed USB-C cable × 2 order total ₹598 Delivery by Tue 2 Dec',
  ),
  MockScreenshot(
    id: 'bus',
    title: 'Bus ticket, KSRTC',
    date: DateTime(2026, 11, 21),
    text:
        'Bus ticket, KSRTC Vyttila to Vaikom 21 Nov 2026, 8:10 am Seat 12A total fare ₹74',
  ),
  MockScreenshot(
    id: 'pharmacy',
    title: 'Pharmacy receipt',
    date: DateTime(2026, 11, 3),
    text: 'Pharmacy receipt Invoice 4471 net total ₹215 Paid by card',
  ),
  MockScreenshot(
    id: 'otp',
    title: 'Bank OTP',
    date: DateTime(2026, 12, 10),
    text:
        '482913 is your OTP for UPI transaction of ₹1,248 at More Supermarket. Do not share this OTP with anyone.',
  ),
  MockScreenshot(
    id: 'wifi',
    title: 'Home WiFi',
    date: DateTime(2026, 12, 5),
    text:
        'Home WiFi Network: MTB-5G Password: sunrise4821 Connected, signal strong',
  ),
  MockScreenshot(
    id: 'movie',
    title: 'Movie ticket',
    date: DateTime(2026, 12, 1),
    text: 'PVR Cinemas 2 tickets · seat F12, F13 · show 7:30 pm · BookMyShow',
  ),
  MockScreenshot(
    id: 'train',
    title: 'Train ticket',
    date: DateTime(2026, 11, 15),
    text:
        'IRCTC train ticket Ernakulam to Thrissur 15 Nov 2026, 6:05 am Coach S4 seat 32',
  ),
];

const List<String> _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

String formatDate(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

/// Splits a user query into lowercase search tokens.
List<String> queryTokens(String query) => query
    .toLowerCase()
    .trim()
    .split(RegExp(r'\s+'))
    .where((t) => t.isNotEmpty)
    .toList();

/// Mock version of the future FTS5 search: every token must appear in the
/// title or text (case-insensitive).
List<MockScreenshot> searchMock(String query) {
  final tokens = queryTokens(query);
  if (tokens.isEmpty) return const [];
  return mockScreenshots.where((s) {
    final haystack = '${s.title} ${s.text}'.toLowerCase();
    return tokens.every(haystack.contains);
  }).toList();
}

/// Returns a short window of [text] around the first matched token, with
/// ellipses where text was cut.
String buildSnippet(String text, String query, {int before = 30, int after = 70}) {
  final clean = text.replaceAll(RegExp(r'\s+'), ' ').trim();
  final tokens = queryTokens(query);
  if (tokens.isEmpty) return clean;
  final lower = clean.toLowerCase();
  var idx = -1;
  var matchLen = 0;
  for (final t in tokens) {
    final i = lower.indexOf(t);
    if (i >= 0 && (idx < 0 || i < idx)) {
      idx = i;
      matchLen = t.length;
    }
  }
  if (idx < 0) {
    return clean.length <= before + after
        ? clean
        : '${clean.substring(0, before + after).trimRight()}…';
  }
  var start = idx - before;
  if (start < 0) start = 0;
  if (start > 0) {
    final sp = clean.indexOf(' ', start);
    if (sp >= 0 && sp < idx) start = sp + 1;
  }
  var end = idx + matchLen + after;
  if (end > clean.length) end = clean.length;
  if (end < clean.length) {
    final sp = clean.lastIndexOf(' ', end);
    if (sp > idx + matchLen) end = sp;
  }
  final snippet = clean.substring(start, end).trim();
  final prefix = start > 0 ? '…' : '';
  final suffix = end < clean.length ? '…' : '';
  return '$prefix$snippet$suffix';
}
