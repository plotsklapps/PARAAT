import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/routing_models.dart';
import '../storage/random_access_source.dart';
import 'map_download_service.dart';

bool get supportsLocalDownload => true;

Future<File> _mapFile() async {
  final dir = await getApplicationSupportDirectory();
  final mapsDir = Directory(p.join(dir.path, 'paraat_maps'));
  if (!await mapsDir.exists()) {
    await mapsDir.create(recursive: true);
  }
  return File(p.join(mapsDir.path, 'nederland.pmtiles'));
}

Future<DownloadedMapStatus> getLocalStatus() async {
  final file = await _mapFile();
  if (!await file.exists()) {
    return const DownloadedMapStatus(exists: false);
  }
  final len = await file.length();
  return DownloadedMapStatus(
    exists: len >= 127,
    sizeBytes: len,
    localPath: file.path,
  );
}

Future<RandomAccessByteSource?> openLocalDownloadedMap() async {
  final file = await _mapFile();
  if (!await file.exists()) return null;
  if (await file.length() < 127) return null;
  final raf = await file.open(mode: FileMode.read);
  return _DownloadedFileRandomAccess(raf);
}

Future<File> _placesFile() async {
  final dir = await getApplicationSupportDirectory();
  final mapsDir = Directory(p.join(dir.path, 'paraat_maps'));
  if (!await mapsDir.exists()) {
    await mapsDir.create(recursive: true);
  }
  return File(p.join(mapsDir.path, 'plaatsen_nederland.json'));
}

Future<String?> readDownloadedPlacesText() async {
  try {
    final file = await _placesFile();
    if (!await file.exists()) return null;
    final text = await file.readAsString();
    return text.trim().isEmpty ? null : text;
  } catch (_) {
    return null;
  }
}

Future<int> downloadPlaces(http.Client client, String placesUrl) async {
  final uri = Uri.tryParse(placesUrl.trim());
  if (uri == null || !uri.hasScheme) {
    throw const FormatException('Ongeldige placesUrl in manifest.');
  }
  final resp = await client
      .get(
        uri,
        headers: const {
          'User-Agent': 'PARAAT-Nederland/1.3',
          'Accept': 'application/json',
        },
      )
      .timeout(const Duration(seconds: 30));
  if (resp.statusCode != 200 || resp.bodyBytes.isEmpty) {
    throw StateError(
      'Kon noodlocaties niet downloaden (HTTP ${resp.statusCode}).',
    );
  }

  final text = utf8.decode(resp.bodyBytes);
  final decoded = jsonDecode(text);
  if (decoded is! List || decoded.length < 20) {
    throw const FormatException(
      'Ongeldig noodlocaties-bestand ontvangen.',
    );
  }

  final targetFile = await _placesFile();
  final tempFile = File('${targetFile.path}.part');
  await tempFile.writeAsString(text);
  if (await targetFile.exists()) {
    await targetFile.delete();
  }
  await tempFile.rename(targetFile.path);
  return decoded.length;
}

Future<void> deleteDownloadedMap() async {
  final file = await _mapFile();
  if (await file.exists()) {
    await file.delete();
  }
}

Future<DownloadedMapStatus> downloadMap(
  http.Client client,
  MapReleaseManifest manifest, {
  required void Function(double progress, int receivedBytes, int totalBytes)
      onProgress,
}) async {
  final uri = Uri.tryParse(manifest.pmtilesUrl.trim());
  if (uri == null || !uri.hasScheme) {
    throw const FormatException('Ongeldige pmtilesUrl in manifest.');
  }

  final targetFile = await _mapFile();
  final tempFile = File('${targetFile.path}.part');
  if (await tempFile.exists()) {
    await tempFile.delete();
  }

  final request = http.Request('GET', uri)
    ..headers['User-Agent'] = 'PARAAT-Nederland/1.2';
  final streamed = await client.send(request);
  if (streamed.statusCode != 200) {
    throw StateError(
      'Download mislukt (HTTP ${streamed.statusCode}). Controleer je internetverbinding.',
    );
  }

  final total = streamed.contentLength ?? manifest.sizeBytes;
  var received = 0;
  final sink = tempFile.openWrite();
  final headerPreview = <int>[];

  try {
    await for (final chunk in streamed.stream) {
      sink.add(chunk);
      if (headerPreview.length < 8) {
        final need = 8 - headerPreview.length;
        headerPreview.addAll(chunk.take(need));
      }
      received += chunk.length;
      final progress = total > 0 ? (received / total).clamp(0.0, 1.0) : 0.0;
      onProgress(progress, received, total);
    }
    await sink.flush();
    await sink.close();

    // Valideer PMTiles v3 magic header ("PMTiles" + versie 3) vóór atomisch vervangen.
    final isValidHeader = headerPreview.length >= 8 &&
        headerPreview[0] == 0x50 && // P
        headerPreview[1] == 0x4D && // M
        headerPreview[2] == 0x54 && // T
        headerPreview[3] == 0x69 && // i
        headerPreview[4] == 0x6C && // l
        headerPreview[5] == 0x65 && // e
        headerPreview[6] == 0x73 && // s
        headerPreview[7] == 3;
    if (!isValidHeader) {
      await tempFile.delete();
      throw const FormatException(
        'Het gedownloade bestand is geen geldig PMTiles v3 kaartbestand.',
      );
    }

    if (await targetFile.exists()) {
      await targetFile.delete();
    }
    await tempFile.rename(targetFile.path);
  } catch (_) {
    await sink.close();
    if (await tempFile.exists()) {
      await tempFile.delete();
    }
    rethrow;
  }

  return getLocalStatus();
}

class _DownloadedFileRandomAccess implements RandomAccessByteSource {
  _DownloadedFileRandomAccess(this._raf);

  final RandomAccessFile _raf;
  Future<void> _serial = Future<void>.value();

  Future<T> _synchronized<T>(Future<T> Function() action) {
    final next = _serial.then((_) => action());
    _serial = next.then((_) {}, onError: (_) {});
    return next;
  }

  @override
  Future<int> length() => _synchronized(() => _raf.length());

  @override
  Future<Uint8List> readRange(int offset, int length) {
    return _synchronized(() async {
      await _raf.setPosition(offset);
      return _raf.read(length);
    });
  }

  @override
  Future<void> close() => _synchronized(() => _raf.close());
}
