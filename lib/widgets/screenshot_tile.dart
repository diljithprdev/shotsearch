import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../data/app_database.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';

class ScreenshotTile extends StatelessWidget {
  const ScreenshotTile({super.key, required this.item, required this.onTap});

  final SearchHit item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final state = AppScope.of(context);
    return Material(
      color: p.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: p.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: FutureBuilder<Uint8List?>(
          future: state.thumbnailFor(item),
          builder: (context, snapshot) {
            final data = snapshot.data;
            if (data == null) {
              return Center(
                child: Icon(Icons.image_outlined, size: 26, color: p.muted),
              );
            }
            return Image.memory(data, fit: BoxFit.cover, gaplessPlayback: true);
          },
        ),
      ),
    );
  }
}
