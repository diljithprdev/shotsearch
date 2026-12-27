import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/app_database.dart';
import '../debug_log.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../util/format.dart';
import '../widgets/back_header.dart';
import '../widgets/highlighted_text.dart';
import '../widgets/primary_button.dart';

class ImageDetailScreen extends StatelessWidget {
  const ImageDetailScreen({super.key, required this.item, required this.query});

  final SearchHit item;
  final String query;

  Future<void> _copyText(BuildContext context) async {
    DebugLog.info('ui', 'copy text ${item.assetId} chars=${item.text.length}');
    await Clipboard.setData(ClipboardData(text: item.text));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Text copied')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final state = AppScope.of(context);
    final text = item.text.trim();
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              BackHeader(formatDate(item.takenAt)),
              const SizedBox(height: 16),
              Container(
                height: 330,
                decoration: BoxDecoration(
                  color: kPaperInk,
                  borderRadius: BorderRadius.circular(18),
                ),
                clipBehavior: Clip.antiAlias,
                child: FutureBuilder<String?>(
                  future: state.filePath(item.assetId),
                  builder: (context, snapshot) {
                    final path = snapshot.data;
                    if (path == null) {
                      return Center(
                        child: Icon(
                          Icons.image_outlined,
                          size: 48,
                          color: p.muted,
                        ),
                      );
                    }
                    return InteractiveViewer(
                      maxScale: 5,
                      child: Center(
                        child: Image.file(
                          File(path),
                          fit: BoxFit.contain,
                          errorBuilder: (_, _, _) => Icon(
                            Icons.broken_image_outlined,
                            size: 48,
                            color: p.muted,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Text in this image',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: p.ink,
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: p.surface,
                    border: Border.all(color: p.border),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: SingleChildScrollView(
                    child: text.isEmpty
                        ? Text(
                            'No text was found in this image.',
                            style: TextStyle(fontSize: 14, color: p.muted),
                          )
                        : HighlightedText(
                            text,
                            query: query,
                            style: TextStyle(
                              fontSize: 14,
                              height: 1.7,
                              color: p.ink,
                            ),
                          ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              PrimaryButton(
                label: 'Copy text',
                icon: Icons.copy_rounded,
                onPressed: text.isEmpty ? null : () => _copyText(context),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
