import 'dart:io';
import 'dart:typed_data';

import 'random_access_source.dart';

/// Async-veilige `RandomAccessByteSource` op basis van een `dart:io` `RandomAccessFile`.
/// Serialiseert `setPosition` + `read` zodat gelijktijdige tegel-aanvragen elkaar nooit verstoren.
class FileRandomAccessSource implements RandomAccessByteSource {
  FileRandomAccessSource(this._raf);

  final RandomAccessFile _raf;
  Future<void> _serial = Future<void>.value();

  Future<T> _synchronized<T>(Future<T> Function() action) {
    final next = _serial.then((_) => action());
    _serial = next.then((_) {}, onError: (_) {});
    return next;
  }

  @override
  Future<int> length() => _synchronized(_raf.length);

  @override
  Future<Uint8List> readRange(int offset, int length) {
    return _synchronized(() async {
      await _raf.setPosition(offset);
      return _raf.read(length);
    });
  }

  @override
  Future<void> close() => _synchronized(_raf.close);
}
