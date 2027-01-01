import 'package:flutter_test/flutter_test.dart';
import 'package:ikredme/data/nl_provinces.dart';
import 'package:ikredme/main.dart';
import 'package:ikredme/models/ikredme_handbook.dart';
import 'package:ikredme/models/knmi_alert.dart';
import 'package:ikredme/models/noodplan_model.dart';
import 'package:ikredme/models/routing_models.dart';
import 'package:ikredme/services/gov/live_gov_service.dart';
import 'package:ikredme/services/location/pdok_location_service.dart';
import 'package:ikredme/services/maps/pmtiles_reader.dart';
import 'package:ikredme/services/storage/demo_storage_source.dart';
import 'package:ikredme/state/ikredme_app_state.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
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
      final state = IkRedMeAppState(autoFetchLive: false);
      await state.initialize();

      final library = state.library;

      expect(library.errorMessage, isNull);
      expect(library.manifest, isNotNull);
      expect(library.manifest!.guides.length, 4);
      expect(library.manifest!.documents.length, 2);
      expect(library.manifest!.videos.length, 1);
      expect(library.places.length, greaterThan(10000));
      expect(state.handbook.isLoaded(HandbookKind.ehbo), isTrue);
      expect(state.handbook.isLoaded(HandbookKind.overleven), isTrue);
      expect(state.handbook.ehbo!.categories.length, 8);
      expect(state.handbook.ehbo!.totalTopicCount, 65);
      expect(state.handbook.overleven!.categories.length, 8);
      expect(state.handbook.overleven!.totalTopicCount, 42);

      // Controleer alle 8 Nederlandse noodlocatie-categorieën
      expect(
        library.places.where((p) => p.kind == 'ziekenhuis').length,
        greaterThan(100),
      );
      expect(
        library.places.where((p) => p.kind == 'huisartsenpost').length,
        greaterThan(40),
      );
      expect(
        library.places.where((p) => p.kind == 'politie').length,
        greaterThan(300),
      );
      expect(
        library.places.where((p) => p.kind == 'brandweer').length,
        greaterThan(800),
      );
      expect(
        library.places.where((p) => p.kind == 'aed').length,
        greaterThan(3000),
      );
      expect(
        library.places.where((p) => p.kind == 'apotheek').length,
        greaterThan(1000),
      );
      expect(
        library.places.where((p) => p.kind == 'drinkwater').length,
        greaterThan(2000),
      );
      expect(
        library.places.where((p) => p.kind == 'gemeentehuis').length,
        greaterThan(300),
      );
      expect(
        library.places.any((p) => p.address != null && p.address!.isNotEmpty),
        isTrue,
      );

      // Alleen Nederlandse plaatsen
      for (final place in library.places) {
        expect(place.country, 'Nederland');
      }

      // Alle 21 gidsen bestaan en hebben inhoud + bronvermelding
      for (final guide in library.manifest!.guides) {
        final text = await library.loadGuideMarkdown(guide);
        expect(
          text.trim(),
          isNotEmpty,
          reason: 'Gids ${guide.relativePath} is leeg',
        );
        expect(guide.sourceName, isNotNull);
      }

      // Offline zoeken over EHBO-handboek, Overleven-handboek, checklist & ziekenhuizen
      expect(state.searchAll('noodpakket'), isNotEmpty);
      expect(state.searchAll('fall-out'), isNotEmpty);
      expect(state.searchAll('tourniquet'), isNotEmpty);
      expect(state.searchAll('UMC'), isNotEmpty);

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

    final nh = IkRedMeNetherlandsData.provinceByName('Noord-Holland');
    expect(nh.matchesArea(atomAlerts.last.area), isTrue);
    expect(nh.broadcaster, 'NH Radio');

    const sampleNosRss = '''
<rss version="2.0"><channel><item>
  <title><![CDATA[Minder treinen rond Den Haag na brand bij ProRail]]></title>
  <description><![CDATA[<p>Het treinverkeer blijft ontregeld.</p><h2>Herstelwerk</h2><p>Monteurs zijn onderweg naar de locatie.</p>]]></description>
  <link>https://nos.nl/l/2645492</link>
  <pubDate>Sun, 27 Dec 2026 17:49:51 +0100</pubDate>
  <enclosure url="https://images.cdn.nos.nl/sample-1024x576.webp" type="image/webp" />
</item></channel></rss>
''';
    final news = LiveGovService.parseNosRss(sampleNosRss);
    expect(news.length, 1);
    expect(news.first.title, contains('Den Haag'));
    expect(news.first.summary, 'Het treinverkeer blijft ontregeld.');
    expect(news.first.fullContent, contains('## Herstelwerk'));
    expect(news.first.fullContent, contains('Monteurs zijn onderweg'));
    expect(
      news.first.imageUrl,
      'https://images.cdn.nos.nl/sample-1024x576.webp',
    );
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

  test('OpenRouteService GeoJSON, PDOK Locatieserver, offline fallback en kaartmanifest werken', () {
    const sampleOrs = '''
{
  "type": "FeatureCollection",
  "features": [
    {
      "type": "Feature",
      "properties": {
        "summary": {
          "distance": 44197.9,
          "duration": 2678.9
        },
        "segments": [
          {
            "steps": [
              {
                "distance": 225.8,
                "duration": 64.8,
                "instruction": "Sla linksaf naar Domstraat",
                "name": "Domstraat",
                "type": 0
              },
              {
                "distance": 559.2,
                "duration": 134.2,
                "instruction": "Sla rechtsaf naar Janskerkhof",
                "name": "Janskerkhof",
                "type": 1
              }
            ]
          }
        ]
      },
      "geometry": {
        "type": "LineString",
        "coordinates": [[5.1214, 52.0907], [5.0500, 52.2000], [4.9041, 52.3676]]
      }
    }
  ]
}
''';
    final carRoute = PdokLocationService.parseOrsGeoJson(
      sampleOrs,
      from: const LatLng(52.0907, 5.1214),
      to: const LatLng(52.3676, 4.9041),
      mode: RouteTravelMode.car,
      fromLabel: 'Utrecht',
      toLabel: 'Amsterdam',
    );
    expect(carRoute, isNotNull);
    expect(carRoute!.isOfflineFallback, isFalse);
    expect(carRoute.points.length, 3);
    expect(carRoute.estimatedRoadDistanceLabel, '44,2 km');
    expect(carRoute.durationLabel, '45 min');
    expect(carRoute.steps.length, 2);
    expect(carRoute.steps.first.instruction, 'Sla linksaf naar Domstraat');
    expect(carRoute.steps.first.distanceLabel, '226 m');

    final bikeEstimate = PdokLocationService.calculateOfflineEstimate(
      from: const LatLng(52.0907, 5.1214),
      to: const LatLng(52.3676, 4.9041),
      mode: RouteTravelMode.bike,
      fromLabel: 'Utrecht',
      toLabel: 'Amsterdam',
    );
    expect(bikeEstimate.isOfflineFallback, isTrue);
    expect(bikeEstimate.points.length, 2);
    expect(bikeEstimate.directMeters, greaterThan(30000));
    expect(bikeEstimate.estimatedRoadMeters, greaterThan(36000));
    expect(bikeEstimate.durationSeconds, greaterThan(6000));
    expect(bikeEstimate.compassDirection, 'NW');

    const samplePdok = '''
{
  "response": {
    "numFound": 1,
    "docs": [
      {
        "type": "weg",
        "weergavenaam": "Damrak, Amsterdam",
        "woonplaatsnaam": "Amsterdam",
        "provincienaam": "Noord-Holland",
        "centroide_ll": "POINT(4.89580599 52.37513402)"
      }
    ]
  }
}
''';
    final places = PdokLocationService.parsePdokLocatieserverJson(samplePdok);
    expect(places.length, 1);
    expect(places.first.name, 'Damrak, Amsterdam');
    expect(places.first.region, 'Amsterdam, Noord-Holland');
    expect(places.first.country, 'Nederland');
    expect(places.first.lat, closeTo(52.3751, 0.001));
    expect(places.first.lng, closeTo(4.8958, 0.001));

    final manifest = MapReleaseManifest.fromJson({
      'version': '2026.12.27',
      'releasedAt': '2026-12-27',
      'pmtilesUrl':
          'https://github.com/plotsklapps/IkRedMe/releases/latest/download/nederland.pmtiles',
      'sizeBytes': 62914560,
      'minZoom': 6,
      'maxZoom': 12,
    });
    expect(manifest.version, '2026.12.27');
    expect(manifest.sizeLabel, '60.0 MB');
  });

  testWidgets('IkRedMe Nederland start op en schakelt tussen schermen', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final state = IkRedMeAppState(autoFetchLive: false);
    addTearDown(state.dispose);
    await tester.runAsync(state.initialize);

    await tester.pumpWidget(IkRedMeApp(state: state));
    await tester.pumpAndSettle();

    expect(find.text('IkRedMe'), findsOneWidget);
    expect(find.text('KNMI CODE GROEN'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.byType(TabBar), findsOneWidget);

    // Open de Drawer via het menu-icoon linksboven
    await tester.tap(find.byTooltip('Menu openen'));
    await tester.pumpAndSettle();
    expect(find.text('Updates'), findsOneWidget);
    expect(find.text('Zoeken'), findsOneWidget);
    expect(find.text('Donker thema'), findsOneWidget);
    expect(find.text('Bronnen, disclaimer & opslag'), findsOneWidget);
    expect(find.text('Instellingen (binnenkort)'), findsOneWidget);

    // Sluit de Drawer
    await tester.tapAt(const Offset(1100, 400));
    await tester.pumpAndSettle();

    // Ga naar het eigen Nieuws-tabblad (NOS Binnenland)
    await tester.tap(find.text('Nieuws').first);
    await tester.pumpAndSettle();
    expect(find.text('NOS Nieuws (Binnenland)'), findsOneWidget);

    // Ga naar Mijn Noodplan-tab via de scrollbare TabBar
    await tester.tap(find.text('Noodplan').first);
    await tester.pumpAndSettle();
    expect(find.text('Mijn Noodplan (Denk vooruit)'), findsOneWidget);
    expect(find.text('RTV Utrecht'), findsOneWidget);

    // Ga naar het nieuwe EHBO Noodhandboek-tabblad (8 hoofdstukken)
    await tester.tap(find.text('EHBO').first);
    await tester.pumpAndSettle();
    expect(find.text('Eerste Hulp (EHBO)'), findsOneWidget);
    expect(find.text('Hoofdstukken (8)'), findsOneWidget);

    // Ga naar het samengevoegde Overleven-tabblad (8 hoofdstukken)
    await tester.tap(find.text('Overleven').first);
    await tester.pumpAndSettle();
    expect(find.text('Overleven & Noodsituaties'), findsOneWidget);
    expect(find.text('Hoofdstukken (8)'), findsOneWidget);

    // Ga naar het eigen Noodradio-tabblad
    await tester.tap(find.text('Noodradio').first);
    await tester.pumpAndSettle();
    expect(find.text('Directe noodzenders'), findsOneWidget);

    // Home-knop rechtsboven gaat direct terug naar Start
    await tester.tap(find.byTooltip('Naar Start'));
    await tester.pumpAndSettle();
    expect(find.text('KNMI CODE GROEN'), findsOneWidget);

    // Ga naar Kennisbank-tab (scrollbare TabBar)
    await tester.ensureVisible(find.text('Kennisbank').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kennisbank').first);
    await tester.pumpAndSettle();
    expect(find.text('IkRedMe Startgids (PDF)'), findsOneWidget);
  });
}
