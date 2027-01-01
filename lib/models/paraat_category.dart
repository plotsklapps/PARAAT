import 'package:material_ui/material_ui.dart';

/// De 5 hoofdcategorieën van IkRedMe 1.0.
enum ParaatCategory {
  ehbo(
    id: 'ehbo',
    label: 'EHBO',
    subtitle: 'Directe medische hulp & stappenplannen',
    icon: Icons.medical_services_rounded,
  ),
  noodsituaties(
    id: 'noodsituaties',
    label: 'Noodsituaties',
    subtitle: 'Stroomuitval, brand, overstroming',
    icon: Icons.warning_amber_rounded,
  ),
  survival(
    id: 'survival',
    label: 'Survival',
    subtitle: 'Water, voedsel, warmte & onderdak',
    icon: Icons.forest_rounded,
  ),
  kaarten(
    id: 'kaarten',
    label: 'Kaarten',
    subtitle: 'Offline kaart van Nederland & GPS',
    icon: Icons.map_rounded,
  ),
  kennisbank(
    id: 'kennisbank',
    label: 'Kennisbank',
    subtitle: 'Handboeken, artikelen & video’s',
    icon: Icons.menu_book_rounded,
  );

  const ParaatCategory({
    required this.id,
    required this.label,
    required this.subtitle,
    required this.icon,
  });

  final String id;
  final String label;
  final String subtitle;
  final IconData icon;

  /// Thema-gekoppelde accentkleur uit het actieve [ColorScheme] (`flexscheme.dart`).
  Color colorFor(ColorScheme scheme) {
    return switch (this) {
      ParaatCategory.ehbo => scheme.error,
      ParaatCategory.noodsituaties => scheme.secondary,
      ParaatCategory.survival => scheme.tertiary,
      ParaatCategory.kaarten => scheme.primary,
      ParaatCategory.kennisbank => scheme.primary,
    };
  }

  static ParaatCategory fromId(String id) {
    return ParaatCategory.values.firstWhere(
      (c) => c.id == id.toLowerCase(),
      orElse: () => ParaatCategory.kennisbank,
    );
  }
}
