import 'package:material_ui/material_ui.dart';

import '../data/mock_data.dart';
import '../screens/image_detail_screen.dart';
import '../theme/app_theme.dart';
import 'highlighted_text.dart';

/// One search result: thumbnail placeholder, title, highlighted snippet, date.
class ResultRow extends StatelessWidget {
  const ResultRow({
    super.key,
    required this.item,
    required this.query,
    required this.highlightLine,
  });

  final MockScreenshot item;
  final String query;
  final int highlightLine;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return InkWell(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ImageDetailScreen(item: item, query: query),
        ),
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: p.border)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Thumbnail(highlightLine: highlightLine),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: p.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  HighlightedText(
                    buildSnippet(item.text, query),
                    query: query,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.45,
                      color: p.ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    formatDate(item.date),
                    style: TextStyle(fontSize: 12, color: p.muted),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Thumbnail extends StatelessWidget {
  const _Thumbnail({required this.highlightLine});

  final int highlightLine;

  static const List<int> _widths = [70, 90, 55, 80, 40, 85, 60];

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Container(
      width: 60,
      height: 80,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
      decoration: BoxDecoration(
        color: p.surface,
        border: Border.all(color: p.border),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < _widths.length; i++)
            Padding(
              padding: EdgeInsets.only(bottom: i == _widths.length - 1 ? 0 : 5),
              child: FractionallySizedBox(
                widthFactor: _widths[i] / 100,
                child: Container(
                  height: 3,
                  color: i == highlightLine ? kHighlight : p.divider,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
