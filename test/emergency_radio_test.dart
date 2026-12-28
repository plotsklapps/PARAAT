import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paraat/app/app_state.dart';
import 'package:paraat/core/data/nl_provinces.dart';
import 'package:paraat/core/data/nl_radio_stations.dart';
import 'package:paraat/core/services/emergency_radio_controller.dart';
import 'package:paraat/features/radio/emergency_radio_page.dart';
import 'package:paraat/features/radio/widgets/appbar_radio_button.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeRadioAudioBackend implements RadioAudioBackend {
  String? lastUrl;
  bool paused = false;
  bool stopped = false;
  double volume = 1.0;

  @override
  Future<void> playUrl(String url, {required double volume}) async {
    lastUrl = url;
    this.volume = volume;
    paused = false;
    stopped = false;
  }

  @override
  Future<void> pause() async {
    paused = true;
  }

  @override
  Future<void> resume() async {
    paused = false;
  }

  @override
  Future<void> stop() async {
    stopped = true;
    paused = false;
  }

  @override
  Future<void> setVolume(double volume) async {
    this.volume = volume;
  }

  @override
  Future<void> dispose() => stop();
}

void main() {
  test(
    'ParaatRadioStations dekt alle 12 provincies en gebruikt uitsluitend HTTPS',
    () {
      expect(ParaatRadioStations.nationalStations.length, 5);
      expect(ParaatRadioStations.regionalStations.length, 13);

      for (final s in ParaatRadioStations.all) {
        expect(s.streamUrl, startsWith('https://'));
      }

      for (final province in ParaatNetherlandsData.provinces) {
        final matches = ParaatRadioStations.forProvince(province.name);
        expect(
          matches,
          isNotEmpty,
          reason: 'Geen zender voor ${province.name}',
        );
      }

      // Zuid-Holland heeft officieel zowel Omroep West als Rijnmond.
      expect(ParaatRadioStations.forProvince('Zuid-Holland').length, 2);

      // Dichtstbijzijnde FM-zender rond 98.9 MHz is NPO Radio 1.
      expect(ParaatRadioStations.nearestOnFmBand(98.8).id, 'npo_radio_1');

      // Offline GPS-detectie bepaalt de juiste regionale rampenzender.
      final alkmaar = ParaatRadioStations.detectByLocation(52.6324, 4.7534);
      expect(alkmaar.provinceName, 'Noord-Holland');
      expect(alkmaar.station.id, 'nh_radio');
      expect(alkmaar.nearestCity, 'Alkmaar');

      final rotterdam = ParaatRadioStations.detectByLocation(51.9244, 4.4777);
      expect(rotterdam.station.id, 'rijnmond');

      final denHaag = ParaatRadioStations.detectByLocation(52.0705, 4.3007);
      expect(denHaag.station.id, 'omroep_west');

      final maastricht = ParaatRadioStations.detectByLocation(50.8514, 5.6910);
      expect(maastricht.station.id, 'l1_radio');
    },
  );

  test('EmergencyRadioController ondersteunt afspelen, pauzeren, offline melding en max 6 favorieten', () async {
    final backend = _FakeRadioAudioBackend();
    var saved = <String>[];
    final controller = EmergencyRadioController(
      backend: backend,
      onSaveFavorites: (ids) async => saved = List<String>.from(ids),
    );
    addTearDown(controller.dispose);

    final radio1 = ParaatRadioStations.byId('npo_radio_1')!;
    await controller.playStation(radio1, isOffline: false);
    expect(controller.status, RadioPlaybackStatus.playing);
    expect(controller.hasActiveSession, isTrue);
    expect(backend.lastUrl, radio1.streamUrl);

    await controller.togglePlayPause(isOffline: false);
    expect(controller.status, RadioPlaybackStatus.paused);
    expect(backend.paused, isTrue);

    await controller.togglePlayPause(isOffline: false);
    expect(controller.status, RadioPlaybackStatus.playing);
    expect(backend.paused, isFalse);

    // Offline geeft duidelijke melding met FM-frequentie
    await controller.playStation(radio1, isOffline: true);
    expect(controller.status, RadioPlaybackStatus.error);
    expect(controller.errorMessage, contains('FM-noodradio'));
    expect(controller.errorMessage, contains('98.9 MHz'));

    // Maximaal 6 favorieten
    for (var i = 0; i < 6; i++) {
      final ok = await controller.toggleFavorite(ParaatRadioStations.all[i]);
      expect(ok, isTrue);
    }
    expect(controller.favoriteIds.length, 6);
    expect(saved.length, 6);

    // 7e favoriet wordt geweigerd
    final seventhOk = await controller.toggleFavorite(
      ParaatRadioStations.all[6],
    );
    expect(seventhOk, isFalse);
    expect(controller.favoriteIds.length, 6);

    // Verwijderen maakt weer ruimte
    final removedOk = await controller.toggleFavorite(
      ParaatRadioStations.all[0],
    );
    expect(removedOk, isTrue);
    expect(controller.favoriteIds.length, 5);

    await controller.stop();
    expect(controller.status, RadioPlaybackStatus.idle);
    expect(controller.hasActiveSession, isFalse);
  });

  testWidgets(
    'AppBarRadioButton toont compacte live pill zonder overflow op 360px scherm',
    (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await tester.binding.setSurfaceSize(const Size(360, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final backend = _FakeRadioAudioBackend();
      final appState = ParaatAppState(
        radioBackend: backend,
        autoFetchLive: false,
      );
      addTearDown(appState.dispose);

      await tester.pumpWidget(
        ParaatScope(
          state: appState,
          child: MaterialApp(
            home: Scaffold(
              appBar: AppBar(
                title: const Text('PARAAT'),
                actions: [
                  const AppBarRadioButton(),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints(
                      minWidth: 36,
                      minHeight: 36,
                    ),
                    padding: const EdgeInsets.all(6),
                    onPressed: () {},
                    icon: const Icon(Icons.system_update_alt_rounded),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints(
                      minWidth: 36,
                      minHeight: 36,
                    ),
                    padding: const EdgeInsets.all(6),
                    onPressed: () {},
                    icon: const Icon(Icons.search_rounded),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints(
                      minWidth: 36,
                      minHeight: 36,
                    ),
                    padding: const EdgeInsets.all(6),
                    onPressed: () {},
                    icon: const Icon(Icons.info_outline_rounded),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints(
                      minWidth: 36,
                      minHeight: 36,
                    ),
                    padding: const EdgeInsets.all(6),
                    onPressed: () {},
                    icon: const Icon(Icons.light_mode_rounded),
                  ),
                ],
              ),
              body: const SizedBox.shrink(),
            ),
          ),
        ),
      );

      // Inactief: gewoon radio-icoon
      expect(find.byTooltip('Noodradio'), findsOneWidget);

      // Start radio: wordt een pill met zendernaam + pauzeknop
      await appState.radio.playStation(
        ParaatRadioStations.byId('rtv_utrecht')!,
        isOffline: false,
      );
      await tester.pumpAndSettle();

      expect(find.text('RTV Utrecht'), findsOneWidget);
      expect(find.byTooltip('Pauzeer radio'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Pauzeer direct via de pill
      await tester.tap(find.byTooltip('Pauzeer radio'));
      await tester.pumpAndSettle();
      expect(appState.radio.isPaused, isTrue);
      expect(find.byTooltip('Hervat radio'), findsOneWidget);
    },
  );

  testWidgets(
    'EmergencyRadioPage toont presets, dropdowns en info-sheet over offline FM-radio',
    (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final backend = _FakeRadioAudioBackend();
      final appState = ParaatAppState(
        radioBackend: backend,
        autoFetchLive: false,
      );
      addTearDown(appState.dispose);

      await tester.pumpWidget(
        ParaatScope(
          state: appState,
          child: const MaterialApp(home: EmergencyRadioPage()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Noodradio'), findsOneWidget);
      // Standaardzender is altijd NPO Radio 1.
      expect(appState.radio.currentStation?.id, 'npo_radio_1');

      // GPS in Alkmaar werkt de regionale knop direct bij naar NH Radio.
      appState.updateGpsLocation(52.6324, 4.7534);
      await tester.pumpAndSettle();

      final scrollable = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.text('NH Radio'),
        200,
        scrollable: scrollable,
      );
      expect(find.text('NH Radio'), findsOneWidget);
      expect(find.text('GPS • Noord-Holland'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Favorieten (0/6)'),
        200,
        scrollable: scrollable,
      );
      expect(find.text('Favorieten (0/6)'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Alle regionale rampenzenders (per provincie)'),
        200,
        scrollable: scrollable,
      );
      expect(
        find.text('Alle regionale rampenzenders (per provincie)'),
        findsOneWidget,
      );

      // Tik op info-icoon voor uitleg over losse FM-noodradio
      await tester.tap(
        find.byTooltip('Belangrijk: offline radio & noodpakket'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Over Noodradio & offline luisteren'), findsOneWidget);
      expect(find.textContaining('standalone'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
