import 'dart:io';
import 'dart:typed_data';

Future<Uint8List> gunzipBytes(Uint8List bytes) async {
  return Uint8List.fromList(gzip.decode(bytes));
}
