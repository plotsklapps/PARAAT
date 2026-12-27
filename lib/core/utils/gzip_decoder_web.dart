import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

Future<Uint8List> gunzipBytes(Uint8List bytes) async {
  final blob = web.Blob(<JSAny>[bytes.toJS].toJS);
  final ds = web.DecompressionStream('gzip');
  final decompressed = blob.stream().pipeThrough(
    web.ReadableWritablePair(readable: ds.readable, writable: ds.writable),
  );
  final response = web.Response(decompressed);
  final buffer = await response.arrayBuffer().toDart;
  return buffer.toDart.asUint8List();
}
