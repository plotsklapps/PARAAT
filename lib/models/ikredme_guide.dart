import 'package:material_ui/material_ui.dart';

import '../constants/app_constants.dart';
import 'ikredme_category.dart';
import 'ikredme_handbook.dart';
import 'ikredme_place.dart';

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

class IkRedMeManifest {
  const IkRedMeManifest({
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
  final List<IkRedMeGuide> guides;
  final List<IkRedMeDocument> documents;
  final List<IkRedMeVideo> videos;
  final IkRedMeMapConfig mapConfig;

  factory IkRedMeManifest.fromJson(Map<String, dynamic> json) {
    return IkRedMeManifest(
      schemaVersion: (json['schemaVersion'] as num?)?.toInt() ?? 1,
      stickName: json['stickName'] as String? ?? 'IkRedMe Noodstick',
      contentVersion: json['contentVersion'] as String? ?? '1.0.0',
      createdDate: json['createdDate'] as String? ?? '',
      guides: (json['guides'] as List<dynamic>? ?? const [])
          .map((e) => IkRedMeGuide.fromJson(e as Map<String, dynamic>))
          .toList(),
      documents: (json['documents'] as List<dynamic>? ?? const [])
          .map((e) => IkRedMeDocument.fromJson(e as Map<String, dynamic>))
          .toList(),
      videos: (json['videos'] as List<dynamic>? ?? const [])
          .map((e) => IkRedMeVideo.fromJson(e as Map<String, dynamic>))
          .toList(),
      mapConfig: IkRedMeMapConfig.fromJson(
        json['map'] as Map<String, dynamic>? ?? const {},
      ),
    );
  }

  List<IkRedMeGuide> guidesForCategory(IkRedMeCategory category) {
    return guides.where((g) => g.category == category).toList();
  }

  IkRedMeGuide? guideById(String id) {
    for (final g in guides) {
      if (g.id == id) return g;
    }
    return null;
  }
}

class IkRedMeGuide {
  const IkRedMeGuide({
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
  final IkRedMeCategory category;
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

  factory IkRedMeGuide.fromJson(Map<String, dynamic> json) {
    return IkRedMeGuide(
      id: json['id'] as String,
      title: json['title'] as String,
      summary: json['summary'] as String? ?? '',
      category: IkRedMeCategory.fromId(json['category'] as String? ?? ''),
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

class IkRedMeDocument {
  const IkRedMeDocument({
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
  final IkRedMeCategory category;
  final String relativePath;
  final int pages;
  final List<String> tags;

  bool matchesQuery(String lowerQuery) =>
      _matchesMetadata(lowerQuery, title, summary, tags);

  factory IkRedMeDocument.fromJson(Map<String, dynamic> json) {
    return IkRedMeDocument(
      id: json['id'] as String,
      title: json['title'] as String,
      summary: json['summary'] as String? ?? '',
      category: IkRedMeCategory.fromId(json['category'] as String? ?? ''),
      relativePath: json['path'] as String,
      pages: (json['pages'] as num?)?.toInt() ?? 1,
      tags: (json['tags'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
    );
  }
}

class IkRedMeVideo {
  const IkRedMeVideo({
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
  final IkRedMeCategory category;
  final String relativePath;
  final String durationLabel;
  final List<String> tags;

  bool matchesQuery(String lowerQuery) =>
      _matchesMetadata(lowerQuery, title, summary, tags);

  factory IkRedMeVideo.fromJson(Map<String, dynamic> json) {
    return IkRedMeVideo(
      id: json['id'] as String,
      title: json['title'] as String,
      summary: json['summary'] as String? ?? '',
      category: IkRedMeCategory.fromId(json['category'] as String? ?? ''),
      relativePath: json['path'] as String,
      durationLabel: json['duration'] as String? ?? '',
      tags: (json['tags'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
    );
  }
}

class IkRedMeMapConfig {
  const IkRedMeMapConfig({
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

  factory IkRedMeMapConfig.fromJson(Map<String, dynamic> json) {
    return IkRedMeMapConfig(
      title: json['title'] as String? ?? 'Offline Kaart Nederland',
      pmtilesPath:
          json['pmtilesPath'] as String? ??
          '04_Kaarten/nederland_offline.pmtiles',
      placesIndexPath:
          json['placesIndexPath'] as String? ??
          '04_Kaarten/plaatsen_nederland.json',
      centerLat:
          (json['centerLat'] as num?)?.toDouble() ??
          IkRedMeConstants.defaultCenterLat,
      centerLng:
          (json['centerLng'] as num?)?.toDouble() ??
          IkRedMeConstants.defaultCenterLng,
      defaultZoom:
          (json['defaultZoom'] as num?)?.toDouble() ??
          IkRedMeConstants.defaultMapZoom,
      minZoom: (json['minZoom'] as num?)?.toDouble() ?? 6.0,
      maxZoom: (json['maxZoom'] as num?)?.toDouble() ?? 9.0,
    );
  }
}

enum SearchHitKind { handbookTopic, guide, document, video, place }

class IkRedMeSearchHit {
  const IkRedMeSearchHit({
    required this.kind,
    required this.title,
    required this.subtitle,
    required this.category,
    this.handbookTopic,
    this.guide,
    this.document,
    this.video,
    this.place,
  });

  final SearchHitKind kind;
  final String title;
  final String subtitle;
  final IkRedMeCategory category;
  final HandbookTopic? handbookTopic;
  final IkRedMeGuide? guide;
  final IkRedMeDocument? document;
  final IkRedMeVideo? video;
  final IkRedMePlace? place;

  IconData get icon {
    return switch (kind) {
      SearchHitKind.handbookTopic => handbookTopic?.urgency.icon ?? category.icon,
      SearchHitKind.guide => category.icon,
      SearchHitKind.document => Icons.picture_as_pdf_rounded,
      SearchHitKind.video => Icons.play_circle_fill_rounded,
      SearchHitKind.place => place?.kindIcon ?? Icons.place_rounded,
    };
  }
}
