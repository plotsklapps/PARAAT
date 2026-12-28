import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paraat/app/app_state.dart';
import 'package:paraat/core/services/emergency_radio_controller.dart';
import 'package:paraat/core/services/live_gov_service.dart';
import 'package:paraat/features/home/widgets/live_command_card.dart';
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
      final appState = ParaatAppState(
        liveService: _FakeAlertLiveService(
          LiveGovSnapshot(
            nlAlerts: activeAlert,
            lastSyncedIso: now.toIso8601String(),
          ),
        ),
        radioBackend: fakeRadio,
        autoFetchLive: false,
      );
      addTearDown(appState.dispose);

      await appState.refreshLiveData();
      appState.updateGpsLocation(52.6324, 4.7534); // Alkmaar
      appState.setPendingUpdateStatus(
        count: 2,
        summary: 'offline kaart, noodradio-zenders',
      );

      await tester.pumpWidget(
        ParaatScope(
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

      // 3 checks: Internet (Online), GPS (Alkmaar), NPO Radio 1 (Online + play knop)
      expect(find.text('Internet'), findsOneWidget);
      expect(find.text('Online'), findsNWidgets(2));
      expect(find.text('Alkmaar'), findsOneWidget);
      expect(find.text('NPO Radio 1'), findsOneWidget);
      expect(find.byIcon(Icons.play_circle_filled_rounded), findsOneWidget);
      expect(find.byIcon(Icons.check_circle_rounded), findsNWidgets(3));

      // Kwartaalupdate-melding zichtbaar
      expect(find.text('2 updates staan klaar'), findsOneWidget);

      // 1 tik start direct NPO Radio 1 en verandert play-knop naar pauze-knop
      await tester.tap(find.text('NPO Radio 1'));
      await tester.pumpAndSettle();
      expect(appState.radio.isPlaying, isTrue);
      expect(appState.radio.currentStation?.id, 'npo_radio_1');
      expect(fakeRadio.lastUrl, contains('radio1'));
      expect(find.byIcon(Icons.pause_circle_filled_rounded), findsOneWidget);
      expect(tester.takeException(), isNull);

      // 2e tik pauzeert en verandert terug naar play-knop
      await tester.tap(find.text('NPO Radio 1'));
      await tester.pumpAndSettle();
      expect(appState.radio.isPaused, isTrue);
      expect(find.byIcon(Icons.play_circle_filled_rounded), findsOneWidget);
    },
  );
}
