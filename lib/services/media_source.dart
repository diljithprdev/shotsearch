import 'dart:typed_data';

import 'package:photo_manager/photo_manager.dart';

import '../debug_log.dart';

class MediaItem {
  const MediaItem({
    required this.assetId,
    required this.takenAt,
    required this.modifiedAt,
    required this.width,
    required this.height,
    this.albumId,
  });

  final String assetId;
  final DateTime takenAt;
  final DateTime modifiedAt;
  final int width;
  final int height;
  final String? albumId;
}

class AlbumInfo {
  const AlbumInfo({
    required this.id,
    required this.name,
    required this.count,
  });

  final String id;
  final String name;
  final int count;
}

abstract class MediaSource {
  Future<bool> hasPermission();

  Future<bool> requestPermission();

  Future<List<AlbumInfo>> listAlbums();

  /// Images from [albumIds], or the screenshot album(s) when null.
  Future<List<MediaItem>> listImages({Set<String>? albumIds});

  Future<Uint8List?> albumThumbnail(String albumId);

  Future<String?> filePath(String assetId);

  Future<Uint8List?> thumbnail(String assetId, int width, int height);
}

class PhotoManagerMediaSource implements MediaSource {
  final Map<String, AssetEntity> _cache = {};
  final Map<String, AssetPathEntity> _albumCache = {};

  @override
  Future<bool> hasPermission() async {
    final state = await PhotoManager.getPermissionState(
      requestOption: const PermissionRequestOption(),
    );
    return state.hasAccess;
  }

  @override
  Future<bool> requestPermission() async {
    final state = await PhotoManager.requestPermissionExtend(
      requestOption: const PermissionRequestOption(),
    );
    return state.hasAccess;
  }

  Future<List<AssetPathEntity>> _allAlbums() async {
    final paths = await PhotoManager.getAssetPathList(
      type: RequestType.image,
      hasAll: false,
    );
    for (final path in paths) {
      _albumCache[path.id] = path;
    }
    return paths;
  }

  @override
  Future<List<AlbumInfo>> listAlbums() async {
    final paths = await _allAlbums();
    final albums = <AlbumInfo>[];
    for (final path in paths) {
      final count = await path.assetCountAsync;
      if (count <= 0) continue;
      albums.add(AlbumInfo(id: path.id, name: path.name, count: count));
    }
    albums.sort((a, b) {
      final aShot = a.name.toLowerCase().contains('screenshot');
      final bShot = b.name.toLowerCase().contains('screenshot');
      if (aShot != bShot) return aShot ? -1 : 1;
      return b.count.compareTo(a.count);
    });
    DebugLog.info(
      'media',
      'albums: ${albums.map((a) => '${a.name}(${a.count})').toList()}',
    );
    return albums;
  }

  @override
  Future<List<MediaItem>> listImages({Set<String>? albumIds}) async {
    List<AssetPathEntity> paths;
    if (albumIds == null) {
      final albums = await _allAlbums();
      paths = albums
          .where((p) => p.name.toLowerCase().contains('screenshot'))
          .toList();
      // Fall back to all images when the screenshot album is localised.
      if (paths.isEmpty) {
        paths = await PhotoManager.getAssetPathList(
          type: RequestType.image,
          onlyAll: true,
        );
      }
    } else {
      paths = [];
      final cached = List<AssetPathEntity>.from(_albumCache.values);
      final haveIds = {for (final p in cached) p.id};
      final missing = albumIds.where((id) => !haveIds.contains(id)).toSet();
      if (missing.isNotEmpty) {
        await _allAlbums();
        cached
          ..clear()
          ..addAll(_albumCache.values);
      }
      for (final p in cached) {
        if (albumIds.contains(p.id)) paths.add(p);
      }
      DebugLog.info(
        'media',
        'selected album ids=$albumIds found=${paths.map((p) => p.name).toList()}',
      );
    }

    final items = <MediaItem>[];
    final seen = <String>{};
    for (final path in paths) {
      var page = 0;
      while (true) {
        final assets = await path.getAssetListPaged(page: page, size: 200);
        if (assets.isEmpty) break;
        for (final a in assets) {
          if (!seen.add(a.id)) continue;
          _cache[a.id] = a;
          items.add(
            MediaItem(
              assetId: a.id,
              takenAt: a.createDateTime,
              modifiedAt: a.modifiedDateTime,
              width: a.width,
              height: a.height,
              albumId: path.id,
            ),
          );
        }
        if (assets.length < 200) break;
        page++;
      }
    }
    DebugLog.info(
      'media',
      'listImages albumIds=$albumIds -> ${items.length} items',
    );
    return items;
  }

  @override
  Future<Uint8List?> albumThumbnail(String albumId) async {
    var path = _albumCache[albumId];
    if (path == null) {
      await _allAlbums();
      path = _albumCache[albumId];
    }
    if (path == null) return null;
    try {
      final assets = await path.getAssetListPaged(page: 0, size: 1);
      if (assets.isEmpty) return null;
      return await assets.first.thumbnailDataWithSize(
        const ThumbnailSize(96, 96),
        quality: 70,
      );
    } catch (e, s) {
      DebugLog.error('media', 'albumThumbnail failed for $albumId', e, s);
      return null;
    }
  }

  Future<AssetEntity?> _entity(String assetId) async {
    final cached = _cache[assetId];
    if (cached != null) return cached;
    final found = await AssetEntity.fromId(assetId);
    if (found != null) _cache[assetId] = found;
    return found;
  }

  @override
  Future<String?> filePath(String assetId) async {
    final asset = await _entity(assetId);
    if (asset == null) return null;
    final file = await asset.file;
    return file?.path;
  }

  @override
  Future<Uint8List?> thumbnail(String assetId, int width, int height) async {
    final asset = await _entity(assetId);
    if (asset == null) return null;
    return asset.thumbnailDataWithSize(
      ThumbnailSize(width, height),
      quality: 80,
    );
  }
}
