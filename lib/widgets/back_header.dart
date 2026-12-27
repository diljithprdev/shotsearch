import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Header for sub-pages: back chevron + 20px title.
class BackHeader extends StatelessWidget {
  const BackHeader(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return SizedBox(
      height: 48,
      child: Row(
        children: [
          SizedBox(
            width: 44,
            height: 44,
            child: IconButton(
              padding: EdgeInsets.zero,
              tooltip: 'Back',
              onPressed: () => Navigator.of(context).maybePop(),
              icon: Icon(Icons.chevron_left, size: 28, color: p.ink),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.4,
                color: p.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
