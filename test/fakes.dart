import 'dart:typed_data';

import 'package:shotsearch/services/import_service.dart';
import 'package:shotsearch/services/media_source.dart';
import 'package:shotsearch/services/ocr_service.dart';

class FakeMediaSource implements MediaSource {
  FakeMediaSource({
    this.permission = false,
    List<MediaItem>? items,
    List<AlbumInfo>? albums,
  }) : items = items ?? [],
       albums = albums ?? [];

  bool permission;
  List<MediaItem> items;
  List<AlbumInfo> albums;
  final Set<String> missingFiles = {};
  final List<Set<String>?> listImagesCalls = [];
  int permissionRequests = 0;

  @override
  Future<bool> hasPermission() async => permission;

  @override
  Future<bool> requestPermission() async {
    permissionRequests++;
    return permission;
  }

  @override
  Future<List<AlbumInfo>> listAlbums() async => List.of(albums);

  @override
  Future<List<MediaItem>> listImages({Set<String>? albumIds}) async {
    listImagesCalls.add(albumIds);
    if (albumIds == null) return List.of(items);
    return items.where((m) => albumIds.contains(m.albumId)).toList();
  }

  @override
  Future<Uint8List?> albumThumbnail(String albumId) async => null;

  @override
  Future<String?> filePath(String assetId) async =>
      missingFiles.contains(assetId) ? null : '/fake/$assetId.jpg';

  @override
  Future<Uint8List?> thumbnail(String assetId, int width, int height) async =>
      null;
}

class FakeOcrService implements OcrService {
  FakeOcrService(this.texts, {this.defaultText = ''});

  final Map<String, String> texts;
  final String defaultText;
  final Set<String> failPaths = {};
  final List<String> calls = [];

  @override
  Future<String> recognizeFile(String path) async {
    calls.add(path);
    if (failPaths.contains(path)) throw StateError('OCR failed');
    return texts[path] ?? defaultText;
  }

  @override
  Future<void> close() async {}
}

class FakeImportService implements ImportService {
  final List<Uint8List> saved = [];
  int _counter = 0;
  String? thumbDirectory;

  @override
  Future<ImportedFile> save(Uint8List bytes, {required String extension}) async {
    saved.add(bytes);
    final id = 'import-${++_counter}';
    return ImportedFile(
      assetId: id,
      localPath: '/fake/imports/$id.$extension',
      thumbPath: thumbDirectory == null ? null : '$thumbDirectory/$id.png',
    );
  }
}
