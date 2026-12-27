import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:paraat/core/models/paraat_models.dart';
import 'package:paraat/core/utils/formatters.dart';
import 'package:paraat/core/utils/gzip_decoder.dart';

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
}
