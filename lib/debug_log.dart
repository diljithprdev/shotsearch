import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'app_info.dart';

/// Dev-build file logger. In the prod build every method is a no-op.
class DebugLog {
  DebugLog._();

  static bool enabled = kDevBuild;
  static File? _file;
  static Future<void> _queue = Future.value();
  static final List<String> _buffer = [];

  static String? get filePath => _file?.path;

  static Future<void> init({Directory? directoryOverride}) async {
    if (directoryOverride != null) enabled = true;
    if (!enabled) return;
    try {
      Directory base;
      if (directoryOverride != null) {
        base = directoryOverride;
      } else if (Platform.isAndroid) {
        base =
            await getExternalStorageDirectory() ??
            await getApplicationDocumentsDirectory();
      } else {
        base = await getApplicationDocumentsDirectory();
      }
      final dir = Directory(p.join(base.path, 'logs'));
      if (!await dir.exists()) await dir.create(recursive: true);
      final file = File(p.join(dir.path, 'shotsearch-debug.log'));
      if (await file.exists() && await file.length() > 1024 * 1024) {
        await file.writeAsString('', flush: true);
      }
      _file = file;
      _queue = Future.value();
      final buffered = List<String>.from(_buffer);
      _buffer.clear();
      _write('${_stamp()} I/log Log file: ${file.path}');
      for (final line in buffered) {
        _write(line);
      }
    } catch (e) {
      debugPrint('DebugLog init failed: $e');
    }
  }

  static String _stamp() {
    final now = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    String three(int v) => v.toString().padLeft(3, '0');
    return '${now.year}-${two(now.month)}-${two(now.day)} '
        '${two(now.hour)}:${two(now.minute)}:${two(now.second)}.${three(now.millisecond)}';
  }

  static void _write(String line) {
    final file = _file;
    if (file == null) {
      _buffer.add(line);
      return;
    }
    _queue = _queue.then((_) async {
      try {
        await file.writeAsString('$line\n', mode: FileMode.append, flush: true);
      } catch (_) {}
    });
  }

  static void info(String tag, String message) {
    if (!enabled) return;
    final line = '${_stamp()} I/$tag $message';
    debugPrint('[Shotsearch] $line');
    _write(line);
  }

  static void error(
    String tag,
    String message,
    Object error, [
    StackTrace? stack,
  ]) {
    if (!enabled) return;
    final trace = stack == null ? '' : '\n${stack.toString().trimRight()}';
    final line = '${_stamp()} E/$tag $message :: $error$trace';
    debugPrint('[Shotsearch] $line');
    _write(line);
  }

  static Future<void> flush() => _queue;
}
