import 'dart:async';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../data/app_database.dart';
import '../debug_log.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/home_actions.dart';
import '../widgets/launch_motion.dart';
import '../widgets/progress_bar.dart';
import '../widgets/result_row.dart';
import '../widgets/screenshot_tile.dart';
import '../widgets/search_field.dart';
import 'image_detail_screen.dart';
import 'settings_screen.dart';

enum SortMode { relevance, newest }

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, this.launch});

  final LaunchMotion? launch;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  AppState? _boundState;
  Timer? _debounce;
  String _query = '';
  SortMode _sort = SortMode.relevance;
  List<SearchHit> _results = const [];
  bool _searched = false;
  int _seq = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = AppScope.of(context);
    if (identical(state, _boundState)) return;
    _boundState?.removeListener(_onStateChanged);
    _boundState = state;
    state.addListener(_onStateChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => _handleWidgetAction());
  }

  @override
  void dispose() {
    _boundState?.removeListener(_onStateChanged);
    _debounce?.cancel();
    _focusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _onStateChanged() {
    if (mounted) _handleWidgetAction();
  }

  void _handleWidgetAction() {
    final state = _boundState;
    if (state == null || !mounted) return;
    final action = state.takeWidgetAction();
    if (action == null) return;
    final kind = action['action'] as String? ?? 'open';
    final query = (action['query'] as String?)?.trim() ?? '';
    final assetId = action['assetId'] as String?;
    DebugLog.info('ui', 'widget action=$kind query="$query" assetId=$assetId');
    switch (kind) {
      case 'search':
        if (query.isNotEmpty) {
          _setQuery(query);
        } else {
          _focusSearch();
        }
      case 'focus_search':
        _focusSearch();
      case 'camera':
        unawaited(_takePhoto());
      case 'upload':
        unawaited(_pickFile());
      case 'settings':
        _openSettings();
      case 'detail':
        if (assetId != null) {
          for (final item in state.indexedItems) {
            if (item.assetId == assetId) {
              _openDetail(item);
              return;
            }
          }
        }
    }
  }

  void _focusSearch() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  void _onChanged(String value) {
    setState(() {
      _query = value;
      _results = const [];
      _searched = false;
    });
    _debounce?.cancel();
    if (value.trim().isEmpty) return;
    _debounce = Timer(const Duration(milliseconds: 200), _runSearch);
  }

  void _setQuery(String value) {
    DebugLog.info('ui', 'suggestion tapped: "$value"');
    _controller.value = TextEditingValue(
      text: value,
      selection: TextSelection.collapsed(offset: value.length),
    );
    _onChanged(value);
    _debounce?.cancel();
    _debounce = Timer(
      const Duration(milliseconds: 200),
      () => _runSearch(commit: true),
    );
  }

  void _onSubmitted(String value) {
    DebugLog.info('ui', 'search submitted: "$value"');
    _debounce?.cancel();
    _runSearch(commit: true);
  }

  Future<void> _runSearch({bool commit = false}) async {
    final q = _query.trim();
    if (q.isEmpty) return;
    final state = AppScope.of(context);
    final seq = ++_seq;
    final results = await state.search(
      q,
      newestFirst: _sort == SortMode.newest,
    );
    if (!mounted || seq != _seq || q != _query.trim()) return;
    setState(() {
      _results = results;
      _searched = true;
    });
    if (commit && results.isNotEmpty) {
      await state.commitSearch(q);
    }
  }

  void _commitCurrentQuery() {
    final q = _query.trim();
    if (q.length < 2 || _results.isEmpty) return;
    unawaited(AppScope.of(context).commitSearch(q));
  }

  void _setSort(SortMode mode) {
    if (_sort == mode) return;
    DebugLog.info('ui', 'sort changed to ${mode.name}');
    setState(() => _sort = mode);
    if (_query.trim().isNotEmpty) _runSearch();
  }

  void _openSettings() {
    DebugLog.info('ui', 'open settings');
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const SettingsScreen()));
  }

  void _openDetail(SearchHit item) {
    DebugLog.info('ui', 'open detail ${item.assetId}');
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ImageDetailScreen(item: item, query: _query.trim()),
      ),
    );
  }

  Future<void> _takePhoto() async {
    DebugLog.info('ui', 'camera tapped');
    try {
      final shot = await ImagePicker().pickImage(source: ImageSource.camera);
      if (shot == null) {
        DebugLog.info('ui', 'camera cancelled');
        return;
      }
      final bytes = await shot.readAsBytes();
      final dot = shot.name.lastIndexOf('.');
      final ext = dot >= 0 ? shot.name.substring(dot + 1) : 'jpg';
      await _import(bytes, ext, 'camera');
    } catch (e, s) {
      DebugLog.error('ui', 'camera failed', e, s);
      _showSnack('Could not open the camera');
    }
  }

  Future<void> _pickFile() async {
    DebugLog.info('ui', 'upload tapped');
    try {
      final file = await FilePicker.pickFile(type: FileType.image);
      if (file == null) {
        DebugLog.info('ui', 'upload cancelled');
        return;
      }
      final bytes = await file.readAsBytes();
      await _import(bytes, file.extension ?? 'jpg', 'upload');
    } catch (e, s) {
      DebugLog.error('ui', 'upload failed', e, s);
      _showSnack('Could not open that file');
    }
  }

  Future<void> _import(Uint8List bytes, String extension, String kind) async {
    DebugLog.info('ui', '$kind picked bytes=${bytes.length} ext=$extension');
    final state = AppScope.of(context);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    unawaited(
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => const _ReadingDialog(),
      ),
    );
    final hit = await state.importImage(bytes, extension: extension);
    if (navigator.mounted) navigator.pop();
    if (hit == null) {
      messenger.showSnackBar(
        const SnackBar(content: Text("Couldn't read that image")),
      );
      return;
    }
    DebugLog.info('ui', 'imported ${hit.assetId} opening detail');
    if (!mounted) return;
    navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => ImageDetailScreen(item: hit, query: ''),
      ),
    );
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  List<String> _historyChips(AppState state) => state.recentSearches
      .map((q) => q.trim())
      .where((q) => q.length >= 2)
      .take(5)
      .toList();

  List<String> _contentSuggestions(AppState state, List<String> history) {
    final seen = {for (final q in history) q.toLowerCase()};
    return state.suggestions.where((w) => seen.add(w.toLowerCase())).toList();
  }

  Widget _suggestionsArea(
    AppState state,
    AppPalette p, {
    WrapAlignment alignment = WrapAlignment.start,
  }) {
    final history = _historyChips(state);
    final content = _contentSuggestions(state, history);
    if (history.isEmpty) {
      if (content.isEmpty) return const SizedBox.shrink();
      return Wrap(
        alignment: alignment,
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final word in content)
            _SuggestionChip(
              label: word,
              history: true,
              onTap: () => _setQuery(word),
            ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: alignment,
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final word in history)
              _SuggestionChip(
                label: word,
                history: true,
                onTap: () => _setQuery(word),
                onLongPress: () => _confirmRemoveHistory(word),
              ),
          ],
        ),
        if (content.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            alignment: alignment,
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final word in content)
                _SuggestionChip(
                  label: word,
                  history: true,
                  onTap: () => _setQuery(word),
                ),
            ],
          ),
        ],
      ],
    );
  }

  Future<void> _confirmRemoveHistory(String query) async {
    if (!mounted) return;
    final p = AppPalette.of(context);
    final state = AppScope.of(context);
    final remove = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: p.surface,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: p.border),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Remove from history?',
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: p.ink,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '“$query” will be removed from your recent searches.',
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 14,
                  height: 1.45,
                  color: p.muted,
                ),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(dialogContext).pop(false),
                    style: TextButton.styleFrom(
                      foregroundColor: p.muted,
                      minimumSize: const Size(0, 44),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      textStyle: const TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 4),
                  TextButton(
                    onPressed: () => Navigator.of(dialogContext).pop(true),
                    style: TextButton.styleFrom(
                      foregroundColor: p.primary,
                      minimumSize: const Size(0, 44),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      textStyle: const TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    child: const Text('Remove'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (remove == true) {
      await state.removeHistory(query);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final p = AppPalette.of(context);
    final hasQuery = _query.trim().isNotEmpty;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 48,
                child: Row(
                  children: [
                    Expanded(
                      child: Builder(
                        builder: (context) {
                          final title = Text(
                            'Shotsearch',
                            key: widget.launch?.titleKey,
                            style: TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.6,
                              color: p.ink,
                            ),
                          );
                          final launch = widget.launch;
                          if (launch == null) return title;
                          return AnimatedBuilder(
                            animation: launch.controller,
                            builder: (context, child) => Opacity(
                              opacity: launch.titleVisible ? 1 : 0,
                              child: child,
                            ),
                            child: title,
                          );
                        },
                      ),
                    ),
                    LaunchReveal(
                      motion: widget.launch,
                      startMs: kLaunchRevealStartMs,
                      child: SizedBox(
                        width: 44,
                        height: 44,
                        child: IconButton(
                          padding: EdgeInsets.zero,
                          tooltip: 'Settings',
                          onPressed: _openSettings,
                          icon: Icon(Icons.tune, size: 22, color: p.ink),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              LaunchReveal(
                motion: widget.launch,
                startMs: kLaunchRevealStartMs,
                child: SearchField(
                  controller: _controller,
                  focusNode: _focusNode,
                  onChanged: _onChanged,
                  onSubmitted: _onSubmitted,
                ),
              ),
              const SizedBox(height: 16),
              LaunchReveal(
                motion: widget.launch,
                startMs: kLaunchRevealStartMs + 70,
                child: HomeActions(onCamera: _takePhoto, onUpload: _pickFile),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: LaunchReveal(
                  motion: widget.launch,
                  startMs: kLaunchRevealStartMs + 140,
                  child: !hasQuery
                      ? _homeBody(context, state, p)
                      : _resultsArea(context, state, p),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _homeBody(BuildContext context, AppState state, AppPalette p) {
    final items = state.indexedItems;
    if (!state.indexing && items.isEmpty) {
      return _emptyBody(context, state, p);
    }
    final skeletonCount = state.indexing
        ? (state.pendingCount < 6 ? state.pendingCount : 6)
        : 0;
    final meta = state.indexing
        ? '${state.indexedCount} of ${state.totalCount} ready'
        : '${items.length} indexed';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (state.indexing) ...[
          const _IndexingBanner(),
          const SizedBox(height: 16),
        ],
        Row(
          children: [
            Expanded(
              child: Text(
                'Your screenshots',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: p.ink,
                ),
              ),
            ),
            Text(meta, style: TextStyle(fontSize: 13, color: p.muted)),
          ],
        ),
        if (state.suggestions.isNotEmpty) ...[
          const SizedBox(height: 12),
          _suggestionsArea(state, p),
        ],
        const SizedBox(height: 14),
        Expanded(
          child: GridView.builder(
            padding: EdgeInsets.zero,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 110 / 140,
            ),
            itemCount: items.length + skeletonCount,
            itemBuilder: (context, i) {
              if (i < items.length) {
                final item = items[i];
                return ScreenshotTile(
                  item: item,
                  onTap: () => _openDetail(item),
                );
              }
              return const _SkeletonTile();
            },
          ),
        ),
      ],
    );
  }

  Widget _resultsArea(BuildContext context, AppState state, AppPalette p) {
    if (_results.isNotEmpty) {
      return _resultsBody(context, state, p);
    }
    if (!_searched) {
      return Center(
        child: SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(strokeWidth: 2.5, color: p.primary),
        ),
      );
    }
    return _noResultsBody(context, p);
  }

  Widget _emptyBody(BuildContext context, AppState state, AppPalette p) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          'No screenshots yet',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: p.ink,
          ),
        ),
        const SizedBox(height: 12),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 290),
          child: Text(
            'Take a photo or upload an image to start searching by the words inside it.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 15, height: 1.45, color: p.muted),
          ),
        ),
        if (state.suggestions.isNotEmpty) ...[
          const SizedBox(height: 20),
          _suggestionsArea(state, p, alignment: WrapAlignment.center),
        ],
      ],
    );
  }

  Widget _noResultsBody(BuildContext context, AppPalette p) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          'No matches for “${_query.trim()}”',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: p.ink,
          ),
        ),
        const SizedBox(height: 12),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 290),
          child: Text(
            'Try a shorter word, or include other albums in your search.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 15, height: 1.45, color: p.muted),
          ),
        ),
        const SizedBox(height: 20),
        OutlinedButton(
          onPressed: _openSettings,
          style: OutlinedButton.styleFrom(
            foregroundColor: p.primary,
            side: BorderSide(color: p.primary, width: 1.5),
            minimumSize: const Size(0, 52),
            padding: const EdgeInsets.symmetric(horizontal: 20),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            textStyle: const TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          child: const Text('Open settings'),
        ),
      ],
    );
  }

  Widget _resultsBody(BuildContext context, AppState state, AppPalette p) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (state.indexing) ...[
          const _IndexingBanner(),
          const SizedBox(height: 16),
        ],
        Row(
          children: [
            Expanded(
              child: Text(
                '${_results.length} ${_results.length == 1 ? 'match' : 'matches'}',
                style: TextStyle(fontSize: 13, color: p.muted),
              ),
            ),
            _SortChip(
              label: 'Relevance',
              selected: _sort == SortMode.relevance,
              onTap: () => _setSort(SortMode.relevance),
            ),
            const SizedBox(width: 8),
            _SortChip(
              label: 'Newest',
              selected: _sort == SortMode.newest,
              onTap: () => _setSort(SortMode.newest),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Expanded(
          child: ListView.builder(
            padding: EdgeInsets.zero,
            itemCount: _results.length,
            itemBuilder: (context, i) => ResultRow(
              item: _results[i],
              query: _query,
              highlightLine: const [2, 5, 3, 4, 1, 2, 6, 0, 3][i % 9],
              onOpen: _commitCurrentQuery,
            ),
          ),
        ),
      ],
    );
  }
}

class _SkeletonTile extends StatelessWidget {
  const _SkeletonTile();

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: p.border),
      ),
      alignment: Alignment.center,
      child: SizedBox(
        width: 16,
        height: 16,
        child: CircularProgressIndicator(strokeWidth: 2, color: p.primary),
      ),
    );
  }
}

class _ReadingDialog extends StatelessWidget {
  const _ReadingDialog();

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Dialog(
      backgroundColor: p.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2.4,
                color: p.primary,
              ),
            ),
            const SizedBox(width: 14),
            Text(
              'Reading text…',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: p.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _IndexingBanner extends StatelessWidget {
  const _IndexingBanner();

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final p = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: p.tint,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Indexing ${state.indexedCount} of ${state.totalCount}…',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: p.ink,
                ),
              ),
              Text(
                '${state.percent}%',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: p.ink,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ProgressBar(value: state.progress),
          const SizedBox(height: 10),
          Text(
            'You can already search the ones that are done.',
            style: TextStyle(fontSize: 13, color: p.muted),
          ),
        ],
      ),
    );
  }
}

class _SortChip extends StatelessWidget {
  const _SortChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return SizedBox(
      height: 44,
      child: OutlinedButton(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          backgroundColor: selected ? p.tint : Colors.transparent,
          foregroundColor: p.ink,
          side: BorderSide(color: p.border),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          minimumSize: const Size(0, 44),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: TextStyle(
            fontFamily: AppTheme.fontFamily,
            fontSize: 13,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
        child: Text(label),
      ),
    );
  }
}

class _SuggestionChip extends StatelessWidget {
  const _SuggestionChip({
    required this.label,
    required this.onTap,
    this.onLongPress,
    this.history = false,
  });

  final String label;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool history;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return SizedBox(
      height: 44,
      child: OutlinedButton(
        onPressed: onTap,
        onLongPress: onLongPress,
        style: OutlinedButton.styleFrom(
          backgroundColor: p.surface,
          foregroundColor: p.ink,
          side: BorderSide(color: p.border),
          padding: EdgeInsets.only(left: history ? 12 : 16, right: 16),
          minimumSize: const Size(0, 44),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(
            fontFamily: AppTheme.fontFamily,
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
        child: history
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Opacity(
                    opacity: 0.5,
                    child: Icon(
                      Icons.history_rounded,
                      size: 16,
                      color: p.muted,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(label),
                ],
              )
            : Text(label),
      ),
    );
  }
}
