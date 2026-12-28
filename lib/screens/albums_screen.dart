import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../debug_log.dart';
import '../services/media_source.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/back_header.dart';

class AlbumsScreen extends StatefulWidget {
  const AlbumsScreen({super.key});

  @override
  State<AlbumsScreen> createState() => _AlbumsScreenState();
}

class _AlbumsScreenState extends State<AlbumsScreen> {
  List<AlbumInfo>? _albums;
  final Set<String> _selected = {};
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _load();
  }

  Future<void> _load() async {
    final state = AppScope.of(context);
    try {
      final albums = await state.listAlbums();
      if (!mounted) return;
      final saved = state.selectedAlbumIds;
      final initial = <String>{};
      if (saved != null) {
        initial.addAll(saved);
      } else {
        final shots = albums
            .where((a) => a.name.toLowerCase().contains('screenshot'))
            .map((a) => a.id)
            .toList();
        if (shots.isNotEmpty) {
          initial.addAll(shots);
        } else {
          initial.addAll(albums.map((a) => a.id));
        }
      }
      setState(() {
        _albums = albums;
        _selected
          ..clear()
          ..addAll(initial);
      });
      DebugLog.info(
        'ui',
        'albums loaded=${albums.length} selected=${_selected.toList()}',
      );
    } catch (e, s) {
      DebugLog.error('ui', 'listAlbums failed', e, s);
      if (mounted) setState(() => _albums = const []);
    }
  }

  Future<void> _toggle(AlbumInfo album) async {
    final state = AppScope.of(context);
    final turningOff = _selected.contains(album.id);
    if (turningOff && _selected.length == 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Keep at least one album selected')),
      );
      return;
    }
    setState(() {
      if (turningOff) {
        _selected.remove(album.id);
      } else {
        _selected.add(album.id);
      }
    });
    DebugLog.info('ui', 'album toggled ${album.name} -> ${!turningOff}');
    await state.setSelectedAlbums({..._selected});
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final state = AppScope.of(context);
    final albums = _albums;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const BackHeader('Select albums'),
              const SizedBox(height: 12),
              Text(
                'Shotsearch reads only the albums you select. Screenshots is the default.',
                style: TextStyle(fontSize: 14, height: 1.45, color: p.muted),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: albums == null
                    ? Center(
                        child: SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: p.primary,
                          ),
                        ),
                      )
                    : albums.isEmpty
                    ? Center(
                        child: Text(
                          'No albums found',
                          style: TextStyle(fontSize: 15, color: p.muted),
                        ),
                      )
                    : ListView.separated(
                        padding: EdgeInsets.zero,
                        itemCount: albums.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, i) => _AlbumTile(
                          album: albums[i],
                          selected: _selected.contains(albums[i].id),
                          thumbnail: state.albumThumbnail(albums[i].id),
                          onTap: () => _toggle(albums[i]),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AlbumTile extends StatelessWidget {
  const _AlbumTile({
    required this.album,
    required this.selected,
    required this.thumbnail,
    required this.onTap,
  });

  final AlbumInfo album;
  final bool selected;
  final Future<Uint8List?> thumbnail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Material(
      color: p.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: selected ? p.primary : p.border,
          width: selected ? 1.5 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  width: 48,
                  height: 48,
                  color: p.tint,
                  child: FutureBuilder<Uint8List?>(
                    future: thumbnail,
                    builder: (context, snapshot) {
                      final data = snapshot.data;
                      if (data == null) {
                        return Icon(
                          Icons.photo_library_outlined,
                          size: 22,
                          color: p.primary,
                        );
                      }
                      return Image.memory(
                        data,
                        fit: BoxFit.cover,
                        gaplessPlayback: true,
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      album.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: p.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${album.count} ${album.count == 1 ? 'photo' : 'photos'}',
                      style: TextStyle(fontSize: 13, color: p.muted),
                    ),
                  ],
                ),
              ),
              Checkbox(
                value: selected,
                onChanged: (_) => onTap(),
                activeColor: p.primary,
                checkColor: p.onPrimary,
                side: BorderSide(color: p.muted2, width: 1.6),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
