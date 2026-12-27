import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

class MarkedText extends StatelessWidget {
  const MarkedText(this.text, {super.key, required this.style, this.maxLines});

  final String text;
  final TextStyle style;
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    final spans = <TextSpan>[];
    var i = 0;
    while (i < text.length) {
      final start = text.indexOf('\u0001', i);
      if (start < 0) {
        spans.add(TextSpan(text: text.substring(i)));
        break;
      }
      if (start > i) spans.add(TextSpan(text: text.substring(i, start)));
      final end = text.indexOf('\u0002', start + 1);
      if (end < 0) {
        spans.add(TextSpan(text: text.substring(start + 1)));
        break;
      }
      spans.add(
        TextSpan(
          text: text.substring(start + 1, end),
          style: const TextStyle(backgroundColor: kHighlight, color: kPaperInk),
        ),
      );
      i = end + 1;
    }
    return Text.rich(
      TextSpan(style: style, children: spans),
      maxLines: maxLines,
      overflow: maxLines == null ? TextOverflow.clip : TextOverflow.ellipsis,
    );
  }
}
