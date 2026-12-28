import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../debug_log.dart';

class ImportedFile {
  const ImportedFile({
    required this.assetId,
    required this.localPath,
    this.thumbPath,
  });

  final String assetId;
  final String localPath;
  final String? thumbPath;
}

abstract class ImportService {
  Future<ImportedFile> save(Uint8List bytes, {required String extension});
}

class FileImportService implements ImportService {
  int _counter = 0;

  @override
  Future<ImportedFile> save(Uint8List bytes, {required String extension}) async {
    final docs = await getApplicationDocumentsDirectory();
    final imports = Directory(p.join(docs.path, 'imports'));
    final thumbs = Directory(p.join(docs.path, 'import_thumbs'));
    if (!await imports.exists()) await imports.create(recursive: true);
    if (!await thumbs.exists()) await thumbs.create(recursive: true);

    final id = 'import-${DateTime.now().microsecondsSinceEpoch}-${_counter++}';
    final ext = extension.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '').toLowerCase();
    final localPath = p.join(imports.path, '$id.${ext.isEmpty ? 'jpg' : ext}');
    await File(localPath).writeAsBytes(bytes, flush: true);

    String? thumbPath;
    try {
      final thumb = await _makeThumb(bytes);
      thumbPath = p.join(thumbs.path, '$id.png');
      await File(thumbPath).writeAsBytes(thumb, flush: true);
    } catch (e, s) {
      DebugLog.error('import', 'thumbnail failed for $id', e, s);
    }
    return ImportedFile(assetId: id, localPath: localPath, thumbPath: thumbPath);
  }

  Future<Uint8List> _makeThumb(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(bytes, targetWidth: 120);
    final frame = await codec.getNextFrame();
    final data = await frame.image.toByteData(format: ui.ImageByteFormat.png);
    frame.image.dispose();
    codec.dispose();
    if (data == null) throw StateError('thumbnail encode failed');
    return data.buffer.asUint8List();
  }
}
