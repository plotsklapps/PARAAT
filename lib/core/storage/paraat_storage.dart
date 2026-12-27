import 'dart:typed_data';

import 'random_access_source.dart';

/// Platform-onafhankelijke toegang tot een PARAAT USB-stick, lokale map of ingebouwde demo-stick.
abstract class ParaatStorageSource {
  String get sourceName;
  bool get isDemo;
  String? get persistedPath;

  Future<bool> exists(String relativePath);
  Future<String> readText(String relativePath);
  Future<Uint8List> readBytes(String relativePath);
  Future<RandomAccessByteSource> openRandomAccess(String relativePath);

  /// Geeft op native platformen een direct lokaal bestandspad terug (indien beschikbaar).
  Future<String?> resolveNativeFilePath(String relativePath) async => null;

  /// Geeft op web eventueel een tijdelijke Blob-URL terug voor video/pdf weergave.
  Future<String?> resolveWebObjectUrl(
    String relativePath, {
    required String mimeType,
  }) async =>
      null;

  Future<void> close() async {}
}

class StickPickerResult {
  const StickPickerResult({
    this.source,
    this.message,
    this.cancelled = false,
  });

  final ParaatStorageSource? source;
  final String? message;
  final bool cancelled;
}
