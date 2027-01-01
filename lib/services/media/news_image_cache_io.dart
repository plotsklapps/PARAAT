import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../constants/app_constants.dart';
import '../../models/news_item.dart';

const Duration _imageTimeout = Duration(seconds: 8);
const int _maxImageBytes = 2 * 1024 * 1024; // 2 MB veiligheidsgrens per foto

String _cacheFileNameForUrl(String url) {
  // Stabiele FNV-1a 64-bit hash (geen externe crypto-package nodig).
  var hash = 0xcbf29ce484222325;
  for (final unit in url.codeUnits) {
    hash ^= unit;
    hash = (hash * 0x100000001b3) & 0xFFFFFFFFFFFFFFFF;
  }
  return 'nos_${hash.toRadixString(16)}.img';
}

Future<List<GovNewsItem>> cacheNewsImages(
  List<GovNewsItem> items, {
  http.Client? client,
}) async {
  if (items.isEmpty ||
      !items.any(
        (i) => i.imageUrl != null && i.imageUrl!.startsWith('https://'),
      )) {
    return items;
  }

  Directory cacheDir;
  try {
    final baseDir = await getApplicationSupportDirectory();
    cacheDir = Directory(p.join(baseDir.path, 'ikredme_news_images'));
    if (!await cacheDir.exists()) {
      await cacheDir.create(recursive: true);
    }
  } catch (_) {
    return items;
  }

  final ownsClient = client == null;
  final httpClient = client ?? http.Client();
  final keptFileNames = <String>{};
  final updated = List<GovNewsItem>.from(items);

  try {
    const batchSize = 4;
    for (var i = 0; i < updated.length; i += batchSize) {
      final end = (i + batchSize < updated.length)
          ? i + batchSize
          : updated.length;
      await Future.wait([
        for (var idx = i; idx < end; idx++)
          () async {
            final item = updated[idx];
            final url = item.imageUrl;
            if (url == null || !url.startsWith('https://')) return;

            final fileName = _cacheFileNameForUrl(url);
            keptFileNames.add(fileName);
            final file = File(p.join(cacheDir.path, fileName));

            if (await file.exists() && await file.length() > 100) {
              updated[idx] = item.copyWith(localImagePath: file.path);
              return;
            }

            try {
              final resp = await httpClient
                  .get(
                    Uri.parse(url),
                    headers: const {'User-Agent': IkRedMeConstants.userAgent},
                  )
                  .timeout(_imageTimeout);
              if (resp.statusCode == 200 &&
                  resp.bodyBytes.length > 100 &&
                  resp.bodyBytes.length <= _maxImageBytes) {
                await file.writeAsBytes(resp.bodyBytes, flush: true);
                updated[idx] = item.copyWith(localImagePath: file.path);
              }
            } catch (_) {
              // Sla mislukte afbeelding stil over; netwerk-fallback blijft beschikbaar.
            }
          }(),
      ]);
    }

    // Ruim oude nieuwsafbeeldingen op die niet meer in de actuele feed zitten.
    try {
      await for (final entity in cacheDir.list()) {
        if (entity is File &&
            !keptFileNames.contains(p.basename(entity.path))) {
          await entity.delete();
        }
      }
    } catch (_) {}
  } finally {
    if (ownsClient) httpClient.close();
  }

  return updated;
}

ImageProvider? resolveNewsImageProvider({
  String? localImagePath,
  String? imageUrl,
}) {
  if (localImagePath != null && localImagePath.isNotEmpty) {
    final file = File(localImagePath);
    if (file.existsSync()) {
      return FileImage(file);
    }
  }
  if (imageUrl != null && imageUrl.startsWith('https://')) {
    return NetworkImage(imageUrl);
  }
  return null;
}
