import 'dart:typed_data';

/// Abstracte random-access byte-bron voor grote offline bestanden (zoals PMTiles).
/// Werkt op native met RandomAccessFile, op Web met File.slice(), en in demo met memory bytes.
abstract class RandomAccessByteSource {
  Future<int> length();
  Future<Uint8List> readRange(int offset, int length);
  Future<void> close();
}

class MemoryRandomAccessSource implements RandomAccessByteSource {
  MemoryRandomAccessSource(this._bytes);

  final Uint8List _bytes;

  @override
  Future<int> length() async => _bytes.length;

  @override
  Future<Uint8List> readRange(int offset, int length) async {
    if (offset < 0 || offset >= _bytes.length || length <= 0) {
      return Uint8List(0);
    }
    final end = (offset + length).clamp(offset, _bytes.length);
    return Uint8List.sublistView(_bytes, offset, end);
  }

  @override
  Future<void> close() async {}
}
