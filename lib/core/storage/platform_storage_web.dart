import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import 'paraat_storage.dart';
import 'random_access_source.dart';

String get platformStickHint =>
    'In Chrome/Edge (PWA) kun je direct de PARAAT USB-map kiezen via de File System Access API. Op Safari/iOS raden we de native PARAAT-app aan.';

@JS('showDirectoryPicker')
external JSPromise<JSObject> _showDirectoryPicker();

extension type _JsDirectoryHandle(JSObject _) implements JSObject {
  external String get name;
  external JSPromise<_JsDirectoryHandle> getDirectoryHandle(String name);
  external JSPromise<_JsFileHandle> getFileHandle(String name);
}

extension type _JsFileHandle(JSObject _) implements JSObject {
  external JSPromise<web.File> getFile();
}

Future<StickPickerResult> pickParaatStick() async {
  final hasPicker = web.window.hasProperty('showDirectoryPicker'.toJS).toDart;
  if (!hasPicker) {
    return const StickPickerResult(
      message:
          'Deze browser ondersteunt geen directe map-toegang (File System Access API). '
          'Gebruik Chrome/Edge op desktop of Android, of gebruik de native PARAAT-app.',
    );
  }

  try {
    final picked = await _showDirectoryPicker().toDart;
    final dirHandle = _JsDirectoryHandle(picked);

    final resolved = await _resolveStickRoot(dirHandle);
    if (resolved == null) {
      return const StickPickerResult(
        message:
            'Geen paraat.json gevonden in de gekozen map. Kies de hoofdmap van je PARAAT USB-stick.',
      );
    }

    return StickPickerResult(
      source: WebDirectoryStorageSource._(resolved),
    );
  } catch (e) {
    final text = e.toString();
    if (text.contains('AbortError')) {
      return const StickPickerResult(cancelled: true);
    }
    return StickPickerResult(
      message: 'Kon USB-map niet openen in browser: $e',
    );
  }
}

Future<ParaatStorageSource?> openPersistedStick(String path) async {
  // Browsers staan geen automatische heropening van USB-mappen zonder gebruikersactie toe.
  return null;
}

Future<_JsDirectoryHandle?> _resolveStickRoot(_JsDirectoryHandle dir) async {
  try {
    await dir.getFileHandle('paraat.json').toDart;
    return dir;
  } catch (_) {
    try {
      final sub = await dir.getDirectoryHandle('PARAAT').toDart;
      await sub.getFileHandle('paraat.json').toDart;
      return sub;
    } catch (_) {
      return null;
    }
  }
}

class WebDirectoryStorageSource extends ParaatStorageSource {
  WebDirectoryStorageSource._(this._root);

  final _JsDirectoryHandle _root;
  final List<String> _objectUrls = [];

  @override
  String get sourceName => _root.name;

  @override
  bool get isDemo => false;

  @override
  String? get persistedPath => null;

  Future<web.File> _resolveFile(String relativePath) async {
    final parts = relativePath
        .replaceFirst(RegExp(r'^/+'), '')
        .split('/')
        .where((s) => s.isNotEmpty)
        .toList();
    if (parts.isEmpty) {
      throw StateError('Leeg bestandspad');
    }

    var current = _root;
    for (var i = 0; i < parts.length - 1; i++) {
      current = await current.getDirectoryHandle(parts[i]).toDart;
    }
    final fileHandle = await current.getFileHandle(parts.last).toDart;
    return fileHandle.getFile().toDart;
  }

  @override
  Future<bool> exists(String relativePath) async {
    try {
      await _resolveFile(relativePath);
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<String> readText(String relativePath) async {
    final file = await _resolveFile(relativePath);
    final jsText = await file.text().toDart;
    return jsText.toDart;
  }

  @override
  Future<Uint8List> readBytes(String relativePath) async {
    final file = await _resolveFile(relativePath);
    final buffer = await file.arrayBuffer().toDart;
    return buffer.toDart.asUint8List();
  }

  @override
  Future<RandomAccessByteSource> openRandomAccess(String relativePath) async {
    final file = await _resolveFile(relativePath);
    return _WebFileRandomAccessSource(file);
  }

  @override
  Future<String?> resolveWebObjectUrl(
    String relativePath, {
    required String mimeType,
  }) async {
    final file = await _resolveFile(relativePath);
    final url = web.URL.createObjectURL(file);
    _objectUrls.add(url);
    return url;
  }

  @override
  Future<void> close() async {
    for (final url in _objectUrls) {
      web.URL.revokeObjectURL(url);
    }
    _objectUrls.clear();
  }
}

class _WebFileRandomAccessSource implements RandomAccessByteSource {
  _WebFileRandomAccessSource(this._file);

  final web.File _file;

  @override
  Future<int> length() async => _file.size;

  @override
  Future<Uint8List> readRange(int offset, int length) async {
    final slice = _file.slice(offset, offset + length);
    final buffer = await slice.arrayBuffer().toDart;
    return buffer.toDart.asUint8List();
  }

  @override
  Future<void> close() async {}
}
