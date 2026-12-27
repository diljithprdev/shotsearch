import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/app_database.dart';
import '../debug_log.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/progress_bar.dart';
import '../widgets/result_row.dart';
import '../widgets/search_field.dart';
import 'settings_screen.dart';

enum SortMode { relevance, newest }

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _controller = TextEditingController();
  Timer? _debounce;
  String _query = '';
  SortMode _sort = SortMode.relevance;
  List<SearchHit> _results = const [];
  bool _searched = false;
  int _seq = 0;

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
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
  }

  Future<void> _runSearch() async {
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
  }

  void _setSort(SortMode mode) {
    if (_sort == mode) return;
    DebugLog.info('ui', 'sort changed to ${mode.name}');
    setState(() => _sort = mode);
    if (_query.trim().isNotEmpty) _runSearch();
  }

  void _openSettings() {
    DebugLog.info('ui', 'open settings');
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
    );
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
                      child: Text(
                        'Shotsearch',
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.6,
                          color: p.ink,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 44,
                      height: 44,
                      child: IconButton(
                        padding: EdgeInsets.zero,
                        tooltip: 'Settings',
                        onPressed: _openSettings,
                        icon: Icon(Icons.tune, size: 22, color: p.ink),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SearchField(controller: _controller, onChanged: _onChanged),
              const SizedBox(height: 16),
              Expanded(
                child: !hasQuery
                    ? (state.indexing
                          ? _indexingBody(context, p)
                          : _emptyBody(context, state, p))
                    : _resultsArea(context, state, p),
              ),
            ],
          ),
        ),
      ),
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

  Widget _indexingBody(BuildContext context, AppPalette p) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _IndexingBanner(),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                'Reading your screenshots',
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
                  'Text is read on this phone, newest first.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 15, height: 1.45, color: p.muted),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _emptyBody(BuildContext context, AppState state, AppPalette p) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          'What do you remember?',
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
            state.totalCount == 0
                ? 'No screenshots found yet. Take one and come back.'
                : 'A shop name, an amount, an order number. '
                      '${state.indexedCount} screenshots are ready.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 15, height: 1.45, color: p.muted),
          ),
        ),
        const SizedBox(height: 20),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final word in const ['invoice', 'OTP', 'ticket', 'wifi'])
              _SuggestionChip(label: word, onTap: () => _setQuery(word)),
          ],
        ),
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
            ),
          ),
        ),
      ],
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
  const _SuggestionChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return SizedBox(
      height: 44,
      child: OutlinedButton(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          backgroundColor: p.surface,
          foregroundColor: p.ink,
          side: BorderSide(color: p.border),
          padding: const EdgeInsets.symmetric(horizontal: 16),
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
        child: Text(label),
      ),
    );
  }
}
