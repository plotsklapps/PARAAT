import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../data/nl_radio_stations.dart';
import '../models/radio_station.dart';

/// Beheert de actuele GPS-positie van de gebruiker en de automatisch
/// gedetecteerde Nederlandse regio/rampenzender.
class LocationController extends ChangeNotifier {
  double? _latitude;
  double? _longitude;
  DetectedRadioRegion? _detectedRegion;
  bool _isRefreshing = false;
  String? _error;

  double? get latitude => _latitude;
  double? get longitude => _longitude;
  bool get hasLocation => _latitude != null && _longitude != null;
  DetectedRadioRegion? get detectedRegion => _detectedRegion;
  bool get isRefreshing => _isRefreshing;
  String? get error => _error;

  /// Werkt de laatst bekende GPS-locatie bij zodat de Noodradio en NL-Alerts
  /// direct op de juiste regio aansluiten.
  void updateLocation(double lat, double lng) {
    final prevRegion = _detectedRegion;
    final nextRegion = IkRedMeRadioStations.detectByLocation(lat, lng);
    final regionChanged =
        prevRegion == null ||
        prevRegion.station.id != nextRegion.station.id ||
        prevRegion.nearestCity != nextRegion.nearestCity;
    _latitude = lat;
    _longitude = lng;
    _detectedRegion = nextRegion;
    _error = null;
    if (regionChanged) {
      notifyListeners();
    }
  }

  /// Haalt de actuele GPS-positie op (zonder pop-up wanneer [requestPermission]
  /// `false` is). Retourneert een Nederlandse foutmelding of `null` bij succes.
  Future<String?> refresh({bool requestPermission = true}) async {
    if (_isRefreshing) return null;
    if (requestPermission) {
      _isRefreshing = true;
      _error = null;
      notifyListeners();
    }

    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        const msg =
            'GPS staat uit op dit toestel. Schakel locatievoorziening in voor nauwkeurige noodmeldingen en kaarten.';
        if (requestPermission) _error = msg;
        return msg;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied && requestPermission) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied) {
        const msg = 'Locatietoestemming niet verleend.';
        if (requestPermission) _error = msg;
        return msg;
      }
      if (permission == LocationPermission.deniedForever) {
        const msg =
            'Locatietoestemming permanent geblokkeerd. Sta locatie toe in toestelinstellingen.';
        if (requestPermission) _error = msg;
        return msg;
      }

      if (!_isRefreshing) {
        _isRefreshing = true;
        notifyListeners();
      }

      final lastKnown = await Geolocator.getLastKnownPosition();
      if (lastKnown != null) {
        updateLocation(lastKnown.latitude, lastKnown.longitude);
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 10),
        ),
      );
      updateLocation(pos.latitude, pos.longitude);
      _error = null;
      return null;
    } catch (_) {
      const msg =
          'GPS-locatie kon niet worden bepaald. Ga bij het raam of naar buiten en probeer opnieuw.';
      if (requestPermission) _error = msg;
      return msg;
    } finally {
      _isRefreshing = false;
      notifyListeners();
    }
  }
}
