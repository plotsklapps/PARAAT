import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paraat/core/models/paraat_models.dart';
import 'package:paraat/core/services/compass_service.dart';
import 'package:paraat/core/utils/formatters.dart';
import 'package:paraat/core/utils/gzip_decoder.dart';
import 'package:paraat/features/maps/widgets/map_compass_sheet.dart';
import 'package:paraat/features/maps/widgets/map_compass_widget.dart';

void main() {
  test('gunzipBytes decomprimeert gzip-data zonder externe package', () async {
    final original = utf8.encode('PARAAT Nederland offline noodpakket');
    final compressed = Uint8List.fromList(gzip.encode(original));

    final decompressed = await gunzipBytes(compressed);
    expect(utf8.decode(decompressed), 'PARAAT Nederland offline noodpakket');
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

    const hospital = ParaatPlace(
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
    final notifier = ValueNotifier<ParaatCompassSnapshot>(
      const ParaatCompassSnapshot(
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

    notifier.value = const ParaatCompassSnapshot(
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
}
