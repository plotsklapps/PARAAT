import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ikredme/data/nl_radio_stations.dart';
import 'package:ikredme/modals/update_center_modal/update_center_modal.dart';
import 'package:ikredme/models/live_gov_snapshot.dart';
import 'package:ikredme/models/routing_models.dart';
import 'package:ikredme/services/gov/live_gov_service.dart';
import 'package:ikredme/services/maps/map_download_service.dart';
import 'package:ikredme/services/radio/radio_stream_updater.dart';
import 'package:ikredme/services/storage/ikredme_storage.dart';
import 'package:ikredme/services/storage/random_access_source.dart';
import 'package:ikredme/state/ikredme_app_state.dart';
import 'package:ikredme/state/ikredme_scope.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _InMemoryTestStorage implements IkRedMeStorageSource {
  @override
  String get sourceName => 'TestStorage';

  @override
  bool get isDemo => true;

  @override
  String? get persistedPath => null;

  @override
  Future<bool> exists(String relativePath) async => false;

  @override
  Future<String> readText(String relativePath) async => '[]';

  @override
  Future<Uint8List> readBytes(String relativePath) async => Uint8List(0);

  @override
  Future<RandomAccessByteSource> openRandomAccess(String relativePath) =>
      throw UnimplementedError();

  @override
  Future<String?> resolveNativeFilePath(String relativePath) async => null;

  @override
  Future<String?> resolveWebObjectUrl(
    String relativePath, {
    required String mimeType,
  }) async => null;

  @override
  Future<void> close() async {}
}

class _FakeLiveGovService extends LiveGovService {
  int fetchCount = 0;

  @override
  Future<LiveFetchOutcome> fetchLatest({LiveGovSnapshot? fallback}) async {
    fetchCount++;
    return LiveFetchOutcome(
      isOnline: true,
      note: 'Online testdata',
      snapshot: LiveGovSnapshot(
        lastSyncedIso: DateTime.now().toIso8601String(),
      ),
    );
  }
}

class _FakeMapDownloadService extends MapDownloadService {
  _FakeMapDownloadService({required this.manifest, this.localExists = false});

  final MapReleaseManifest manifest;
  bool localExists;
  int mapDownloadCalls = 0;
  int placesDownloadCalls = 0;

  @override
  bool get supportsLocalDownload => true;

  @override
  Future<DownloadedMapStatus> getLocalStatus() async => DownloadedMapStatus(
    exists: localExists,
    sizeBytes: localExists ? manifest.sizeBytes : 0,
  );

  @override
  Future<MapReleaseManifest> fetchManifest(String manifestUrl) async =>
      manifest;

  @override
  Future<DownloadedMapStatus> downloadMap(
    MapReleaseManifest manifest, {
    required void Function(double progress, int receivedBytes, int totalBytes)
    onProgress,
  }) async {
    mapDownloadCalls++;
    onProgress(0.5, manifest.sizeBytes ~/ 2, manifest.sizeBytes);
    onProgress(1.0, manifest.sizeBytes, manifest.sizeBytes);
    localExists = true;
    return DownloadedMapStatus(exists: true, sizeBytes: manifest.sizeBytes);
  }

  @override
  Future<int> downloadPlaces(String placesUrl) async {
    placesDownloadCalls++;
    return manifest.placesCount;
  }

  @override
  Future<String?> readDownloadedPlacesText() async => null;
}

class _FakeRadioStreamUpdateService extends RadioStreamUpdateService {
  int updateCalls = 0;

  @override
  Future<RadioStreamCheckSummary> updateAndVerify({
    String remoteUrl = '',
    Map<String, String> currentOverrides = const {},
    void Function(int checked, int total)? onProgress,
  }) async {
    updateCalls++;
    onProgress?.call(
      IkRedMeRadioStations.all.length,
      IkRedMeRadioStations.all.length,
    );
    return RadioStreamCheckSummary(
      totalStations: IkRedMeRadioStations.all.length,
      reachableStations: IkRedMeRadioStations.all.length,
      unreachableNames: const [],
      updatedOverrides: const {
        'npo_radio_1': 'https://icecast.omroep.nl/radio1-bb-mp3',
      },
      remoteVersion: '2026.12.28',
      releasedAt: '2026-12-28',
    );
  }
}

void main() {
  testWidgets(
    'Updatecentrum werkt met 1 knop alleen verouderde onderdelen bij en toont vinkjes',
    (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});

      const manifest = MapReleaseManifest(
        version: '2026.12.28',
        releasedAt: '2026-12-28',
        pmtilesUrl: 'https://example.org/nederland.pmtiles',
        sizeBytes: 60 * 1024 * 1024,
        minZoom: 6,
        maxZoom: 13,
        placesUrl: 'https://example.org/plaatsen_nederland.json',
        placesSizeBytes: 1700000,
        placesCount: 10959,
        radioStreamsUrl: 'https://example.org/radio_streams.json',
        radioStreamsCount: 18,
      );

      final fakeLive = _FakeLiveGovService();
      final fakeMap = _FakeMapDownloadService(
        manifest: manifest,
        localExists: true,
      );
      final fakeRadio = _FakeRadioStreamUpdateService();

      final appState = IkRedMeAppState(
        liveService: fakeLive,
        initialStorage: _InMemoryTestStorage(),
        autoFetchLive: false,
      );
      addTearDown(appState.dispose);

      // Markeer kaart al als up-to-date zodat hij NIET opnieuw wordt gedownload!
      await appState.updates.setDownloadedMapVersion(
        '2026.12.28',
        releasedAt: '2026-12-28',
      );

      await tester.pumpWidget(
        IkRedMeScope(
          state: appState,
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () => showIkRedMeUpdateCenterSheet(
                    context,
                    mapService: fakeMap,
                    radioUpdateService: fakeRadio,
                  ),
                  child: const Text('Open Updates'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Updates'));
      await tester.pumpAndSettle();

      // 4 onderdelen hebben updates nodig (NL-Alert/KNMI, NOS Nieuws, Noodlocaties, Radio); kaart is al Actueel!
      expect(find.text('Updates voor IkRedMe'), findsOneWidget);
      expect(find.text('NOS Nieuwsberichten'), findsOneWidget);
      expect(find.text('Actueel'), findsOneWidget);
      expect(find.text('Werk updates bij (4)'), findsOneWidget);

      await tester.tap(find.text('Werk updates bij (4)'));
      await tester.pumpAndSettle();

      // Kaart werd overgeslagen, de overige 4 onderdelen zijn bijgewerkt!
      expect(fakeMap.mapDownloadCalls, 0);
      expect(fakeLive.fetchCount, 1);
      expect(fakeMap.placesDownloadCalls, 1);
      expect(fakeRadio.updateCalls, 1);

      expect(
        find.text('Alle updates zijn succesvol bijgewerkt!'),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.check_circle_rounded), findsAtLeastNWidgets(5));
      expect(find.text('Opnieuw controleren'), findsOneWidget);
      expect(appState.updates.hasPendingUpdates, isFalse);
      expect(tester.takeException(), isNull);
    },
  );
}
