import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// 6px rounded progress bar using the design's border/primary colours.
class ProgressBar extends StatelessWidget {
  const ProgressBar({super.key, required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final clamped = value.clamp(0.0, 1.0);
    return ClipRRect(
      borderRadius: BorderRadius.circular(3),
      child: SizedBox(
        height: 6,
        child: LayoutBuilder(
          builder: (context, constraints) => Stack(
            children: [
              Positioned.fill(child: ColoredBox(color: p.border)),
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                width: constraints.maxWidth * clamped,
                child: ColoredBox(color: p.primary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
