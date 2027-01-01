import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:video_player/video_player.dart';

import '../data/nl_radio_stations.dart';
import '../models/radio_station.dart';

enum RadioPlaybackStatus { idle, connecting, playing, paused, error }

/// Abstracte audio-backend zodat de Noodradio-speler met de al aanwezige
/// `video_player` werkt (zonder extra audio-package) én volledig testbaar is.
abstract class RadioAudioBackend {
  Future<void> playUrl(String url, {required double volume});
  Future<void> pause();
  Future<void> resume();
  Future<void> stop();
  Future<void> setVolume(double volume);
  Future<void> dispose();
}

class VideoPlayerRadioBackend implements RadioAudioBackend {
  VideoPlayerController? _controller;

  static const Duration _connectTimeout = Duration(seconds: 12);

  @override
  Future<void> playUrl(String url, {required double volume}) async {
    await stop();
    final controller = VideoPlayerController.networkUrl(Uri.parse(url));
    _controller = controller;
    try {
      await controller.initialize().timeout(_connectTimeout);
      await controller.setVolume(volume.clamp(0.0, 1.0));
      await controller.play();
    } catch (_) {
      if (_controller == controller) {
        _controller = null;
      }
      await controller.dispose();
      rethrow;
    }
  }

  @override
  Future<void> pause() async {
    await _controller?.pause();
  }

  @override
  Future<void> resume() async {
    await _controller?.play();
  }

  @override
  Future<void> stop() async {
    final prev = _controller;
    _controller = null;
    if (prev != null) {
      try {
        await prev.pause();
      } catch (_) {}
      await prev.dispose();
    }
  }

  @override
  Future<void> setVolume(double volume) async {
    await _controller?.setVolume(volume.clamp(0.0, 1.0));
  }

  @override
  Future<void> dispose() => stop();
}

/// App-brede controller voor de Noodradio zodat audio binnen IkRedMe blijft
/// doorspelen terwijl de gebruiker andere pagina's bekijkt.
class EmergencyRadioController extends ChangeNotifier {
  EmergencyRadioController({RadioAudioBackend? backend, this.onSaveFavorites})
    : _backend = backend ?? VideoPlayerRadioBackend();

  final RadioAudioBackend _backend;
  final Future<void> Function(List<String> favoriteIds)? onSaveFavorites;

  EmergencyRadioStation? _currentStation;
  RadioPlaybackStatus _status = RadioPlaybackStatus.idle;
  String? _errorMessage;
  double _volume = 1.0;
  double _tunedFrequencyMhz = 98.9;
  List<String> _favoriteIds = <String>[];
  Map<String, String> _streamUrlOverrides = const <String, String>{};
  int _requestId = 0;

  EmergencyRadioStation? get currentStation => _currentStation;
  RadioPlaybackStatus get status => _status;
  String? get errorMessage => _errorMessage;
  double get volume => _volume;
  double get tunedFrequencyMhz => _tunedFrequencyMhz;
  List<String> get favoriteIds => List.unmodifiable(_favoriteIds);

  List<EmergencyRadioStation> get favoriteStations => _favoriteIds
      .map(IkRedMeRadioStations.byId)
      .whereType<EmergencyRadioStation>()
      .toList(growable: false);

  bool isFavorite(String stationId) => _favoriteIds.contains(stationId);

  bool get hasActiveSession =>
      _currentStation != null && _status != RadioPlaybackStatus.idle;

  bool get isPlaying => _status == RadioPlaybackStatus.playing;
  bool get isConnecting => _status == RadioPlaybackStatus.connecting;
  bool get isPaused => _status == RadioPlaybackStatus.paused;

  void loadSavedFavorites(List<String> ids) {
    _favoriteIds = ids
        .where((id) => IkRedMeRadioStations.byId(id) != null)
        .take(IkRedMeRadioStations.maxFavorites)
        .toList();
    notifyListeners();
  }

  void setStreamUrlOverrides(Map<String, String> overrides) {
    _streamUrlOverrides = Map<String, String>.unmodifiable(overrides);
    notifyListeners();
  }

  String resolveStreamUrl(EmergencyRadioStation station) =>
      _streamUrlOverrides[station.id] ?? station.streamUrl;

  /// Synchroniseert de initiële zender/frequentie zonder direct te gaan spelen.
  void ensureDefaultStation(EmergencyRadioStation fallbackStation) {
    if (_currentStation != null) return;
    _currentStation = fallbackStation;
    _tunedFrequencyMhz = fallbackStation.primaryFmMhz ?? 98.9;
  }

  /// Voegt toe aan of verwijdert uit Favorieten (max. 6).
  /// Retourneert `false` wanneer het maximum van 6 al is bereikt bij toevoegen.
  Future<bool> toggleFavorite(EmergencyRadioStation station) async {
    if (_favoriteIds.contains(station.id)) {
      _favoriteIds = _favoriteIds.where((id) => id != station.id).toList();
      notifyListeners();
      await onSaveFavorites?.call(_favoriteIds);
      return true;
    }
    if (_favoriteIds.length >= IkRedMeRadioStations.maxFavorites) {
      return false;
    }
    _favoriteIds = [..._favoriteIds, station.id];
    notifyListeners();
    await onSaveFavorites?.call(_favoriteIds);
    return true;
  }

  /// Past alleen de visuele FM-frequentie aan tijdens het draaien aan de knop.
  void previewFrequency(double mhz) {
    final clamped = mhz.clamp(
      IkRedMeRadioStations.minFmMhz,
      IkRedMeRadioStations.maxFmMhz,
    );
    if ((_tunedFrequencyMhz - clamped).abs() < 0.05) return;
    _tunedFrequencyMhz = (clamped * 10).round() / 10.0;
    notifyListeners();
  }

  /// Klikt na het loslaten van de draaiknop vast op de dichtstbijzijnde rampenzender.
  Future<EmergencyRadioStation> tuneToNearestFrequency(
    double mhz, {
    required bool isOffline,
  }) async {
    final nearest = IkRedMeRadioStations.nearestOnFmBand(mhz);
    await playStation(nearest, isOffline: isOffline);
    return nearest;
  }

  /// Springt via de Scan-knoppen (`<<` / `>>`) naar de vorige of volgende FM-zender.
  Future<EmergencyRadioStation> scanStep(
    int delta, {
    required bool isOffline,
  }) async {
    final list = IkRedMeRadioStations.fmTunerStations;
    var index = list.indexWhere((s) => s.id == _currentStation?.id);
    if (index < 0) {
      final nearest = IkRedMeRadioStations.nearestOnFmBand(_tunedFrequencyMhz);
      index = list.indexWhere((s) => s.id == nearest.id);
    }
    final nextIndex = (index + delta) % list.length;
    final station = list[nextIndex < 0 ? nextIndex + list.length : nextIndex];
    await playStation(station, isOffline: isOffline);
    return station;
  }

  Future<void> playStation(
    EmergencyRadioStation station, {
    required bool isOffline,
  }) async {
    final req = ++_requestId;
    _currentStation = station;
    if (station.primaryFmMhz != null) {
      _tunedFrequencyMhz = station.primaryFmMhz!;
    }
    _errorMessage = null;

    if (isOffline) {
      await _backend.stop();
      if (req != _requestId) return;
      _status = RadioPlaybackStatus.error;
      _errorMessage =
          'Geen internetverbinding. Live radio werkt alleen met internet — '
          'stem een losse FM-noodradio af op ${station.fmSummary}.';
      notifyListeners();
      return;
    }

    _status = RadioPlaybackStatus.connecting;
    notifyListeners();

    try {
      await _backend.playUrl(resolveStreamUrl(station), volume: _volume);
      if (req != _requestId) return;
      _status = RadioPlaybackStatus.playing;
      _errorMessage = null;
    } catch (_) {
      if (req != _requestId) return;
      _status = RadioPlaybackStatus.error;
      _errorMessage =
          'Kan ${station.name} nu niet afspelen. Controleer je internetverbinding '
          'of gebruik zonder internet een losse FM-noodradio (${station.fmSummary}).';
    }
    notifyListeners();
  }

  Future<void> togglePlayPause({required bool isOffline}) async {
    final station = _currentStation;
    if (station == null) return;

    if (_status == RadioPlaybackStatus.playing) {
      await _backend.pause();
      _status = RadioPlaybackStatus.paused;
      notifyListeners();
      return;
    }

    if (_status == RadioPlaybackStatus.paused && !isOffline) {
      try {
        await _backend.resume();
        _status = RadioPlaybackStatus.playing;
        _errorMessage = null;
        notifyListeners();
        return;
      } catch (_) {
        // Herverbind vers als de livestream tussentijds verbroken is.
      }
    }

    await playStation(station, isOffline: isOffline);
  }

  Future<void> stop() async {
    _requestId++;
    await _backend.stop();
    _status = RadioPlaybackStatus.idle;
    _errorMessage = null;
    notifyListeners();
  }

  Future<void> setVolume(double value) async {
    _volume = value.clamp(0.0, 1.0);
    notifyListeners();
    await _backend.setVolume(_volume);
  }

  @override
  void dispose() {
    unawaited(_backend.dispose());
    super.dispose();
  }
}
