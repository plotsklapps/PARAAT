import 'package:flutter/services.dart';

import 'paraat_storage.dart';
import 'random_access_source.dart';

/// Ingebouwde voorbeeld-stick uit Flutter assets zodat de app direct testbaar is
/// op alle 6 platformen (inclusief Web/PWA) zonder fysieke USB-stick.
class DemoStorageSource extends ParaatStorageSource {
  static const String _assetPrefix = 'assets/demo_stick/';

  @override
  String get sourceName => 'Ingebouwde PARAAT Nederland bibliotheek';

  @override
  bool get isDemo => true;

  @override
  String? get persistedPath => null;

  String _assetKey(String relativePath) {
    final cleaned = relativePath.replaceFirst(RegExp(r'^/+'), '');
    return '$_assetPrefix$cleaned';
  }

  @override
  Future<bool> exists(String relativePath) async {
    try {
      await rootBundle.load(_assetKey(relativePath));
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<String> readText(String relativePath) {
    return rootBundle.loadString(_assetKey(relativePath));
  }

  @override
  Future<Uint8List> readBytes(String relativePath) async {
    final data = await rootBundle.load(_assetKey(relativePath));
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  }

  @override
  Future<RandomAccessByteSource> openRandomAccess(String relativePath) async {
    final bytes = await readBytes(relativePath);
    return MemoryRandomAccessSource(bytes);
  }
}
