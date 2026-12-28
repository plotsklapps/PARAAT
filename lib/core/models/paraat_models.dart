import 'package:material_ui/material_ui.dart';

import '../constants/app_constants.dart';

/// De 5 hoofdcategorieën van PARAAT 1.0.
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

class ParaatManifest {
  const ParaatManifest({
    required this.schemaVersion,
    required this.stickName,
    required this.contentVersion,
    required this.createdDate,
    required this.guides,
    required this.documents,
    required this.videos,
    required this.mapConfig,
  });

  final int schemaVersion;
  final String stickName;
  final String contentVersion;
  final String createdDate;
  final List<ParaatGuide> guides;
  final List<ParaatDocument> documents;
  final List<ParaatVideo> videos;
  final ParaatMapConfig mapConfig;

  factory ParaatManifest.fromJson(Map<String, dynamic> json) {
    return ParaatManifest(
      schemaVersion: (json['schemaVersion'] as num?)?.toInt() ?? 1,
      stickName: json['stickName'] as String? ?? 'PARAAT Noodstick',
      contentVersion: json['contentVersion'] as String? ?? '1.0.0',
      createdDate: json['createdDate'] as String? ?? '',
      guides: (json['guides'] as List<dynamic>? ?? const [])
          .map((e) => ParaatGuide.fromJson(e as Map<String, dynamic>))
          .toList(),
      documents: (json['documents'] as List<dynamic>? ?? const [])
          .map((e) => ParaatDocument.fromJson(e as Map<String, dynamic>))
          .toList(),
      videos: (json['videos'] as List<dynamic>? ?? const [])
          .map((e) => ParaatVideo.fromJson(e as Map<String, dynamic>))
          .toList(),
      mapConfig: ParaatMapConfig.fromJson(
        json['map'] as Map<String, dynamic>? ?? const {},
      ),
    );
  }

  List<ParaatGuide> guidesForCategory(ParaatCategory category) {
    return guides.where((g) => g.category == category).toList();
  }

  ParaatGuide? guideById(String id) {
    for (final g in guides) {
      if (g.id == id) return g;
    }
    return null;
  }
}

bool _matchesMetadata(
  String lowerQuery,
  String title,
  String summary,
  List<String> tags,
) {
  return title.toLowerCase().contains(lowerQuery) ||
      summary.toLowerCase().contains(lowerQuery) ||
      tags.any((t) => t.toLowerCase().contains(lowerQuery));
}

class ParaatGuide {
  const ParaatGuide({
    required this.id,
    required this.title,
    required this.summary,
    required this.category,
    required this.relativePath,
    required this.tags,
    required this.urgent,
    required this.readMinutes,
    this.sourceName,
    this.sourceUrl,
  });

  final String id;
  final String title;
  final String summary;
  final ParaatCategory category;
  final String relativePath;
  final List<String> tags;
  final bool urgent;
  final int readMinutes;
  final String? sourceName;
  final String? sourceUrl;

  bool matchesQuery(String lowerQuery, {String cachedBody = ''}) {
    return _matchesMetadata(lowerQuery, title, summary, tags) ||
        cachedBody.toLowerCase().contains(lowerQuery);
  }

  factory ParaatGuide.fromJson(Map<String, dynamic> json) {
    return ParaatGuide(
      id: json['id'] as String,
      title: json['title'] as String,
      summary: json['summary'] as String? ?? '',
      category: ParaatCategory.fromId(json['category'] as String? ?? ''),
      relativePath: json['path'] as String,
      tags: (json['tags'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      urgent: json['urgent'] as bool? ?? false,
      readMinutes: (json['readMinutes'] as num?)?.toInt() ?? 3,
      sourceName: json['sourceName'] as String?,
      sourceUrl: json['sourceUrl'] as String?,
    );
  }
}

class ParaatDocument {
  const ParaatDocument({
    required this.id,
    required this.title,
    required this.summary,
    required this.category,
    required this.relativePath,
    required this.pages,
    required this.tags,
  });

  final String id;
  final String title;
  final String summary;
  final ParaatCategory category;
  final String relativePath;
  final int pages;
  final List<String> tags;

  bool matchesQuery(String lowerQuery) =>
      _matchesMetadata(lowerQuery, title, summary, tags);

  factory ParaatDocument.fromJson(Map<String, dynamic> json) {
    return ParaatDocument(
      id: json['id'] as String,
      title: json['title'] as String,
      summary: json['summary'] as String? ?? '',
      category: ParaatCategory.fromId(json['category'] as String? ?? ''),
      relativePath: json['path'] as String,
      pages: (json['pages'] as num?)?.toInt() ?? 1,
      tags: (json['tags'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
    );
  }
}

class ParaatVideo {
  const ParaatVideo({
    required this.id,
    required this.title,
    required this.summary,
    required this.category,
    required this.relativePath,
    required this.durationLabel,
    required this.tags,
  });

  final String id;
  final String title;
  final String summary;
  final ParaatCategory category;
  final String relativePath;
  final String durationLabel;
  final List<String> tags;

  bool matchesQuery(String lowerQuery) =>
      _matchesMetadata(lowerQuery, title, summary, tags);

  factory ParaatVideo.fromJson(Map<String, dynamic> json) {
    return ParaatVideo(
      id: json['id'] as String,
      title: json['title'] as String,
      summary: json['summary'] as String? ?? '',
      category: ParaatCategory.fromId(json['category'] as String? ?? ''),
      relativePath: json['path'] as String,
      durationLabel: json['duration'] as String? ?? '',
      tags: (json['tags'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
    );
  }
}

class ParaatMapConfig {
  const ParaatMapConfig({
    required this.title,
    required this.pmtilesPath,
    required this.placesIndexPath,
    required this.centerLat,
    required this.centerLng,
    required this.defaultZoom,
    required this.minZoom,
    required this.maxZoom,
  });

  final String title;
  final String pmtilesPath;
  final String placesIndexPath;
  final double centerLat;
  final double centerLng;
  final double defaultZoom;
  final double minZoom;
  final double maxZoom;

  factory ParaatMapConfig.fromJson(Map<String, dynamic> json) {
    return ParaatMapConfig(
      title: json['title'] as String? ?? 'Offline Kaart Nederland',
      pmtilesPath:
          json['pmtilesPath'] as String? ??
          '04_Kaarten/nederland_offline.pmtiles',
      placesIndexPath:
          json['placesIndexPath'] as String? ??
          '04_Kaarten/plaatsen_nederland.json',
      centerLat:
          (json['centerLat'] as num?)?.toDouble() ??
          ParaatConstants.defaultCenterLat,
      centerLng:
          (json['centerLng'] as num?)?.toDouble() ??
          ParaatConstants.defaultCenterLng,
      defaultZoom:
          (json['defaultZoom'] as num?)?.toDouble() ??
          ParaatConstants.defaultMapZoom,
      minZoom: (json['minZoom'] as num?)?.toDouble() ?? 6.0,
      maxZoom: (json['maxZoom'] as num?)?.toDouble() ?? 9.0,
    );
  }
}

class ParaatPlace {
  const ParaatPlace({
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

  factory ParaatPlace.fromJson(Map<String, dynamic> json) {
    return ParaatPlace(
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

enum SearchHitKind { guide, document, video, place }

class ParaatSearchHit {
  const ParaatSearchHit({
    required this.kind,
    required this.title,
    required this.subtitle,
    required this.category,
    this.guide,
    this.document,
    this.video,
    this.place,
  });

  final SearchHitKind kind;
  final String title;
  final String subtitle;
  final ParaatCategory category;
  final ParaatGuide? guide;
  final ParaatDocument? document;
  final ParaatVideo? video;
  final ParaatPlace? place;
}
