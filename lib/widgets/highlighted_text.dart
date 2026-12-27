import 'package:material_ui/material_ui.dart';

import '../data/mock_data.dart';
import '../theme/app_theme.dart';

/// Text with every query token highlighted in the design's yellow.
class HighlightedText extends StatelessWidget {
  const HighlightedText(
    this.text, {
    super.key,
    required this.query,
    required this.style,
    this.maxLines,
  });

  final String text;
  final String query;
  final TextStyle style;
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    final tokens = queryTokens(query);
    final spans = <TextSpan>[];
    if (tokens.isEmpty) {
      spans.add(TextSpan(text: text));
    } else {
      final pattern = RegExp(
        '(${tokens.map(RegExp.escape).join('|')})',
        caseSensitive: false,
      );
      var last = 0;
      for (final match in pattern.allMatches(text)) {
        if (match.start > last) {
          spans.add(TextSpan(text: text.substring(last, match.start)));
        }
        spans.add(
          TextSpan(
            text: match.group(0),
            style: const TextStyle(backgroundColor: kHighlight, color: kPaperInk),
          ),
        );
        last = match.end;
      }
      if (last < text.length) {
        spans.add(TextSpan(text: text.substring(last)));
      }
    }
    return Text.rich(
      TextSpan(style: style, children: spans),
      maxLines: maxLines,
      overflow: maxLines == null ? TextOverflow.clip : TextOverflow.ellipsis,
    );
  }
}
