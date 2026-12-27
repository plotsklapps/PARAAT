import 'package:flutter/services.dart';

import '../constants/app_constants.dart';
import '../utils/formatters.dart';
import 'paraat_storage.dart';
import 'random_access_source.dart';

/// Ingebouwde voorbeeld-stick uit Flutter assets zodat de app direct testbaar is
/// op alle 6 platformen (inclusief Web/PWA) zonder fysieke USB-stick.
class DemoStorageSource extends ParaatStorageSource {
  static String assetPath(String relativePath) =>
      '${ParaatConstants.demoAssetPrefix}${normalizeRelativePath(relativePath)}';

  @override
  String get sourceName => 'Ingebouwde PARAAT Nederland bibliotheek';

  @override
  bool get isDemo => true;

  @override
  String? get persistedPath => null;

  @override
  Future<bool> exists(String relativePath) async {
    try {
      await rootBundle.load(assetPath(relativePath));
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<String> readText(String relativePath) {
    return rootBundle.loadString(assetPath(relativePath));
  }

  @override
  Future<Uint8List> readBytes(String relativePath) async {
    final data = await rootBundle.load(assetPath(relativePath));
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  }

  @override
  Future<RandomAccessByteSource> openRandomAccess(String relativePath) async {
    final bytes = await readBytes(relativePath);
    return MemoryRandomAccessSource(bytes);
  }
}
