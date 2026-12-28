import 'dart:collection';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_map/flutter_map.dart';

import 'pmtiles_reader.dart';

/// Transparante 1x1 PNG fallback voor tegels buiten het gedekte kaartgebied.
final Uint8List _kTransparentPng = Uint8List.fromList(<int>[
  0x89,
  0x50,
  0x4E,
  0x47,
  0x0D,
  0x0A,
  0x1A,
  0x0A,
  0x00,
  0x00,
  0x00,
  0x0D,
  0x49,
  0x48,
  0x44,
  0x52,
  0x00,
  0x00,
  0x00,
  0x01,
  0x00,
  0x00,
  0x00,
  0x01,
  0x08,
  0x06,
  0x00,
  0x00,
  0x00,
  0x1F,
  0x15,
  0xC4,
  0x89,
  0x00,
  0x00,
  0x00,
  0x0A,
  0x49,
  0x44,
  0x41,
  0x54,
  0x78,
  0x9C,
  0x63,
  0x00,
  0x01,
  0x00,
  0x00,
  0x05,
  0x00,
  0x01,
  0x0D,
  0x0A,
  0x2D,
  0xB4,
  0x00,
  0x00,
  0x00,
  0x00,
  0x49,
  0x45,
  0x4E,
  0x44,
  0xAE,
  0x42,
  0x60,
  0x82,
]);

/// Offline TileProvider voor flutter_map die direct rastertegels uit een PMTiles-archief leest.
class PmtilesTileProvider extends TileProvider {
  PmtilesTileProvider(this.reader, {this.maxCacheEntries = 96});

  final PmtilesReader reader;
  final int maxCacheEntries;
  final LinkedHashMap<String, Uint8List> _tileCache = LinkedHashMap();

  Future<Uint8List> _loadTileBytes(int z, int x, int y) async {
    final key = '$z/$x/$y';
    final existing = _tileCache.remove(key);
    if (existing != null) {
      _tileCache[key] = existing;
      return existing;
    }

    final bytes = await reader.getTile(z, x, y) ?? _kTransparentPng;
    _tileCache[key] = bytes;
    while (_tileCache.length > maxCacheEntries) {
      _tileCache.remove(_tileCache.keys.first);
    }
    return bytes;
  }

  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) {
    return _PmtilesImageProvider(
      provider: this,
      z: coordinates.z,
      x: coordinates.x,
      y: coordinates.y,
    );
  }
}

class _PmtilesImageProvider extends ImageProvider<_PmtilesImageProvider> {
  const _PmtilesImageProvider({
    required this.provider,
    required this.z,
    required this.x,
    required this.y,
  });

  final PmtilesTileProvider provider;
  final int z;
  final int x;
  final int y;

  @override
  Future<_PmtilesImageProvider> obtainKey(ImageConfiguration configuration) {
    return SynchronousFuture<_PmtilesImageProvider>(this);
  }

  @override
  ImageStreamCompleter loadImage(
    _PmtilesImageProvider key,
    ImageDecoderCallback decode,
  ) {
    return MultiFrameImageStreamCompleter(
      codec: _loadAsync(decode),
      scale: 1.0,
      debugLabel: 'pmtiles://$z/$x/$y',
      informationCollector: () sync* {
        yield ErrorDescription('PMTiles tegel: $z/$x/$y');
      },
    );
  }

  Future<ui.Codec> _loadAsync(ImageDecoderCallback decode) async {
    final bytes = await provider._loadTileBytes(z, x, y);
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    return decode(buffer);
  }

  @override
  bool operator ==(Object other) {
    return other is _PmtilesImageProvider &&
        identical(other.provider, provider) &&
        other.z == z &&
        other.x == x &&
        other.y == y;
  }

  @override
  int get hashCode => Object.hash(identityHashCode(provider), z, x, y);
}
