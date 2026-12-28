import 'package:http/http.dart' as http;

import '../../models/routing_models.dart';
import '../storage/random_access_source.dart';
import 'map_download_service.dart';

bool get supportsLocalDownload => false;

Future<DownloadedMapStatus> getLocalStatus() async =>
    const DownloadedMapStatus(exists: false);

Future<RandomAccessByteSource?> openLocalDownloadedMap() async => null;

Future<void> deleteDownloadedMap() async {}

Future<String?> readDownloadedPlacesText() async => null;

Future<int> downloadPlaces(http.Client client, String placesUrl) async {
  throw UnsupportedError(
    'Lokale noodlocatie-updates zijn beschikbaar in de native PARAAT.-app.',
  );
}

Future<DownloadedMapStatus> downloadMap(
  http.Client client,
  MapReleaseManifest manifest, {
  required void Function(double progress, int receivedBytes, int totalBytes)
  onProgress,
}) async {
  throw UnsupportedError(
    'Grote offline kaartdownloads zijn beschikbaar in de native PARAAT.-app (Android, iOS, macOS, Windows, Linux).',
  );
}
