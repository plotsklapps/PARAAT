import 'package:material_ui/material_ui.dart';

/// Centrale definitie van alle 8 Nederlandse noodlocatie-categorieën op de kaart.
enum EmergencyPoiKind {
  ziekenhuis(
    id: 'ziekenhuis',
    label: 'Ziekenhuis',
    filterLabel: 'Ziekenhuizen',
    legendLabel: 'Ziekenhuizen & Spoedeisende Hulp',
    icon: Icons.local_hospital_rounded,
    mapPriority: 0,
    minOverviewZoom: 0.0,
  ),
  huisartsenpost(
    id: 'huisartsenpost',
    label: 'Huisartsenpost',
    filterLabel: 'Huisartsenpost',
    legendLabel: 'Huisartsenposten (HAP / Spoedpost)',
    icon: Icons.medical_services_rounded,
    mapPriority: 1,
    minOverviewZoom: 0.0,
  ),
  politie(
    id: 'politie',
    label: 'Politiebureau',
    filterLabel: 'Politie',
    legendLabel: 'Politiebureaus',
    icon: Icons.local_police_rounded,
    mapPriority: 2,
    minOverviewZoom: 9.0,
  ),
  brandweer(
    id: 'brandweer',
    label: 'Brandweer',
    filterLabel: 'Brandweer',
    legendLabel: 'Brandweerkazernes',
    icon: Icons.local_fire_department_rounded,
    mapPriority: 3,
    minOverviewZoom: 9.0,
  ),
  aed(
    id: 'aed',
    label: 'AED',
    filterLabel: 'AED',
    legendLabel: 'Openbare AED’s (zichtbaar bij inzoomen)',
    icon: Icons.monitor_heart_rounded,
    mapPriority: 6,
    minOverviewZoom: 11.5,
  ),
  apotheek(
    id: 'apotheek',
    label: 'Apotheek',
    filterLabel: 'Apotheken',
    legendLabel: 'Apotheken (zichtbaar bij inzoomen)',
    icon: Icons.local_pharmacy_rounded,
    mapPriority: 5,
    minOverviewZoom: 11.5,
  ),
  drinkwater(
    id: 'drinkwater',
    label: 'Drinkwatertappunt',
    filterLabel: 'Drinkwater',
    legendLabel: 'Openbare drinkwatertappunten (zichtbaar bij inzoomen)',
    icon: Icons.water_drop_rounded,
    mapPriority: 7,
    minOverviewZoom: 11.5,
  ),
  gemeentehuis(
    id: 'gemeentehuis',
    label: 'Gemeentehuis',
    filterLabel: 'Gemeentehuis',
    legendLabel: 'Gemeentehuizen (nood-/informatiepunt)',
    icon: Icons.account_balance_rounded,
    mapPriority: 4,
    minOverviewZoom: 9.0,
  );

  const EmergencyPoiKind({
    required this.id,
    required this.label,
    required this.filterLabel,
    required this.legendLabel,
    required this.icon,
    required this.mapPriority,
    required this.minOverviewZoom,
  });

  final String id;
  final String label;
  final String filterLabel;
  final String legendLabel;
  final IconData icon;
  final int mapPriority;
  final double minOverviewZoom;

  /// Thema-gekoppelde marker-/filterkleur uit het actieve [ColorScheme].
  Color colorFor(ColorScheme scheme) {
    return switch (this) {
      EmergencyPoiKind.ziekenhuis => scheme.error,
      EmergencyPoiKind.huisartsenpost => scheme.error,
      EmergencyPoiKind.politie => scheme.primary,
      EmergencyPoiKind.brandweer => scheme.secondary,
      EmergencyPoiKind.aed => scheme.tertiary,
      EmergencyPoiKind.apotheek => scheme.tertiary,
      EmergencyPoiKind.drinkwater => scheme.primary,
      EmergencyPoiKind.gemeentehuis => scheme.onSurfaceVariant,
    };
  }

  static final Map<String, EmergencyPoiKind> _byId = {
    for (final kind in values) kind.id: kind,
  };

  static EmergencyPoiKind? tryFromId(String id) => _byId[id];
}

class IkRedMePlace {
  const IkRedMePlace({
    required this.name,
    required this.region,
    required this.country,
    required this.kind,
    required this.lat,
    required this.lng,
    this.address,
    this.phone,
    this.notes,
  });

  final String name;
  final String region;
  final String country;
  final String kind;
  final double lat;
  final double lng;
  final String? address;
  final String? phone;
  final String? notes;

  EmergencyPoiKind? get emergencyKind => EmergencyPoiKind.tryFromId(kind);

  bool get isEmergencyPoi => emergencyKind != null;

  String get kindLabel =>
      emergencyKind?.label ?? (kind == 'stad' ? 'Stad' : 'Locatie');

  IconData get kindIcon =>
      emergencyKind?.icon ??
      (kind == 'stad' ? Icons.location_city_rounded : Icons.place_rounded);

  Color kindColorFor(ColorScheme scheme) =>
      emergencyKind?.colorFor(scheme) ??
      (kind == 'stad' ? scheme.onSurfaceVariant : scheme.primary);

  int get mapPriority => emergencyKind?.mapPriority ?? 8;

  bool matchesQuery(String lowerQuery) {
    return name.toLowerCase().contains(lowerQuery) ||
        region.toLowerCase().contains(lowerQuery) ||
        kindLabel.toLowerCase().contains(lowerQuery) ||
        (address?.toLowerCase().contains(lowerQuery) ?? false);
  }

  factory IkRedMePlace.fromJson(Map<String, dynamic> json) {
    return IkRedMePlace(
      name: json['name'] as String,
      region: json['region'] as String? ?? '',
      country: json['country'] as String? ?? '',
      kind: json['kind'] as String? ?? 'plaats',
      lat: (json['lat'] as num).toDouble(),
      lng: (json['lng'] as num).toDouble(),
      address: json['address'] as String?,
      phone: json['phone'] as String?,
      notes: json['notes'] as String?,
    );
  }

  String get subtitle {
    if (address != null && address!.isNotEmpty) {
      return '$kindLabel • $address';
    }
    if (notes != null && notes!.isNotEmpty) {
      return '$kindLabel • $notes';
    }
    final loc = [region, country].where((part) => part.isNotEmpty).join(', ');
    return isEmergencyPoi ? '$kindLabel • $loc' : loc;
  }
}
