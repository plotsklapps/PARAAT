import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paraat/app/app_state.dart';
import 'package:paraat/core/data/nl_provinces.dart';
import 'package:paraat/core/maps/pmtiles_reader.dart';
import 'package:paraat/core/models/noodplan_model.dart';
import 'package:paraat/core/models/routing_models.dart';
import 'package:paraat/core/services/live_gov_service.dart';
import 'package:paraat/core/services/osm_routing_service.dart';
import 'package:paraat/core/storage/demo_storage_source.dart';
import 'package:paraat/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test(
    'PMTiles v3 offline kaart van Nederland wordt correct gelezen',
    () async {
      final storage = DemoStorageSource();
      final raf = await storage.openRandomAccess(
        '04_Kaarten/nederland_offline.pmtiles',
      );
      final reader = await PmtilesReader.open(raf);

      expect(reader.header.specVersion, 3);
      expect(reader.header.isRaster, isTrue);
      expect(reader.header.minZoom, 6);
      expect(reader.header.maxZoom, 9);

      // Zoom 7 tegel rond Midden-Nederland (x=65, y=42)
      final tile = await reader.getTile(7, 65, 42);
      expect(tile, isNotNull);
      expect(tile!.length, greaterThan(100));
      expect(tile.sublist(0, 4), <int>[0x89, 0x50, 0x4E, 0x47]);

      await reader.close();
    },
  );

  test(
    'Nederlandse Denk vooruit bibliotheek is compleet en 100% Nederland',
    () async {
      final state = ParaatAppState(autoFetchLive: false);
      await state.initialize();

      expect(state.errorMessage, isNull);
      expect(state.manifest, isNotNull);
      expect(state.manifest!.guides.length, 21);
      expect(state.manifest!.documents.length, 2);
      expect(state.manifest!.videos.length, 1);
      expect(state.places.length, greaterThan(10000));

      // Controleer alle 8 Nederlandse noodlocatie-categorieën
      expect(
        state.places.where((p) => p.kind == 'ziekenhuis').length,
        greaterThan(100),
      );
      expect(
        state.places.where((p) => p.kind == 'huisartsenpost').length,
        greaterThan(40),
      );
      expect(
        state.places.where((p) => p.kind == 'politie').length,
        greaterThan(300),
      );
      expect(
        state.places.where((p) => p.kind == 'brandweer').length,
        greaterThan(800),
      );
      expect(
        state.places.where((p) => p.kind == 'aed').length,
        greaterThan(3000),
      );
      expect(
        state.places.where((p) => p.kind == 'apotheek').length,
        greaterThan(1000),
      );
      expect(
        state.places.where((p) => p.kind == 'drinkwater').length,
        greaterThan(2000),
      );
      expect(
        state.places.where((p) => p.kind == 'gemeentehuis').length,
        greaterThan(300),
      );
      expect(
        state.places.any((p) => p.address != null && p.address!.isNotEmpty),
        isTrue,
      );

      // Alleen Nederlandse plaatsen
      for (final place in state.places) {
        expect(place.country, 'Nederland');
      }

      // Alle 21 gidsen bestaan en hebben inhoud + bronvermelding
      for (final guide in state.manifest!.guides) {
        final text = await state.loadGuideMarkdown(guide);
        expect(
          text.trim(),
          isNotEmpty,
          reason: 'Gids ${guide.relativePath} is leeg',
        );
        expect(guide.sourceName, isNotNull);
      }

      // Offline zoeken over nieuwe NL-noodplannen & ziekenhuizen
      expect(state.search('cyberaanval'), isNotEmpty);
      expect(state.search('jodiumtabletten'), isNotEmpty);
      expect(state.search('UMC'), isNotEmpty);

      state.dispose();
    },
  );

  test('KNMI Meteoalarm Atom en NOS Binnenland RSS parsers werken', () {
    final futureExpiry = DateTime.now()
        .toUtc()
        .add(const Duration(hours: 6))
        .toIso8601String();
    final sampleAtom =
        '''
<feed xmlns="http://www.w3.org/2005/Atom" xmlns:cap="urn:oasis:names:tc:emergency:cap:1.2">
  <entry>
    <title>Yellow Wind Warning issued for The Netherlands - IJmuiden</title>
    <cap:event>Moderate Wind</cap:event>
    <cap:severity>Moderate</cap:severity>
    <cap:areaDesc>IJmuiden</cap:areaDesc>
    <cap:expires>$futureExpiry</cap:expires>
  </entry>
  <entry>
    <title>Yellow Wind Warning issued for The Netherlands - IJmuiden</title>
    <cap:event>Moderate Wind</cap:event>
    <cap:severity>Moderate</cap:severity>
    <cap:areaDesc>IJmuiden</cap:areaDesc>
    <cap:expires>$futureExpiry</cap:expires>
  </entry>
  <entry>
    <title>Orange Wind Warning issued for The Netherlands - Flushing</title>
    <cap:event>Severe Wind</cap:event>
    <cap:severity>Severe</cap:severity>
    <cap:areaDesc>Flushing</cap:areaDesc>
    <cap:expires>$futureExpiry</cap:expires>
  </entry>
</feed>
''';
    final atomAlerts = LiveGovService.parseMeteoalarmAtom(sampleAtom);
    expect(atomAlerts.length, 2); // Dedupliceert dubbele IJmuiden-entry
    expect(atomAlerts.first.level, KnmiAlertLevel.orange);
    expect(atomAlerts.first.area, 'Vlissingen'); // Vertaald uit Flushing
    expect(atomAlerts.last.level, KnmiAlertLevel.yellow);
    expect(atomAlerts.last.area, 'IJmuiden');
    expect(atomAlerts.last.title, 'Krachtige wind / windstoten');

    final nh = ParaatNetherlandsData.provinceByName('Noord-Holland');
    expect(nh.matchesArea(atomAlerts.last.area), isTrue);
    expect(nh.broadcaster, 'NH Radio');

    const sampleNosRss = '''
<rss version="2.0"><channel><item>
  <title><![CDATA[Minder treinen rond Den Haag na brand bij ProRail]]></title>
  <description><![CDATA[<p>Het treinverkeer blijft ontregeld.</p>]]></description>
  <link>https://nos.nl/l/2645492</link>
  <pubDate>Sun, 27 Dec 2026 17:49:51 +0100</pubDate>
</item></channel></rss>
''';
    final news = LiveGovService.parseNosRss(sampleNosRss);
    expect(news.length, 1);
    expect(news.first.title, contains('Den Haag'));
    expect(news.first.summary, 'Het treinverkeer blijft ontregeld.');
  });

  test('Mijn Noodplan berekent Denk vooruit water- en contant-geldadvies', () {
    const plan = PersonalEmergencyPlan(
      province: 'Gelderland',
      childrenCount: 2,
      localMeetingPoint: 'Dorpsplein',
    );
    expect(plan.recommendedWaterLiters, 36); // 4 personen * 9L
    expect(plan.recommendedCashEuros, 200); // 2*70 + 2*30
    expect(plan.filledStepsCount, 1);
  });

  test(
    'OSM A-naar-B routing, offline fallback, Nominatim en kaartmanifest werken',
    () async {
      const sampleOsrm = '''
{
  "code": "Ok",
  "routes": [
    {
      "distance": 44197.9,
      "duration": 2678.9,
      "geometry": {
        "coordinates": [[5.1214, 52.0907], [5.0500, 52.2000], [4.9041, 52.3676]]
      }
    }
  ]
}
''';
      final carRoute = OsmRoutingService.parseOsrmGeoJson(
        sampleOsrm,
        mode: RouteTravelMode.car,
        fromLabel: 'Utrecht',
        toLabel: 'Amsterdam',
      );
      expect(carRoute, isNotNull);
      expect(carRoute!.points.length, 3);
      expect(carRoute.distanceLabel, '44,2 km');
      expect(carRoute.durationLabel, '45 min');
      expect(carRoute.isOfflineDirectEstimate, isFalse);

      final offlineBike = OsmRoutingService.buildOfflineDirectRoute(
        from: const LatLng(52.0907, 5.1214),
        to: const LatLng(52.3676, 4.9041),
        mode: RouteTravelMode.bike,
        fromLabel: 'Utrecht',
        toLabel: 'Amsterdam',
      );
      expect(offlineBike.isOfflineDirectEstimate, isTrue);
      expect(offlineBike.distanceMeters, greaterThan(30000));
      expect(offlineBike.durationSeconds, greaterThan(6000));

      const sampleNominatim = '''
[
  {
    "name": "Damrak",
    "display_name": "Damrak, Centrum, Amsterdam, Noord-Holland, Nederland",
    "lat": "52.3761096",
    "lon": "4.8980545",
    "type": "road"
  }
]
''';
      final places = OsmRoutingService.parseNominatimJson(sampleNominatim);
      expect(places.length, 1);
      expect(places.first.name, 'Damrak');
      expect(places.first.country, 'Nederland');

      final manifest = MapReleaseManifest.fromJson({
        'version': '2026.12.27',
        'releasedAt': '2026-12-27',
        'pmtilesUrl': 'https://github.com/user/PARAAT/releases/latest/download/nederland.pmtiles',
        'sizeBytes': 62914560,
        'minZoom': 6,
        'maxZoom': 12,
      });
      expect(manifest.version, '2026.12.27');
      expect(manifest.sizeLabel, '60.0 MB');

      // Test opslaan en verwijderen van offline routes in AppState
      final state = ParaatAppState(autoFetchLive: false);
      await state.initialize();
      await state.saveOfflineRoute(
        SavedOfflineRoute(
          id: 'route-1',
          name: 'Utrecht → Amsterdam',
          route: carRoute,
        ),
      );
      expect(state.savedRoutes.length, 1);
      expect(state.savedRoutes.first.name, 'Utrecht → Amsterdam');
      await state.deleteOfflineRoute('route-1');
      expect(state.savedRoutes, isEmpty);
      state.dispose();
    },
  );

  testWidgets('PARAAT Nederland start op en schakelt tussen schermen', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final state = ParaatAppState(autoFetchLive: false);
    addTearDown(state.dispose);
    await tester.runAsync(state.initialize);

    await tester.pumpWidget(ParaatApp(state: state));
    await tester.pumpAndSettle();

    expect(find.text('PARAAT'), findsOneWidget);
    expect(find.text('KNMI CODE GROEN'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Officiële overheidswebsites (NL)'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Officiële overheidswebsites (NL)'), findsOneWidget);

    // Ga naar Mijn Noodplan-tab
    await tester.tap(find.text('Noodplan').first);
    await tester.pumpAndSettle();
    expect(find.text('Mijn Noodplan (Denk vooruit)'), findsOneWidget);
    expect(find.text('RTV Utrecht'), findsOneWidget);

    // Ga naar Nood-tab (bevat ook Cyberaanval)
    await tester.tap(find.text('Nood').first);
    await tester.pumpAndSettle();
    expect(find.text('Cyberaanval & digitale uitval'), findsWidgets);

    // Ga naar Kennis-tab
    await tester.tap(find.text('Kennis').first);
    await tester.pumpAndSettle();
    expect(find.text('PARAAT Nederland Startgids (PDF)'), findsOneWidget);
  });
}
