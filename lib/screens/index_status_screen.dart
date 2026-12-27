import 'package:material_ui/material_ui.dart';

import '../debug_log.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/back_header.dart';
import '../widgets/primary_button.dart';
import '../widgets/progress_bar.dart';

class IndexStatusScreen extends StatelessWidget {
  const IndexStatusScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final p = AppPalette.of(context);
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const BackHeader('Index status'),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: '${state.indexedCount}',
                            style: TextStyle(
                              fontSize: 56,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -2.2,
                              height: 1,
                              color: p.ink,
                            ),
                          ),
                          TextSpan(
                            text: ' of ${state.totalCount}',
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w500,
                              color: p.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'screenshots are searchable',
                      style: TextStyle(fontSize: 15, color: p.ink),
                    ),
                    const SizedBox(height: 12),
                    ProgressBar(value: state.progress),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: p.surface,
                  border: Border.all(color: p.border),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  children: [
                    _CountRow(label: 'Indexed', value: state.indexedCount),
                    Divider(height: 1, thickness: 1, color: p.border),
                    _CountRow(label: 'Pending', value: state.pendingCount),
                    Divider(height: 1, thickness: 1, color: p.border),
                    _CountRow(label: 'Failed', value: state.failedCount),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Last scan ${state.lastScanLabel}',
                style: TextStyle(fontSize: 13, color: p.muted),
              ),
              const Spacer(),
              PrimaryButton(
                label: state.indexing ? 'Indexing…' : 'Scan again',
                onPressed: state.indexing
                    ? null
                    : () {
                        DebugLog.info('ui', 'scan again tapped');
                        state.startScan();
                      },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CountRow extends StatelessWidget {
  const _CountRow({required this.label, required this.value});

  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return SizedBox(
      height: 56,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontSize: 15, color: p.ink)),
          Text(
            '$value',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: p.ink,
            ),
          ),
        ],
      ),
    );
  }
}
