import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ikredme/modals/ikredme_bottom_sheet.dart';
import 'package:ikredme/modals/map_compass_modal.dart';
import 'package:ikredme/modals/map_route_steps_modal/map_route_steps_modal.dart';
import 'package:ikredme/models/ikredme_place.dart';
import 'package:ikredme/models/routing_models.dart';
import 'package:ikredme/screens/mapscreen/widgets/map_compass_overlay.dart';
import 'package:ikredme/screens/mapscreen/widgets/map_scale_bar.dart';
import 'package:ikredme/services/location/compass_service.dart';
import 'package:ikredme/utils/formatters.dart';
import 'package:ikredme/utils/gzip_decoder.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('gunzipBytes decomprimeert gzip-data zonder externe package', () async {
    final original = utf8.encode('IkRedMe Nederland offline noodpakket');
    final compressed = Uint8List.fromList(gzip.encode(original));

    final decompressed = await gunzipBytes(compressed);
    expect(utf8.decode(decompressed), 'IkRedMe Nederland offline noodpakket');
  });

  test('formatters geven consistente Nederlandse opmaak terug', () {
    expect(formatByteSize(0), 'Onbekende grootte');
    expect(formatByteSize(62914560), '60.0 MB');
    expect(formatByteSize(2 * 1024 * 1024 * 1024), '2.00 GB');

    expect(formatDistanceMeters(450), '450 m');
    expect(formatDistanceMeters(44197.9), '44,2 km');

    expect(formatDurationSeconds(30), '1 min');
    expect(formatDurationSeconds(2678.9), '45 min');
    expect(formatDurationSeconds(7200), '2 u');
    expect(formatDurationSeconds(5400), '1 u 30 min');

    expect(formatDutchDate(DateTime(2026, 3, 5)), '05-03-2026');
    expect(formatHourMinute(DateTime(2026, 3, 5, 9, 4)), '09:04');
    expect(
      formatMediaDuration(const Duration(minutes: 2, seconds: 7)),
      '02:07',
    );
    expect(
      normalizeRelativePath('///04_Kaarten/map.pmtiles'),
      '04_Kaarten/map.pmtiles',
    );
  });

  test('EmergencyPoiKind dekt alle 8 noodlocaties zonder duplicatie', () {
    expect(EmergencyPoiKind.values.length, 8);
    expect(
      EmergencyPoiKind.tryFromId('ziekenhuis'),
      EmergencyPoiKind.ziekenhuis,
    );
    expect(EmergencyPoiKind.tryFromId('stad'), isNull);

    const hospital = IkRedMePlace(
      name: 'UMC Utrecht',
      region: 'Utrecht',
      country: 'Nederland',
      kind: 'ziekenhuis',
      lat: 52.085,
      lng: 5.182,
    );
    expect(hospital.isEmergencyPoi, isTrue);
    expect(hospital.kindLabel, 'Ziekenhuis');
    expect(hospital.mapPriority, 0);
    expect(hospital.matchesQuery('umc'), isTrue);
    expect(hospital.matchesQuery('ziekenhuis'), isTrue);
    expect(hospital.matchesQuery('rotterdam'), isFalse);
  });

  test(
    'kompas-hulpfuncties normaliseren graden en Nederlandse windrichtingen',
    () {
      expect(normalizeHeadingDegrees(-45), 315);
      expect(normalizeHeadingDegrees(405), 45);
      expect(compassDirectionDutch(0), 'N');
      expect(compassDirectionDutch(45), 'NO');
      expect(compassDirectionDutch(90), 'O');
      expect(compassDirectionDutch(180), 'Z');
      expect(compassDirectionDutch(270), 'W');
      expect(compassDirectionDutch(315), 'NW');
      expect(compassDirectionFullDutch(45), 'Noordoost');
      expect(shortestAngleDelta(350, 10), 20);
      expect(shortestAngleDelta(10, 350), -20);
      expect(isHeadingOnCourse(45, 60), isTrue);
      expect(isHeadingOnCourse(45, 90), isFalse);
    },
  );

  testWidgets('MapCompassOverlay toont kijkrichting en Op koers indicator', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MapCompassOverlay(
            deviceHeadingDegrees: 42,
            mapRotationDegrees: 0,
            targetBearingDegrees: 50,
            targetDistanceMeters: 320,
            onTap: () {},
          ),
        ),
      ),
    );
    expect(find.text('042° NO'), findsOneWidget);
    expect(find.text('Op koers • 320 m'), findsOneWidget);
  });

  testWidgets('Noodkompas ModalBottomSheet opent en reageert live op koers', (
    tester,
  ) async {
    final notifier = ValueNotifier<IkRedMeCompassSnapshot>(
      const IkRedMeCompassSnapshot(
        deviceHeadingDegrees: 0,
        targetLabel: 'UMC Utrecht',
        targetBearingDegrees: 50,
        targetDistanceMeters: 450,
      ),
    );
    addTearDown(notifier.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => showMapCompassSheet(
                context,
                stateListenable: notifier,
                onStartGps: () {},
                onResetMapNorth: () {},
              ),
              child: const Text('Open kompas'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open kompas'));
    await tester.pumpAndSettle();

    expect(find.text('Noodkompas'), findsOneWidget);
    expect(find.text('000° N'), findsOneWidget);
    expect(find.text('Draai 50° naar rechts'), findsOneWidget);

    notifier.value = const IkRedMeCompassSnapshot(
      deviceHeadingDegrees: 48,
      targetLabel: 'UMC Utrecht',
      targetBearingDegrees: 50,
      targetDistanceMeters: 420,
    );
    await tester.pumpAndSettle();

    expect(find.text('048° NO'), findsOneWidget);
    expect(find.text('OP KOERS — Loop rechtdoor'), findsOneWidget);

    await tester.tap(find.byTooltip('Sluiten'));
    await tester.pumpAndSettle();
    expect(find.text('Noodkompas'), findsNothing);
  });

  testWidgets(
    'Noodkompas toont direct Material spinner en melding tijdens GPS ophalen',
    (tester) async {
      final notifier = ValueNotifier<IkRedMeCompassSnapshot>(
        const IkRedMeCompassSnapshot(),
      );
      addTearDown(notifier.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => showMapCompassSheet(
                  context,
                  stateListenable: notifier,
                  onStartGps: () {
                    notifier.value = const IkRedMeCompassSnapshot(
                      locatingGps: true,
                    );
                  },
                  onResetMapNorth: () {},
                ),
                child: const Text('Open kompas'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open kompas'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Waar ben ik nu? (GPS aan)'));
      await tester.pump();

      expect(find.text('GPS-locatie ophalen...'), findsNWidgets(2));
      expect(find.byType(CircularProgressIndicator), findsNWidgets(2));
    },
  );

  testWidgets('ANWB-stappenlijst toont genummerde stappen en batterijtip', (
    tester,
  ) async {
    const estimate = IkRedMeDistanceEstimate(
      points: [LatLng(52.0907, 5.1214), LatLng(52.0980, 5.1350)],
      directMeters: 1200,
      estimatedRoadMeters: 1450,
      durationSeconds: 300,
      bearingDegrees: 50,
      mode: RouteTravelMode.bike,
      fromLabel: 'Domplein',
      toLabel: 'UMC Utrecht',
      isOfflineFallback: false,
      steps: [
        IkRedMeRouteStep(
          instruction: 'Vertrek in noordelijke richting op Domplein',
          roadName: 'Domplein',
          distanceMeters: 93,
          durationSeconds: 22,
          type: 11,
        ),
        IkRedMeRouteStep(
          instruction: 'Sla linksaf naar Domstraat',
          roadName: 'Domstraat',
          distanceMeters: 226,
          durationSeconds: 65,
          type: 0,
        ),
      ],
    );

    var compassOpened = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => showMapRouteStepsModal(
                context,
                estimate: estimate,
                onOpenCompass: () => compassOpened = true,
              ),
              child: const Text('Open stappen'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open stappen'));
    await tester.pumpAndSettle();

    expect(find.text('Routebeschrijving (Fiets)'), findsOneWidget);
    expect(
      find.text('1. Vertrek in noordelijke richting op Domplein'),
      findsOneWidget,
    );
    expect(find.text('2. Sla linksaf naar Domstraat'), findsOneWidget);
    expect(find.text('226 m'), findsOneWidget);

    await tester.tap(find.text('Noodkompas'));
    await tester.pumpAndSettle();
    expect(compassOpened, isTrue);
  });

  testWidgets(
    'IkRedMeBottomSheetFrame voorkomt overflow bij lange inhoud op klein scherm',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 480));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => showIkRedMeModalBottomSheet<void>(
                  context: context,
                  builder: (_) => IkRedMeBottomSheetFrame(
                    title: 'Lange lijst',
                    body: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (var i = 1; i <= 40; i++)
                          ListTile(title: Text('Regel $i')),
                      ],
                    ),
                  ),
                ),
                child: const Text('Open sheet'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open sheet'));
      await tester.pumpAndSettle();

      expect(find.text('Lange lijst'), findsOneWidget);
      expect(find.byTooltip('Sluiten'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.byTooltip('Sluiten'));
      await tester.pumpAndSettle();
      expect(find.text('Lange lijst'), findsNothing);
    },
  );

  test('computeMapScaleBar schaalt soepel mee van zoom 6 tot zoom 19', () {
    for (var zoom = 6.0; zoom <= 19.0; zoom += 0.5) {
      final scale = computeMapScaleBar(latitude: 52.1, zoom: zoom);
      expect(scale.widthPx, inInclusiveRange(48.0, 130.0));
      expect(scale.label, matches(RegExp(r'^\d+ (m|km)$')));
    }
    final highZoom = computeMapScaleBar(latitude: 52.1, zoom: 18.0);
    expect(highZoom.label, anyOf('20 m', '50 m'));
    final lowZoom = computeMapScaleBar(latitude: 52.1, zoom: 6.0);
    expect(lowZoom.label, '100 km');
  });

  testWidgets('MapScaleBar toont alleen afstand en subtiele licentieknop', (
    tester,
  ) async {
    var tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MapScaleBar(
            label: '500 m',
            widthPx: 84,
            onTapAttribution: () => tapped = true,
          ),
        ),
      ),
    );

    expect(find.text('500 m'), findsOneWidget);
    expect(find.textContaining('Zoom'), findsNothing);
    expect(find.byIcon(Icons.copyright_rounded), findsOneWidget);

    await tester.tap(find.byIcon(Icons.copyright_rounded));
    expect(tapped, isTrue);
  });
}
