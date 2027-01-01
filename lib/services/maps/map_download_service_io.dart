import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../constants/app_constants.dart';
import '../../models/routing_models.dart';
import '../storage/file_random_access_source.dart';
import '../storage/random_access_source.dart';
import 'map_download_service.dart';

bool get supportsLocalDownload => true;

const List<int> _pmtilesV3Magic = [
  0x50, 0x4D, 0x54, 0x69, 0x6C, 0x65, 0x73, 3, // "PMTiles" + v3
];

Future<File> _mapsFile(String fileName) async {
  final dir = await getApplicationSupportDirectory();
  final mapsDir = Directory(p.join(dir.path, 'ikredme_maps'));
  if (!await mapsDir.exists()) {
    await mapsDir.create(recursive: true);
  }
  return File(p.join(mapsDir.path, fileName));
}

Future<File> _mapFile() => _mapsFile('nederland.pmtiles');

Future<File> _placesFile() => _mapsFile('plaatsen_nederland.json');

Future<void> _replaceAtomically(File tempFile, File targetFile) async {
  if (await targetFile.exists()) {
    await targetFile.delete();
  }
  await tempFile.rename(targetFile.path);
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
  final raf = await file.open();
  return FileRandomAccessSource(raf);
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
          'User-Agent': IkRedMeConstants.userAgent,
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
    throw const FormatException('Ongeldig noodlocaties-bestand ontvangen.');
  }

  final targetFile = await _placesFile();
  final tempFile = File('${targetFile.path}.part');
  await tempFile.writeAsString(text);
  await _replaceAtomically(tempFile, targetFile);
  return decoded.length;
}

Future<void> deleteDownloadedMap() async {
  final file = await _mapFile();
  if (await file.exists()) {
    await file.delete();
  }
}

bool _hasValidPmtilesV3Header(List<int> bytes) {
  if (bytes.length < _pmtilesV3Magic.length) return false;
  for (var i = 0; i < _pmtilesV3Magic.length; i++) {
    if (bytes[i] != _pmtilesV3Magic[i]) return false;
  }
  return true;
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
    ..headers['User-Agent'] = IkRedMeConstants.userAgent;
  final streamed = await client.send(request);
  if (streamed.statusCode != 200) {
    throw StateError(
      'Download mislukt (HTTP ${streamed.statusCode}). Controleer je internetverbinding.',
    );
  }

  final total = streamed.contentLength ?? manifest.sizeBytes;
  var received = 0;
  final sink = tempFile.openWrite();
  var sinkClosed = false;
  final headerPreview = <int>[];

  try {
    await for (final chunk in streamed.stream) {
      sink.add(chunk);
      if (headerPreview.length < _pmtilesV3Magic.length) {
        final need = _pmtilesV3Magic.length - headerPreview.length;
        headerPreview.addAll(chunk.take(need));
      }
      received += chunk.length;
      final progress = total > 0 ? (received / total).clamp(0.0, 1.0) : 0.0;
      onProgress(progress, received, total);
    }
    await sink.flush();
    await sink.close();
    sinkClosed = true;

    if (!_hasValidPmtilesV3Header(headerPreview)) {
      await tempFile.delete();
      throw const FormatException(
        'Het gedownloade kaartbestand is beschadigd of ongeldig.',
      );
    }

    await _replaceAtomically(tempFile, targetFile);
  } catch (_) {
    if (!sinkClosed) {
      await sink.close();
    }
    if (await tempFile.exists()) {
      await tempFile.delete();
    }
    rethrow;
  }

  return getLocalStatus();
}
