import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ikredme/modals/nl_alert_detail_modal/nl_alert_detail_modal.dart';
import 'package:ikredme/models/ikredme_place.dart';
import 'package:ikredme/models/knmi_alert.dart';
import 'package:ikredme/models/live_gov_snapshot.dart';
import 'package:ikredme/models/news_item.dart';
import 'package:ikredme/models/nl_alert.dart';
import 'package:ikredme/screens/homescreen/widgets/live_command_card.dart';
import 'package:ikredme/services/gov/live_gov_service.dart';
import 'package:ikredme/state/emergency_radio_controller.dart';
import 'package:ikredme/state/ikredme_app_state.dart';
import 'package:ikredme/state/ikredme_scope.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeRadioBackend implements RadioAudioBackend {
  String? lastUrl;
  bool paused = false;

  @override
  Future<void> playUrl(String url, {required double volume}) async {
    lastUrl = url;
    paused = false;
  }

  @override
  Future<void> pause() async => paused = true;

  @override
  Future<void> resume() async => paused = false;

  @override
  Future<void> stop() async => paused = false;

  @override
  Future<void> setVolume(double volume) async {}

  @override
  Future<void> dispose() async {}
}

class _FakeAlertLiveService extends LiveGovService {
  _FakeAlertLiveService(this.snapshot);

  final LiveGovSnapshot snapshot;

  @override
  Future<LiveFetchOutcome> fetchLatest({
    required LiveGovSnapshot fallback,
  }) async {
    return LiveFetchOutcome(isOnline: true, snapshot: snapshot);
  }
}

void main() {
  test('parseNlAlertsJson parset Nederlandse tekst, status en polygon', () {
    final now = DateTime.now().toUtc();
    final sample = jsonEncode({
      'data': [
        {
          'id': 'nl-1',
          'message': 'Brand met rook in Alkmaar. Sluit ramen en deuren. *** Fire and smoke in Alkmaar.',
          'type': 'alert',
          'start_at': now
              .subtract(const Duration(minutes: 10))
              .toIso8601String(),
          'stop_at': now.add(const Duration(minutes: 50)).toIso8601String(),
          'area': ['52.62,4.74 52.64,4.74 52.64,4.77 52.62,4.77 52.62,4.74'],
        },
      ],
    });

    final alerts = LiveGovService.parseNlAlertsJson(sample);
    expect(alerts.length, 1);
    final alert = alerts.first;
    expect(
      alert.dutchMessage,
      'Brand met rook in Alkmaar. Sluit ramen en deuren.',
    );
    expect(alert.isActiveAt(now), isTrue);
    expect(alert.polygon.length, 5);
    expect(alert.isNearPoint(52.6324, 4.7534), isTrue);
    expect(alert.isNearPoint(50.8514, 5.6910), isFalse); // Maastricht
  });

  testWidgets(
    'LiveCommandCard toont NL-Alert in regio, Internet/GPS/NPO Radio 1 checks en update-melding',
    (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final now = DateTime.now().toUtc();
      final activeAlert = LiveGovService.parseNlAlertsJson(
        jsonEncode({
          'data': [
            {
              'id': 'nl-alkmaar',
              'message': 'Grote brand met rook in Alkmaar. Sluit ramen en deuren. *** Fire in Alkmaar.',
              'type': 'alert',
              'start_at': now
                  .subtract(const Duration(minutes: 5))
                  .toIso8601String(),
              'stop_at': now.add(const Duration(hours: 1)).toIso8601String(),
              'area': [
                '52.62,4.74 52.64,4.74 52.64,4.77 52.62,4.77 52.62,4.74',
              ],
            },
          ],
        }),
      );

      final fakeRadio = _FakeRadioBackend();
      final appState = IkRedMeAppState(
        liveService: _FakeAlertLiveService(
          LiveGovSnapshot(
            nlAlerts: activeAlert,
            govNews: const [
              GovNewsItem(
                title: 'Test NOS bericht',
                summary: 'Samenvatting',
                publishedAt: '',
                url: 'https://nos.nl',
                sourceLabel: 'NOS Binnenland',
              ),
            ],
            lastSyncedIso: now.toIso8601String(),
          ),
        ),
        radioBackend: fakeRadio,
        autoFetchLive: false,
      );
      addTearDown(appState.dispose);

      await appState.live.refresh();
      appState.location.updateLocation(52.6324, 4.7534); // Alkmaar
      appState.updates.setPendingStatus(
        count: 2,
        summary: 'offline kaart, noodradio-zenders',
      );

      await tester.pumpWidget(
        IkRedMeScope(
          state: appState,
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: LiveCommandCard(appState: appState, guideCount: 21),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // NL-Alert prioriteit + GPS-regio + kaartknop
      expect(find.text('NL-ALERT IN JOUW REGIO'), findsOneWidget);
      expect(find.text('Bekijk gevarengebied op kaart'), findsOneWidget);

      // 2×2 systeemchecks (Internet, GPS, NPO Radio 1, NOS Nieuws) + 2 alert-tegels (NL-Alerts, KNMI Alerts)
      expect(find.text('Internet'), findsOneWidget);
      expect(find.text('Online'), findsNWidgets(2));
      expect(find.text('Alkmaar'), findsOneWidget);
      expect(find.text('NPO Radio 1'), findsOneWidget);
      expect(find.text('NOS Nieuws'), findsOneWidget);
      expect(find.text('1 bericht'), findsOneWidget);
      expect(find.text('NL-Alerts'), findsOneWidget);
      expect(find.text('1 actief'), findsOneWidget);
      expect(find.text('KNMI Alerts'), findsOneWidget);
      expect(find.text('Code Groen'), findsOneWidget);
      expect(find.byIcon(Icons.play_circle_filled_rounded), findsOneWidget);
      // 5 groene vinkjes (Internet, GPS, NPO Radio 1, NOS Nieuws, KNMI Code Groen)
      expect(find.byIcon(Icons.check_circle_rounded), findsNWidgets(5));

      // Kwartaalupdate-melding zichtbaar
      expect(find.text('2 updates staan klaar'), findsOneWidget);

      // 1 tik start direct NPO Radio 1 en verandert play-knop naar pauze-knop
      await tester.tap(find.text('NPO Radio 1'));
      await tester.pumpAndSettle();
      expect(appState.radio.isPlaying, isTrue);
      expect(appState.radio.currentStation?.id, 'npo_radio_1');
      expect(fakeRadio.lastUrl, contains('radio1'));
      expect(find.byIcon(Icons.pause_circle_filled_rounded), findsOneWidget);

      // 2e tik pauzeert en verandert terug naar play-knop
      await tester.tap(find.text('NPO Radio 1'));
      await tester.pumpAndSettle();
      expect(appState.radio.isPaused, isTrue);
      expect(find.byIcon(Icons.play_circle_filled_rounded), findsOneWidget);

      // Tik op KNMI Alerts opent de in-app KNMI-alerts modalbottomsheet zonder externe knop
      await tester.tap(find.text('KNMI Alerts'));
      await tester.pumpAndSettle();
      expect(find.text('KNMI-weerwaarschuwingen'), findsOneWidget);
      expect(find.text('Bekijk volledig overzicht op KNMI.nl'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  test('parseMeteoalarmAtom en parseMeteoalarmCapDutch parsen live KNMI XML naar Nederlands', () {
    final futureExpires = DateTime.now()
        .toUtc()
        .add(const Duration(hours: 6))
        .toIso8601String();
    final atomXml =
        '''
<?xml version="1.0" encoding="UTF-8"?>
<feed xmlns="http://www.w3.org/2005/Atom" xmlns:cap="urn:oasis:names:tc:emergency:cap:1.2">
  <entry>
    <cap:areaDesc>Hook of Holland</cap:areaDesc>
    <cap:event>Moderate Wind</cap:event>
    <cap:onset>2026-12-27T10:01:42+00:00</cap:onset>
    <cap:expires>$futureExpires</cap:expires>
    <cap:severity>Moderate</cap:severity>
    <link title="Hook of Holland" href="https://meteoalarm.org?geocode=EMMA_ID:NL802" hreflang="en"/>
    <link type="application/cap+xml" href="https://feeds.meteoalarm.org/api/v1/warnings/feeds-netherlands/abc-123"/>
    <title>Yellow Wind Warning issued for The Netherlands - Hook of Holland</title>
  </entry>
  <entry>
    <cap:areaDesc>Hook of Holland</cap:areaDesc>
    <cap:event>Moderate Wind</cap:event>
    <cap:onset>2026-12-27T10:01:42+00:00</cap:onset>
    <cap:expires>$futureExpires</cap:expires>
    <cap:severity>Moderate</cap:severity>
    <title>Yellow Wind Warning issued for The Netherlands - Hook of Holland</title>
  </entry>
</feed>
''';

    final alerts = LiveGovService.parseMeteoalarmAtom(atomXml);
    expect(alerts.length, 1);
    expect(alerts.first.area, 'Hoek van Holland');
    expect(alerts.first.level, KnmiAlertLevel.yellow);
    expect(
      alerts.first.capUrl,
      'https://feeds.meteoalarm.org/api/v1/warnings/feeds-netherlands/abc-123',
    );

    const capXml = '''
<?xml version="1.0" encoding="utf-8"?>
<alert xmlns="urn:oasis:names:tc:emergency:cap:1.2">
  <info>
    <language>en-GB</language>
    <headline>Chance of wind</headline>
    <description>English text</description>
  </info>
  <info>
    <language>nl-NL</language>
    <headline>Vanaf zondag: kans op wind</headline>
    <description>Kans op krachtige windstoten langs de kust.</description>
    <instruction>Geen instructies beschikbaar</instruction>
  </info>
</alert>
''';
    final dutch = LiveGovService.parseMeteoalarmCapDutch(capXml);
    expect(dutch, 'Kans op krachtige windstoten langs de kust.');
  });

  testWidgets(
    'KNMI waarschuwing toont geen losse regiochips en kleurt de KNMI-tegel geel',
    (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final now = DateTime.now().toUtc();
      const knmiAlerts = [
        KnmiWeatherAlert(
          title: 'Krachtige wind / windstoten',
          summary: 'Kans op krachtige wind.',
          area: 'Rottum',
          level: KnmiAlertLevel.yellow,
        ),
        KnmiWeatherAlert(
          title: 'Krachtige wind / windstoten',
          summary: 'Kans op krachtige wind.',
          area: 'IJmuiden',
          level: KnmiAlertLevel.yellow,
        ),
      ];
      final appState = IkRedMeAppState(
        liveService: _FakeAlertLiveService(
          LiveGovSnapshot(
            knmiAlerts: knmiAlerts,
            knmiAlertHistory: knmiAlerts,
            lastSyncedIso: now.toIso8601String(),
          ),
        ),
        radioBackend: _FakeRadioBackend(),
        autoFetchLive: false,
      );
      addTearDown(appState.dispose);
      await appState.live.refresh();

      await tester.pumpWidget(
        IkRedMeScope(
          state: appState,
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: LiveCommandCard(appState: appState, guideCount: 21),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Geen losse regiochips meer op de live kaart
      expect(find.text('Rottum • Code Geel'), findsNothing);
      expect(find.text('IJmuiden • Code Geel'), findsNothing);

      // De KNMI Alerts tegel heeft zelf de secondary (gele) kleur
      final scheme = Theme.of(tester.element(find.text('KNMI Alerts')))
          .colorScheme;
      final knmiTileMaterial = tester.widget<Material>(
        find
            .ancestor(
              of: find.text('KNMI Alerts'),
              matching: find.byType(Material),
            )
            .first,
      );
      expect(knmiTileMaterial.color, scheme.secondary);

      // KNMI CODE GEEL badge toont waarschuwingsicoon en beide bovenste chips zijn exact even groot
      expect(find.byIcon(Icons.warning_amber_rounded), findsAtLeastNWidgets(2));
      final knmiBadgeRect = tester.getRect(
        find.byKey(const Key('live_status_alert_chip')),
      );
      final onlineBadgeRect = tester.getRect(
        find.byKey(const Key('live_status_online_chip')),
      );
      expect(onlineBadgeRect.left, greaterThan(knmiBadgeRect.right));
      expect(knmiBadgeRect.width, closeTo(onlineBadgeRect.width, 0.5));
      expect(knmiBadgeRect.height, closeTo(onlineBadgeRect.height, 0.5));
    },
  );

  testWidgets(
    'showNlAlertDetailModal groepeert beginbericht, update en eindbericht chronologisch met locatie en tijden',
    (tester) async {
      const raaltePoly = [
        LatLng(52.38, 6.26),
        LatLng(52.39, 6.29),
        LatLng(52.37, 6.29),
      ];
      const alkmaarPoly = [
        LatLng(52.62, 4.74),
        LatLng(52.64, 4.77),
        LatLng(52.62, 4.77),
      ];

      const startMsg = NlAlertItem(
        id: 'raalte-1',
        message: 'Geen stroom in omgeving Raalte. Blijf thuis.',
        type: 'alert',
        startAtIso: '2026-12-11T07:04:29Z',
        stopAtIso: '2026-12-11T10:04:29Z',
        polygon: raaltePoly,
      );
      const midMsg = NlAlertItem(
        id: 'raalte-2',
        message: 'Update Raalte: een deel heeft weer stroom.',
        type: 'alert',
        startAtIso: '2026-12-11T11:31:35Z',
        stopAtIso: '2026-12-11T14:31:35Z',
        polygon: raaltePoly,
      );
      const endMsg = NlAlertItem(
        id: 'raalte-3',
        message: 'Eindbericht: Stroomuitval in omgeving Raalte opgelost.',
        type: 'alert',
        startAtIso: '2026-12-11T20:07:23Z',
        stopAtIso: '2026-12-12T00:07:23Z',
        polygon: raaltePoly,
      );
      const unrelatedMsg = NlAlertItem(
        id: 'alkmaar-1',
        message: 'Brand met rook in Alkmaar.',
        type: 'alert',
        startAtIso: '2026-12-11T07:32:34Z',
        stopAtIso: '2026-12-11T11:32:00Z',
        polygon: alkmaarPoly,
      );

      final allAlerts = [endMsg, midMsg, unrelatedMsg, startMsg];
      final thread = NlAlertItem.buildIncidentThread(endMsg, allAlerts);
      expect(thread.map((e) => e.id).toList(), [
        'raalte-1',
        'raalte-2',
        'raalte-3',
      ]);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => Center(
                child: FilledButton(
                  onPressed: () => showNlAlertDetailModal(
                    ctx,
                    alert: endMsg,
                    allAlerts: allAlerts,
                    places: const [
                      IkRedMePlace(
                        name: 'Raalte',
                        lat: 52.385,
                        lng: 6.275,
                        region: 'Overijssel',
                        country: 'NL',
                        kind: 'stad',
                      ),
                    ],
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(
        find.text('NL-Alert • Omgeving Raalte (Overijssel)'),
        findsOneWidget,
      );
      expect(find.text('Locatie'), findsOneWidget);
      expect(find.text('Starttijd'), findsOneWidget);
      expect(find.text('Eindtijd'), findsOneWidget);
      expect(find.text('BEGINBERICHT'), findsOneWidget);
      expect(find.text('UPDATE 1'), findsOneWidget);
      expect(find.text('EINDBERICHT'), findsOneWidget);
      expect(
        find.text('Geen stroom in omgeving Raalte. Blijf thuis.'),
        findsOneWidget,
      );
      expect(
        find.text('Eindbericht: Stroomuitval in omgeving Raalte opgelost.'),
        findsOneWidget,
      );
      expect(find.text('Brand met rook in Alkmaar.'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
