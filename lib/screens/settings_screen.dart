import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../app_info.dart';
import '../debug_log.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/back_header.dart';
import 'albums_screen.dart';
import 'index_status_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _shareDebugLog(BuildContext context) async {
    final path = DebugLog.filePath;
    DebugLog.info('ui', 'share debug log tapped path=$path');
    final messenger = ScaffoldMessenger.of(context);
    if (path == null || !File(path).existsSync()) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Debug log is not ready yet')),
      );
      return;
    }
    await DebugLog.flush();
    try {
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(path, mimeType: 'text/plain')],
          subject: 'Shotsearch debug log',
          text: 'Shotsearch $kAppVersion debug log',
        ),
      );
      DebugLog.info('ui', 'debug log share sheet opened');
    } catch (e, s) {
      DebugLog.error('ui', 'share debug log failed', e, s);
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not share the debug log')),
      );
    }
  }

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
              const BackHeader('Settings'),
              const SizedBox(height: 16),
              Expanded(
                child: ListView(
                  padding: EdgeInsets.zero,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: p.tint,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.lock_outline, size: 28, color: p.primary),
                          const SizedBox(height: 8),
                          Text(
                            'Everything stays on this phone',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: p.ink,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'No account, no analytics, no internet permission. '
                            'Images and their text are never uploaded.',
                            style: TextStyle(
                              fontSize: 14,
                              height: 1.45,
                              color: p.ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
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
                          _SettingsRow(
                            title: 'Select albums',
                            subtitle: state.albumSelectionLabel,
                            trailing: Text(
                              '›',
                              style: TextStyle(fontSize: 20, color: p.muted),
                            ),
                            onTap: () {
                              DebugLog.info('ui', 'open select albums');
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => const AlbumsScreen(),
                                ),
                              );
                            },
                          ),
                          Divider(height: 1, thickness: 1, color: p.border),
                          _SettingsRow(
                            title: 'Index status',
                            subtitle:
                                '${state.indexedCount} of ${state.totalCount} searchable',
                            trailing: Text(
                              '›',
                              style: TextStyle(fontSize: 20, color: p.muted),
                            ),
                            onTap: () {
                              DebugLog.info('ui', 'open index status');
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => const IndexStatusScreen(),
                                ),
                              );
                            },
                          ),
                          Divider(height: 1, thickness: 1, color: p.border),
                          _SettingsRow(
                            title: 'Re-index everything',
                            subtitle: 'Reads all images again',
                            onTap: () {
                              DebugLog.info('ui', 're-index everything tapped');
                              state.restartIndexing();
                              Navigator.of(context).popUntil(
                                (route) => route.isFirst,
                              );
                            },
                          ),
                          if (kDevBuild) ...[
                            Divider(height: 1, thickness: 1, color: p.border),
                            _SettingsRow(
                              title: 'Share debug log',
                              subtitle: DebugLog.filePath ?? 'Log not ready yet',
                              trailing: Text(
                                '›',
                                style: TextStyle(fontSize: 20, color: p.muted),
                              ),
                              onTap: () => _shareDebugLog(context),
                            ),
                          ],
                          Divider(height: 1, thickness: 1, color: p.border),
                          const _SettingsRow(
                            title: 'Version',
                            subtitle: kAppVersion,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    required this.title,
    required this.subtitle,
    this.trailing,
    this.onTap,
  });

  final String title;
  final String subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: p.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, color: p.muted),
                    ),
                  ],
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: 12), trailing!],
            ],
          ),
        ),
      ),
    );
  }
}
