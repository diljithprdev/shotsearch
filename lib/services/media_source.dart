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
  });

  final String assetId;
  final DateTime takenAt;
  final DateTime modifiedAt;
  final int width;
  final int height;
}

abstract class MediaSource {
  Future<bool> hasPermission();

  Future<bool> requestPermission();

  Future<List<MediaItem>> listImages({required bool includeAllAlbums});

  Future<String?> filePath(String assetId);

  Future<Uint8List?> thumbnail(String assetId, int width, int height);
}

class PhotoManagerMediaSource implements MediaSource {
  final Map<String, AssetEntity> _cache = {};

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

  @override
  Future<List<MediaItem>> listImages({required bool includeAllAlbums}) async {
    List<AssetPathEntity> paths;
    if (includeAllAlbums) {
      paths = await PhotoManager.getAssetPathList(
        type: RequestType.image,
        onlyAll: true,
      );
    } else {
      final albums = await PhotoManager.getAssetPathList(
        type: RequestType.image,
        hasAll: false,
      );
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
    }

    DebugLog.info(
      'media',
      'albums: ${paths.map((path) => path.name).toList()}',
    );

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
            ),
          );
        }
        if (assets.length < 200) break;
        page++;
      }
    }
    DebugLog.info(
      'media',
      'listImages includeAllAlbums=$includeAllAlbums -> ${items.length} items',
    );
    return items;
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
