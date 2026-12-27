import 'package:material_ui/material_ui.dart';

/// De 5 hoofdcategorieën van PARAAT 1.0.
enum ParaatCategory {
  ehbo(
    id: 'ehbo',
    label: 'EHBO',
    subtitle: 'Directe medische hulp & stappenplannen',
    icon: Icons.medical_services_rounded,
    accentColor: Color(0xFFE53935),
  ),
  noodsituaties(
    id: 'noodsituaties',
    label: 'Noodsituaties',
    subtitle: 'Stroomuitval, brand, overstroming',
    icon: Icons.warning_amber_rounded,
    accentColor: Color(0xFFFB8C00),
  ),
  survival(
    id: 'survival',
    label: 'Survival',
    subtitle: 'Water, voedsel, warmte & onderdak',
    icon: Icons.forest_rounded,
    accentColor: Color(0xFF43A047),
  ),
  kaarten(
    id: 'kaarten',
    label: 'Kaarten',
    subtitle: 'Offline kaart van Nederland & GPS',
    icon: Icons.map_rounded,
    accentColor: Color(0xFF1E88E5),
  ),
  kennisbank(
    id: 'kennisbank',
    label: 'Kennisbank',
    subtitle: 'Handboeken, artikelen & video’s',
    icon: Icons.menu_book_rounded,
    accentColor: Color(0xFF00897B),
  );

  const ParaatCategory({
    required this.id,
    required this.label,
    required this.subtitle,
    required this.icon,
    required this.accentColor,
  });

  final String id;
  final String label;
  final String subtitle;
  final IconData icon;
  final Color accentColor;

  static ParaatCategory fromId(String id) {
    return ParaatCategory.values.firstWhere(
      (c) => c.id == id.toLowerCase(),
      orElse: () => ParaatCategory.kennisbank,
    );
  }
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
          json['pmtilesPath'] as String? ?? '04_Kaarten/nederland_offline.pmtiles',
      placesIndexPath: json['placesIndexPath'] as String? ??
          '04_Kaarten/plaatsen_nederland.json',
      centerLat: (json['centerLat'] as num?)?.toDouble() ?? 52.13,
      centerLng: (json['centerLng'] as num?)?.toDouble() ?? 5.29,
      defaultZoom: (json['defaultZoom'] as num?)?.toDouble() ?? 7.2,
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

  bool get isEmergencyPoi =>
      kind == 'ziekenhuis' ||
      kind == 'huisartsenpost' ||
      kind == 'politie' ||
      kind == 'brandweer' ||
      kind == 'aed' ||
      kind == 'apotheek' ||
      kind == 'drinkwater' ||
      kind == 'gemeentehuis';

  String get kindLabel => switch (kind) {
        'ziekenhuis' => 'Ziekenhuis',
        'huisartsenpost' => 'Huisartsenpost',
        'politie' => 'Politiebureau',
        'brandweer' => 'Brandweer',
        'aed' => 'AED',
        'apotheek' => 'Apotheek',
        'drinkwater' => 'Drinkwatertappunt',
        'gemeentehuis' => 'Gemeentehuis',
        'stad' => 'Stad',
        _ => 'Locatie',
      };

  IconData get kindIcon => switch (kind) {
        'ziekenhuis' => Icons.local_hospital_rounded,
        'huisartsenpost' => Icons.medical_services_rounded,
        'politie' => Icons.local_police_rounded,
        'brandweer' => Icons.local_fire_department_rounded,
        'aed' => Icons.monitor_heart_rounded,
        'apotheek' => Icons.local_pharmacy_rounded,
        'drinkwater' => Icons.water_drop_rounded,
        'gemeentehuis' => Icons.account_balance_rounded,
        'stad' => Icons.location_city_rounded,
        _ => Icons.place_rounded,
      };

  Color get kindColor => switch (kind) {
        'ziekenhuis' => const Color(0xFFD32F2F),
        'huisartsenpost' => const Color(0xFFC2185B),
        'politie' => const Color(0xFF1565C0),
        'brandweer' => const Color(0xFFE65100),
        'aed' => const Color(0xFF00897B),
        'apotheek' => const Color(0xFF2E7D32),
        'drinkwater' => const Color(0xFF0288D1),
        'gemeentehuis' => const Color(0xFF6D4C41),
        'stad' => const Color(0xFF37474F),
        _ => const Color(0xFF1E88E5),
      };

  int get mapPriority => switch (kind) {
        'ziekenhuis' => 0,
        'huisartsenpost' => 1,
        'politie' => 2,
        'brandweer' => 3,
        'gemeentehuis' => 4,
        'apotheek' => 5,
        'aed' => 6,
        'drinkwater' => 7,
        _ => 8,
      };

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
