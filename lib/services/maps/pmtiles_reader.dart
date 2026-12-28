import 'dart:convert';
import 'dart:typed_data';

import '../../utils/gzip_decoder.dart';
import '../storage/random_access_source.dart';

class PmtilesHeader {
  const PmtilesHeader({
    required this.specVersion,
    required this.rootDirOffset,
    required this.rootDirLength,
    required this.metadataOffset,
    required this.metadataLength,
    required this.leafDirsOffset,
    required this.leafDirsLength,
    required this.tileDataOffset,
    required this.tileDataLength,
    required this.internalCompression,
    required this.tileCompression,
    required this.tileType,
    required this.minZoom,
    required this.maxZoom,
    required this.minLon,
    required this.minLat,
    required this.maxLon,
    required this.maxLat,
    required this.centerZoom,
    required this.centerLon,
    required this.centerLat,
  });

  final int specVersion;
  final int rootDirOffset;
  final int rootDirLength;
  final int metadataOffset;
  final int metadataLength;
  final int leafDirsOffset;
  final int leafDirsLength;
  final int tileDataOffset;
  final int tileDataLength;
  final int internalCompression;
  final int tileCompression;
  final int tileType;
  final int minZoom;
  final int maxZoom;
  final double minLon;
  final double minLat;
  final double maxLon;
  final double maxLat;
  final int centerZoom;
  final double centerLon;
  final double centerLat;

  bool get isRaster =>
      tileType == 2 || tileType == 3 || tileType == 4 || tileType == 5;
}

class _PmtilesEntry {
  const _PmtilesEntry({
    required this.tileId,
    required this.offset,
    required this.length,
    required this.runLength,
  });

  final int tileId;
  final int offset;
  final int length;
  final int runLength;
}

/// Platform-onafhankelijke PMTiles v3 lezer (werkt op Android, iOS, macOS, Windows, Linux & Web).
/// Leest alleen benodigde byte-ranges zodat ook grote kaartbestanden van Nederland snel laden.
class PmtilesReader {
  PmtilesReader._(this._source, this.header, this._rootEntries, this.metadata);

  final RandomAccessByteSource _source;
  final PmtilesHeader header;
  final List<_PmtilesEntry> _rootEntries;
  final Map<String, dynamic> metadata;
  final Map<int, List<_PmtilesEntry>> _leafCache = {};

  static Future<PmtilesReader> open(RandomAccessByteSource source) async {
    final headerBytes = await source.readRange(0, 127);
    if (headerBytes.length < 127) {
      throw const FormatException('Ongeldig PMTiles-bestand: header te kort.');
    }

    final magic = ascii.decode(headerBytes.sublist(0, 7), allowInvalid: true);
    if (magic != 'PMTiles') {
      throw FormatException('Ongeldig PMTiles-bestand (magic: $magic).');
    }
    final version = headerBytes[7];
    if (version != 3) {
      throw FormatException('Niet-ondersteunde PMTiles-versie: $version.');
    }

    final bd = ByteData.sublistView(headerBytes);
    int u64(int offset) {
      final low = bd.getUint32(offset, Endian.little);
      final high = bd.getUint32(offset + 4, Endian.little);
      return low + high * 4294967296;
    }

    final header = PmtilesHeader(
      specVersion: version,
      rootDirOffset: u64(8),
      rootDirLength: u64(16),
      metadataOffset: u64(24),
      metadataLength: u64(32),
      leafDirsOffset: u64(40),
      leafDirsLength: u64(48),
      tileDataOffset: u64(56),
      tileDataLength: u64(64),
      internalCompression: headerBytes[97],
      tileCompression: headerBytes[98],
      tileType: headerBytes[99],
      minZoom: headerBytes[100],
      maxZoom: headerBytes[101],
      minLon: bd.getInt32(102, Endian.little) / 1e7,
      minLat: bd.getInt32(106, Endian.little) / 1e7,
      maxLon: bd.getInt32(110, Endian.little) / 1e7,
      maxLat: bd.getInt32(114, Endian.little) / 1e7,
      centerZoom: headerBytes[118],
      centerLon: bd.getInt32(119, Endian.little) / 1e7,
      centerLat: bd.getInt32(123, Endian.little) / 1e7,
    );

    final rawRoot = await source.readRange(
      header.rootDirOffset,
      header.rootDirLength,
    );
    final rootEntries = _decodeDirectory(
      await _decompress(rawRoot, header.internalCompression),
    );

    var metadata = <String, dynamic>{};
    if (header.metadataLength > 0) {
      try {
        final rawMeta = await source.readRange(
          header.metadataOffset,
          header.metadataLength,
        );
        final decodedMeta = await _decompress(
          rawMeta,
          header.internalCompression,
        );
        final jsonObj = jsonDecode(utf8.decode(decodedMeta));
        if (jsonObj is Map<String, dynamic>) {
          metadata = jsonObj;
        }
      } catch (_) {
        // Metadata is optioneel.
      }
    }

    return PmtilesReader._(source, header, rootEntries, metadata);
  }

  Future<Uint8List?> getTile(int z, int x, int y) async {
    if (z < header.minZoom || z > header.maxZoom) return null;
    final maxCoord = 1 << z;
    if (x < 0 || y < 0 || x >= maxCoord || y >= maxCoord) return null;

    final tileId = zxyToTileId(z, x, y);
    var entries = _rootEntries;

    for (var depth = 0; depth < 4; depth++) {
      final entry = _findEntry(entries, tileId);
      if (entry == null) return null;

      if (entry.runLength > 0) {
        final raw = await _source.readRange(
          header.tileDataOffset + entry.offset,
          entry.length,
        );
        return _decompress(raw, header.tileCompression);
      }

      // Leaf directory opzoeken (met cache)
      final leafOffset = header.leafDirsOffset + entry.offset;
      final cached = _leafCache[leafOffset];
      if (cached != null) {
        entries = cached;
      } else {
        final rawLeaf = await _source.readRange(leafOffset, entry.length);
        final decoded = _decodeDirectory(
          await _decompress(rawLeaf, header.internalCompression),
        );
        _leafCache[leafOffset] = decoded;
        entries = decoded;
      }
    }
    return null;
  }

  Future<void> close() async {
    _leafCache.clear();
    await _source.close();
  }

  static Future<Uint8List> _decompress(Uint8List bytes, int compression) async {
    if (compression == 2) {
      return gunzipBytes(bytes);
    }
    return bytes;
  }

  static _PmtilesEntry? _findEntry(List<_PmtilesEntry> entries, int tileId) {
    var m = 0;
    var n = entries.length - 1;
    while (m <= n) {
      final k = (n + m) >> 1;
      final cmp = tileId - entries[k].tileId;
      if (cmp > 0) {
        m = k + 1;
      } else if (cmp < 0) {
        n = k - 1;
      } else {
        return entries[k];
      }
    }

    if (n >= 0) {
      final prev = entries[n];
      if (prev.runLength == 0) {
        return prev;
      }
      if (tileId - prev.tileId < prev.runLength) {
        return prev;
      }
    }
    return null;
  }

  static List<_PmtilesEntry> _decodeDirectory(Uint8List bytes) {
    var pos = 0;

    int readVarint() {
      var result = 0;
      var factor = 1;
      while (pos < bytes.length) {
        final b = bytes[pos++];
        result += (b & 0x7F) * factor;
        if ((b & 0x80) == 0) return result;
        factor *= 128;
      }
      throw const FormatException('Onverwacht einde van PMTiles directory.');
    }

    final count = readVarint();
    final tileIds = List<int>.filled(count, 0);
    final runLengths = List<int>.filled(count, 0);
    final lengths = List<int>.filled(count, 0);
    final offsets = List<int>.filled(count, 0);

    var lastId = 0;
    for (var i = 0; i < count; i++) {
      lastId += readVarint();
      tileIds[i] = lastId;
    }
    for (var i = 0; i < count; i++) {
      runLengths[i] = readVarint();
    }
    for (var i = 0; i < count; i++) {
      lengths[i] = readVarint();
    }
    for (var i = 0; i < count; i++) {
      final tmp = readVarint();
      if (i > 0 && tmp == 0) {
        offsets[i] = offsets[i - 1] + lengths[i - 1];
      } else {
        offsets[i] = tmp - 1;
      }
    }

    return List<_PmtilesEntry>.generate(
      count,
      (i) => _PmtilesEntry(
        tileId: tileIds[i],
        offset: offsets[i],
        length: lengths[i],
        runLength: runLengths[i],
      ),
    );
  }

  static int zxyToTileId(int z, int x, int y) {
    if (z == 0) return 0;
    final baseId = ((1 << (2 * z)) - 1) ~/ 3;
    final n = 1 << z;
    var tx = x;
    var ty = y;
    var d = 0;
    var s = n ~/ 2;
    while (s > 0) {
      final rx = (tx & s) > 0 ? 1 : 0;
      final ry = (ty & s) > 0 ? 1 : 0;
      d += s * s * ((3 * rx) ^ ry);
      if (ry == 0) {
        if (rx == 1) {
          tx = s - 1 - tx;
          ty = s - 1 - ty;
        }
        final tmp = tx;
        tx = ty;
        ty = tmp;
      }
      s ~/= 2;
    }
    return baseId + d;
  }
}
