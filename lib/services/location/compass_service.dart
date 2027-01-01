import 'dart:async';

import 'package:flutter/services.dart';

/// Normaliseert een hoek in graden naar `[0, 360)`.
double normalizeHeadingDegrees(double degrees) => ((degrees % 360) + 360) % 360;

/// Kleinste draaihoek van `fromDeg` naar `toDeg` in `[-180, 180]`.
/// Positief = rechtsom draaien, negatief = linksom draaien.
double shortestAngleDelta(double fromDeg, double toDeg) =>
    ((toDeg - fromDeg + 540) % 360) - 180;

/// True wanneer de huidige kijkrichting binnen `toleranceDegrees` van de doelpeiling ligt.
bool isHeadingOnCourse(
  double headingDeg,
  double targetBearingDeg, {
  double toleranceDegrees = 20,
}) =>
    shortestAngleDelta(headingDeg, targetBearingDeg).abs() <= toleranceDegrees;

/// Nederlandse 8-punts afkorting op basis van kompasgraden (0° = Noord).
String compassDirectionDutch(double degrees) {
  const directions = ['N', 'NO', 'O', 'ZO', 'Z', 'ZW', 'W', 'NW'];
  final normalized = normalizeHeadingDegrees(degrees);
  final index = ((normalized + 22.5) ~/ 45) % 8;
  return directions[index];
}

/// Volledige Nederlandse naam van de 8-punts windrichting.
String compassDirectionFullDutch(double degrees) {
  const directions = [
    'Noord',
    'Noordoost',
    'Oost',
    'Zuidoost',
    'Zuid',
    'Zuidwest',
    'West',
    'Noordwest',
  ];
  final normalized = normalizeHeadingDegrees(degrees);
  final index = ((normalized + 22.5) ~/ 45) % 8;
  return directions[index];
}

/// Platform-native kompasstream (Android `SensorManager` / iOS `CLLocationManager`)
/// zonder externe packages. Op desktop/web (zonder magnetometer) blijft de stream
/// veilig stil zonder foutmeldingen.
class IkRedMeCompassService {
  static const EventChannel _channel = EventChannel(
    'dev.plotsklapps.ikredme/compass',
  );

  Stream<double> headingStream() async* {
    try {
      await for (final event in _channel.receiveBroadcastStream()) {
        if (event is num && event.isFinite) {
          yield normalizeHeadingDegrees(event.toDouble());
        }
      }
    } on MissingPluginException {
      // Desktop / web / widget tests: geen native kompaschannel geregistreerd.
    } catch (_) {
      // Geen kompassensor beschikbaar op dit platform; val veilig terug.
    }
  }
}
