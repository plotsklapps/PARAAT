import 'dart:typed_data';

import 'gzip_decoder_io.dart'
    if (dart.library.js_interop) 'gzip_decoder_web.dart'
    as impl;

/// Decomprimeert gzip-bytes met platform-native API's (`dart:io` op native,
/// `DecompressionStream` op web) zonder externe decompressie-package.
Future<Uint8List> gunzipBytes(Uint8List bytes) => impl.gunzipBytes(bytes);
