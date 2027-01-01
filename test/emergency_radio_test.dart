import 'package:flutter_test/flutter_test.dart';
import 'package:ikredme/data/nl_provinces.dart';
import 'package:ikredme/data/nl_radio_stations.dart';
import 'package:ikredme/screens/radioscreen/radio_screen.dart';
import 'package:ikredme/state/emergency_radio_controller.dart';
import 'package:ikredme/state/ikredme_app_state.dart';
import 'package:ikredme/state/ikredme_scope.dart';
import 'package:ikredme/widgets/appbar_radio_chip.dart';
import 'package:material_ui/material_ui.dart';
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
    'IkRedMeRadioStations dekt alle 12 provincies en gebruikt uitsluitend HTTPS',
    () {
      expect(IkRedMeRadioStations.nationalStations.length, 5);
      expect(IkRedMeRadioStations.regionalStations.length, 13);

      for (final s in IkRedMeRadioStations.all) {
        expect(s.streamUrl, startsWith('https://'));
      }

      for (final province in IkRedMeNetherlandsData.provinces) {
        final matches = IkRedMeRadioStations.forProvince(province.name);
        expect(
          matches,
          isNotEmpty,
          reason: 'Geen zender voor ${province.name}',
        );
      }

      // Zuid-Holland heeft officieel zowel Omroep West als Rijnmond.
      expect(IkRedMeRadioStations.forProvince('Zuid-Holland').length, 2);

      // Dichtstbijzijnde FM-zender rond 98.9 MHz is NPO Radio 1.
      expect(IkRedMeRadioStations.nearestOnFmBand(98.8).id, 'npo_radio_1');

      // Offline GPS-detectie bepaalt de juiste regionale rampenzender.
      final alkmaar = IkRedMeRadioStations.detectByLocation(52.6324, 4.7534);
      expect(alkmaar.provinceName, 'Noord-Holland');
      expect(alkmaar.station.id, 'nh_radio');
      expect(alkmaar.nearestCity, 'Alkmaar');

      final rotterdam = IkRedMeRadioStations.detectByLocation(51.9244, 4.4777);
      expect(rotterdam.station.id, 'rijnmond');

      final denHaag = IkRedMeRadioStations.detectByLocation(52.0705, 4.3007);
      expect(denHaag.station.id, 'omroep_west');

      final maastricht = IkRedMeRadioStations.detectByLocation(50.8514, 5.6910);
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

    final radio1 = IkRedMeRadioStations.byId('npo_radio_1')!;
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
      final ok = await controller.toggleFavorite(IkRedMeRadioStations.all[i]);
      expect(ok, isTrue);
    }
    expect(controller.favoriteIds.length, 6);
    expect(saved.length, 6);

    // 7e favoriet wordt geweigerd
    final seventhOk = await controller.toggleFavorite(
      IkRedMeRadioStations.all[6],
    );
    expect(seventhOk, isFalse);
    expect(controller.favoriteIds.length, 6);

    // Verwijderen maakt weer ruimte
    final removedOk = await controller.toggleFavorite(
      IkRedMeRadioStations.all[0],
    );
    expect(removedOk, isTrue);
    expect(controller.favoriteIds.length, 5);

    await controller.stop();
    expect(controller.status, RadioPlaybackStatus.idle);
    expect(controller.hasActiveSession, isFalse);
  });

  testWidgets(
    'IkRedMeAppBarTitle wisselt gecentreerd tussen IkRedMe en live radio-pill',
    (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await tester.binding.setSurfaceSize(const Size(360, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final backend = _FakeRadioAudioBackend();
      final appState = IkRedMeAppState(
        radioBackend: backend,
        autoFetchLive: false,
      );
      addTearDown(appState.dispose);

      await tester.pumpWidget(
        IkRedMeScope(
          state: appState,
          child: MaterialApp(
            home: Scaffold(
              appBar: AppBar(
                centerTitle: true,
                leading: const Icon(Icons.menu_rounded),
                title: const IkRedMeAppBarTitle(),
                actions: const [Icon(Icons.home_rounded)],
              ),
              body: const SizedBox.shrink(),
            ),
          ),
        ),
      );

      // Inactief: toont IkRedMe in het midden
      expect(find.text('IkRedMe'), findsOneWidget);
      expect(find.byTooltip('Pauzeer radio'), findsNothing);

      // Start radio: IkRedMe wordt vervangen door de pill met zendernaam + pauzeknop
      await appState.radio.playStation(
        IkRedMeRadioStations.byId('rtv_utrecht')!,
        isOffline: false,
      );
      await tester.pumpAndSettle();

      expect(find.text('IkRedMe'), findsNothing);
      expect(find.text('RTV Utrecht'), findsOneWidget);
      expect(find.byTooltip('Pauzeer radio'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Pauzeer direct via de pill
      await tester.tap(find.byTooltip('Pauzeer radio'));
      await tester.pumpAndSettle();
      expect(appState.radio.isPaused, isTrue);
      expect(find.byTooltip('Hervat radio'), findsOneWidget);

      // Stop radio: IkRedMe komt direct weer terug in het midden
      await appState.radio.stop();
      await tester.pumpAndSettle();
      expect(find.text('IkRedMe'), findsOneWidget);
    },
  );

  testWidgets(
    'RadioScreen toont presets, dropdowns en info-sheet over offline FM-radio',
    (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final backend = _FakeRadioAudioBackend();
      final appState = IkRedMeAppState(
        radioBackend: backend,
        autoFetchLive: false,
      );
      addTearDown(appState.dispose);

      await tester.pumpWidget(
        IkRedMeScope(
          state: appState,
          child: const MaterialApp(home: Scaffold(body: RadioScreen())),
        ),
      );
      await tester.pumpAndSettle();

      // Standaardzender is altijd NPO Radio 1.
      expect(appState.radio.currentStation?.id, 'npo_radio_1');

      // GPS in Alkmaar werkt de regionale knop direct bij naar NH Radio.
      appState.location.updateLocation(52.6324, 4.7534);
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

      // Scroll terug naar boven en tik op de infobalk voor uitleg over losse FM-noodradio
      await tester.scrollUntilVisible(
        find.byTooltip('Belangrijk: offline radio & noodpakket'),
        -200,
        scrollable: scrollable,
      );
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
