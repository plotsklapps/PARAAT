import 'package:material_ui/material_ui.dart';

/// Centrale app-constanten zodat versie-, URL- en assetpaden maar op één plek staan.
abstract final class ParaatConstants {
  static const String packageName = 'dev.plotsklapps.paraat';

  static const String userAgent =
      'PARAAT-Nederland/1.3 (dev.plotsklapps.paraat; offline emergency app)';

  static const String defaultMapManifestUrl =
      'https://github.com/plotsklapps/PARAAT/releases/latest/download/maps_manifest.json';

  static const String pdokBrtTileUrl =
      'https://service.pdok.nl/brt/achtergrondkaart/wmts/v2_0/standaard/EPSG:3857/{z}/{x}/{y}.png';

  static const String pdokCopyrightUrl = 'https://www.pdok.nl';
  static const String osmCopyrightUrl =
      'https://www.openstreetmap.org/copyright';

  static const String demoAssetPrefix = 'assets/demo_stick/';

  static const double defaultCenterLat = 52.13;
  static const double defaultCenterLng = 5.29;
  static const double defaultMapZoom = 7.2;
}

/// Hoofdtabbladen in de navigatiebalk / NavigationRail.
enum ParaatTab {
  start(label: 'Start', icon: Icons.shield_rounded),
  noodplan(label: 'Noodplan', icon: Icons.assignment_turned_in_rounded),
  ehbo(label: 'EHBO', icon: Icons.medical_services_rounded),
  nood(label: 'Nood', icon: Icons.warning_amber_rounded),
  kaarten(label: 'Kaarten', icon: Icons.map_rounded),
  kennis(label: 'Kennis', icon: Icons.menu_book_rounded);

  const ParaatTab({required this.label, required this.icon});

  final String label;
  final IconData icon;
}
