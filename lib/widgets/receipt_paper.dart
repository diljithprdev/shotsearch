import 'package:material_ui/material_ui.dart';

import '../data/mock_data.dart';
import '../theme/app_theme.dart';
import 'highlighted_text.dart';

/// White receipt artwork shown inside the dark box on the Image Detail screen.
class ReceiptPaper extends StatelessWidget {
  const ReceiptPaper({super.key, required this.item, required this.query});

  final MockScreenshot item;
  final String query;

  @override
  Widget build(BuildContext context) {
    final title = (item.paperTitle ?? item.title).toUpperCase();
    final subtitle = item.paperSubtitle ?? formatDate(item.date);
    final lines = item.paperLines ?? [item.text];
    final highlight = query.trim().isEmpty ? 'total' : query;
    const base = TextStyle(
      fontFamily: AppTheme.fontFamily,
      fontSize: 12,
      height: 2.1,
      color: kPaperInk,
    );
    return Container(
      width: 220,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 22),
      color: Colors.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: base.copyWith(fontWeight: FontWeight.w700, height: 1.6),
          ),
          Text(subtitle, textAlign: TextAlign.center, style: base.copyWith(height: 1.6)),
          const SizedBox(height: 4),
          for (final line in lines)
            HighlightedText(line, query: highlight, style: base),
        ],
      ),
    );
  }
}
