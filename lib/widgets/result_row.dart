import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../data/app_database.dart';
import '../debug_log.dart';
import '../screens/image_detail_screen.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../util/format.dart';
import 'marked_text.dart';

class ResultRow extends StatelessWidget {
  const ResultRow({
    super.key,
    required this.item,
    required this.query,
    required this.highlightLine,
    this.onOpen,
  });

  final SearchHit item;
  final String query;
  final int highlightLine;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final state = AppScope.of(context);
    return InkWell(
      onTap: () {
        DebugLog.info('ui', 'open detail ${item.assetId}');
        onOpen?.call();
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => ImageDetailScreen(item: item, query: query),
          ),
        );
      },
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: p.border)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Thumbnail(
              item: item,
              state: state,
              highlightLine: highlightLine,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: p.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  MarkedText(
                    item.snippet,
                    style: TextStyle(fontSize: 14, height: 1.45, color: p.ink),
                    maxLines: 2,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    formatDate(item.takenAt),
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
  const _Thumbnail({
    required this.item,
    required this.state,
    required this.highlightLine,
  });

  final SearchHit item;
  final AppState state;
  final int highlightLine;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: 60,
        height: 80,
        decoration: BoxDecoration(
          color: p.surface,
          border: Border.all(color: p.border),
          borderRadius: BorderRadius.circular(8),
        ),
        child: FutureBuilder<Uint8List?>(
          future: state.thumbnailFor(item),
          builder: (context, snapshot) {
            final data = snapshot.data;
            if (data != null) {
              return Image.memory(
                data,
                width: 60,
                height: 80,
                fit: BoxFit.cover,
                gaplessPlayback: true,
              );
            }
            return _Placeholder(highlightLine: highlightLine);
          },
        ),
      ),
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder({required this.highlightLine});

  final int highlightLine;

  static const List<int> _widths = [70, 90, 55, 80, 40, 85, 60];

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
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
