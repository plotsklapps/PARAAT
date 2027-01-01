import 'package:material_ui/material_ui.dart';

/// Centrale app-constanten zodat versie-, URL- en assetpaden maar op één plek staan.
abstract final class IkRedMeConstants {
  static const String appName = 'IkRedMe';
  static const String packageName = 'dev.plotsklapps.ikredme';
  static const String websiteUrl = 'https://ikredme.nl';

  static const String userAgent =
      'IkRedMe-Nederland/1.3 (dev.plotsklapps.ikredme; https://ikredme.nl; offline emergency app)';

  static const String defaultMapManifestUrl =
      'https://github.com/plotsklapps/IkRedMe/releases/latest/download/maps_manifest.json';

  static const String pdokBrtTileUrl =
      'https://service.pdok.nl/brt/achtergrondkaart/wmts/v2_0/standaard/EPSG:3857/{z}/{x}/{y}.png';

  static const String orsDirectionsBaseUrl =
      'https://api.heigit.org/openrouteservice/v2/directions';

  /// OpenRouteService API-key (hard-capped op 2.000 routes/dag gratis).
  /// Wordt tijdens bouwen/draaien ingelezen via `--dart-define-from-file=secrets.json`
  /// (staat in `.gitignore`, nooit hardcoded in de publieke repo).
  static const String orsApiKey = String.fromEnvironment('ORS_API_KEY');

  static const String pdokCopyrightUrl = 'https://www.pdok.nl';
  static const String orsCopyrightUrl = 'https://openrouteservice.org';
  static const String osmCopyrightUrl =
      'https://www.openstreetmap.org/copyright';

  static const String demoAssetPrefix = 'assets/demo_stick/';

  static const double defaultCenterLat = 52.13;
  static const double defaultCenterLng = 5.29;
  static const double defaultMapZoom = 7.2;
}

/// Hoofdtabbladen in de scrollbare TabBar onder de AppBar.
enum IkRedMeTab {
  start(label: 'Start', icon: Icons.shield_rounded),
  nieuws(label: 'Nieuws', icon: Icons.newspaper_rounded),
  noodplan(label: 'Noodplan', icon: Icons.assignment_turned_in_rounded),
  ehbo(label: 'EHBO', icon: Icons.medical_services_rounded),
  overleven(label: 'Overleven', icon: Icons.forest_rounded),
  kaarten(label: 'Kaarten', icon: Icons.map_rounded),
  noodradio(label: 'Noodradio', icon: Icons.radio_rounded),
  kennisbank(label: 'Kennisbank', icon: Icons.menu_book_rounded);

  const IkRedMeTab({required this.label, required this.icon});

  final String label;
  final IconData icon;
}
