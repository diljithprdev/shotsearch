import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../data/mock_data.dart';
import '../theme/app_theme.dart';
import '../widgets/back_header.dart';
import '../widgets/highlighted_text.dart';
import '../widgets/primary_button.dart';
import '../widgets/receipt_paper.dart';

/// Full screenshot artwork, extracted text and "Copy text".
class ImageDetailScreen extends StatelessWidget {
  const ImageDetailScreen({super.key, required this.item, required this.query});

  final MockScreenshot item;
  final String query;

  Future<void> _copyText(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: item.text));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Text copied')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              BackHeader(formatDate(item.date)),
              const SizedBox(height: 16),
              Container(
                height: 330,
                decoration: BoxDecoration(
                  color: kPaperInk,
                  borderRadius: BorderRadius.circular(18),
                ),
                alignment: Alignment.center,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: ReceiptPaper(item: item, query: query),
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
                    child: HighlightedText(
                      item.text,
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
                onPressed: () => _copyText(context),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
