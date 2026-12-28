import 'dart:convert';
import 'dart:math' as math;

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:xml/xml.dart';

enum KnmiAlertLevel {
  green(label: 'Code Groen', severityRank: 0),
  yellow(label: 'Code Geel', severityRank: 1),
  orange(label: 'Code Oranje', severityRank: 2),
  red(label: 'Code Rood', severityRank: 3);

  const KnmiAlertLevel({required this.label, required this.severityRank});

  final String label;
  final int severityRank;

  static KnmiAlertLevel fromName(String? value) {
    return KnmiAlertLevel.values.firstWhere(
      (e) => e.name == value,
      orElse: () => KnmiAlertLevel.green,
    );
  }
}

class KnmiWeatherAlert {
  const KnmiWeatherAlert({
    required this.title,
    required this.summary,
    required this.area,
    required this.level,
    this.validFrom,
    this.validUntil,
    this.link,
  });

  final String title;
  final String summary;
  final String area;
  final KnmiAlertLevel level;
  final String? validFrom;
  final String? validUntil;
  final String? link;

  Map<String, dynamic> toJson() => {
    'title': title,
    'summary': summary,
    'area': area,
    'level': level.name,
    'validFrom': validFrom,
    'validUntil': validUntil,
    'link': link,
  };

  factory KnmiWeatherAlert.fromJson(Map<String, dynamic> json) {
    return KnmiWeatherAlert(
      title: json['title'] as String? ?? 'KNMI-melding',
      summary: json['summary'] as String? ?? '',
      area: json['area'] as String? ?? 'Nederland',
      level: KnmiAlertLevel.fromName(json['level'] as String?),
      validFrom: json['validFrom'] as String?,
      validUntil: json['validUntil'] as String?,
      link: json['link'] as String?,
    );
  }
}

class GovNewsItem {
  const GovNewsItem({
    required this.title,
    required this.summary,
    required this.publishedAt,
    required this.url,
    required this.sourceLabel,
  });

  final String title;
  final String summary;
  final String publishedAt;
  final String url;
  final String sourceLabel;

  Map<String, dynamic> toJson() => {
    'title': title,
    'summary': summary,
    'publishedAt': publishedAt,
    'url': url,
    'sourceLabel': sourceLabel,
  };

  factory GovNewsItem.fromJson(Map<String, dynamic> json) {
    return GovNewsItem(
      title: json['title'] as String? ?? '',
      summary: json['summary'] as String? ?? '',
      publishedAt: json['publishedAt'] as String? ?? '',
      url: json['url'] as String? ?? 'https://nos.nl',
      sourceLabel: json['sourceLabel'] as String? ?? 'NOS Binnenland',
    );
  }
}

class NlAlertItem {
  const NlAlertItem({
    required this.id,
    required this.message,
    required this.type,
    this.startAtIso,
    this.stopAtIso,
    this.polygon = const [],
  });

  final String id;
  final String message;
  final String type;
  final String? startAtIso;
  final String? stopAtIso;
  final List<LatLng> polygon;

  DateTime? get startAt =>
      startAtIso == null ? null : DateTime.tryParse(startAtIso!);

  DateTime? get stopAt =>
      stopAtIso == null ? null : DateTime.tryParse(stopAtIso!);

  /// Retourneert het Nederlandse gedeelte van het NL-Alert bericht (vóór `***`).
  String get dutchMessage {
    final idx = message.indexOf('***');
    final raw = idx > 0 ? message.substring(0, idx) : message;
    return raw.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  bool get isTestMessage {
    final lower = message.toLowerCase();
    return type.toLowerCase() == 'test' ||
        lower.contains('controlebericht') ||
        lower.contains('testbericht');
  }

  /// Geeft aan of het NL-Alert op [now] actief is.
  bool isActiveAt(DateTime now) {
    final start = startAt?.toUtc();
    final stop = stopAt?.toUtc();
    final utcNow = now.toUtc();
    if (start == null) return false;
    if (utcNow.isBefore(start.subtract(const Duration(minutes: 2)))) {
      return false;
    }
    if (stop != null) {
      return utcNow.isBefore(stop);
    }
    return utcNow.difference(start) < const Duration(hours: 6);
  }

  LatLng? get centerPoint {
    if (polygon.isEmpty) return null;
    var sumLat = 0.0;
    var sumLng = 0.0;
    for (final p in polygon) {
      sumLat += p.latitude;
      sumLng += p.longitude;
    }
    return LatLng(sumLat / polygon.length, sumLng / polygon.length);
  }

  /// Controleert of een GPS-positie binnen of dichtbij (standaard 25 km) het
  /// NL-Alert gevarengebied valt.
  bool isNearPoint(double lat, double lng, {double radiusKm = 25}) {
    if (polygon.isEmpty) return false;
    final cosLat = math.cos(lat * math.pi / 180.0);
    for (final p in polygon) {
      final dLatKm = (p.latitude - lat) * 111.32;
      final dLngKm = (p.longitude - lng) * 111.32 * cosLat;
      if (dLatKm * dLatKm + dLngKm * dLngKm <= radiusKm * radiusKm) {
        return true;
      }
    }
    return false;
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'message': message,
    'type': type,
    'startAtIso': startAtIso,
    'stopAtIso': stopAtIso,
    'polygon': [
      for (final p in polygon) [p.latitude, p.longitude],
    ],
  };

  factory NlAlertItem.fromJson(Map<String, dynamic> json) {
    final rawPoly = json['polygon'] as List<dynamic>? ?? const [];
    final poly = <LatLng>[];
    for (final pt in rawPoly) {
      if (pt is List && pt.length >= 2) {
        final lat = (pt[0] as num?)?.toDouble();
        final lng = (pt[1] as num?)?.toDouble();
        if (lat != null && lng != null) {
          poly.add(LatLng(lat, lng));
        }
      }
    }
    return NlAlertItem(
      id: json['id'] as String? ?? '',
      message: json['message'] as String? ?? '',
      type: json['type'] as String? ?? 'alert',
      startAtIso: json['startAtIso'] as String?,
      stopAtIso: json['stopAtIso'] as String?,
      polygon: poly,
    );
  }
}

class LiveGovSnapshot {
  const LiveGovSnapshot({
    this.knmiAlerts = const [],
    this.nlAlerts = const [],
    this.govNews = const [],
    this.lastSyncedIso,
    this.knmiSourceName = 'KNMI (via Meteoalarm NL)',
  });

  final List<KnmiWeatherAlert> knmiAlerts;
  final List<NlAlertItem> nlAlerts;
  final List<GovNewsItem> govNews;
  final String? lastSyncedIso;
  final String knmiSourceName;

  DateTime? get lastSyncedAt =>
      lastSyncedIso == null ? null : DateTime.tryParse(lastSyncedIso!);

  List<NlAlertItem> activeNlAlertsAt(DateTime now) =>
      nlAlerts.where((a) => a.isActiveAt(now)).toList(growable: false);

  KnmiAlertLevel get highestLevel {
    var highest = KnmiAlertLevel.green;
    for (final a in knmiAlerts) {
      if (a.level.severityRank > highest.severityRank) {
        highest = a.level;
      }
    }
    return highest;
  }

  Map<String, dynamic> toJson() => {
    'knmiAlerts': knmiAlerts.map((e) => e.toJson()).toList(),
    'nlAlerts': nlAlerts.map((e) => e.toJson()).toList(),
    'govNews': govNews.map((e) => e.toJson()).toList(),
    'lastSyncedIso': lastSyncedIso,
    'knmiSourceName': knmiSourceName,
  };

  factory LiveGovSnapshot.fromJson(Map<String, dynamic> json) {
    return LiveGovSnapshot(
      knmiAlerts: (json['knmiAlerts'] as List<dynamic>? ?? const [])
          .map((e) => KnmiWeatherAlert.fromJson(e as Map<String, dynamic>))
          .toList(),
      nlAlerts: (json['nlAlerts'] as List<dynamic>? ?? const [])
          .map((e) => NlAlertItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      govNews: (json['govNews'] as List<dynamic>? ?? const [])
          .map((e) => GovNewsItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      lastSyncedIso: json['lastSyncedIso'] as String?,
      knmiSourceName:
          json['knmiSourceName'] as String? ?? 'KNMI (via Meteoalarm NL)',
    );
  }
}

class LiveFetchOutcome {
  const LiveFetchOutcome({
    required this.isOnline,
    required this.snapshot,
    this.note,
  });

  final bool isOnline;
  final LiveGovSnapshot snapshot;
  final String? note;
}

/// Haalt live openbare Nederlandse weerwaarschuwingen (KNMI via Meteoalarm NL)
/// en actueel Nederlands binnenlands nieuws (NOS Publieke Omroep RSS) op zonder API-key.
class LiveGovService {
  LiveGovService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static const String meteoalarmNlUrl =
      'https://feeds.meteoalarm.org/feeds/meteoalarm-legacy-atom-netherlands';
  static const String nosBinnenlandRssUrl =
      'https://feeds.nos.nl/nosnieuwsbinnenland';
  static const String nlAlertFeedUrl =
      'https://api.public-warning.app/api/v1/providers/nl-alert/alerts';

  static const Duration _timeout = Duration(seconds: 10);
  static const Map<String, String> _headers = {
    'User-Agent': 'PARAAT-Nederland/1.2',
    'Accept':
        'application/atom+xml, application/rss+xml, application/xml, text/xml',
  };
  static const Map<String, String> _jsonHeaders = {
    'User-Agent': 'PARAAT-Nederland/1.2',
    'Accept': 'application/json',
  };

  Future<LiveFetchOutcome> fetchLatest({
    required LiveGovSnapshot fallback,
  }) async {
    var anySuccess = false;
    var alerts = fallback.knmiAlerts;
    var nlAlerts = fallback.nlAlerts;
    var knmiSource = fallback.knmiSourceName;
    var news = fallback.govNews;

    await Future.wait([
      // 1. Live KNMI weerwaarschuwingen via Meteoalarm NL Atom-feed
      () async {
        try {
          final resp = await _client
              .get(Uri.parse(meteoalarmNlUrl), headers: _headers)
              .timeout(_timeout);
          if (resp.statusCode == 200 && resp.bodyBytes.isNotEmpty) {
            alerts = parseMeteoalarmAtom(utf8.decode(resp.bodyBytes));
            knmiSource = 'KNMI (via Meteoalarm NL)';
            anySuccess = true;
          }
        } catch (_) {
          // Offline of tijdelijk onbereikbaar.
        }
      }(),

      // 2. Live NL-Alert noodmeldingen (actueel.nl-alert.nl publieke JSON-feed)
      () async {
        try {
          final nlResp = await _client
              .get(Uri.parse(nlAlertFeedUrl), headers: _jsonHeaders)
              .timeout(_timeout);
          if (nlResp.statusCode == 200 && nlResp.bodyBytes.isNotEmpty) {
            nlAlerts = parseNlAlertsJson(utf8.decode(nlResp.bodyBytes));
            anySuccess = true;
          }
        } catch (_) {
          // Fouttolerant: app blijft volledig werken op KNMI + offline data.
        }
      }(),

      // 3. Live Nederlands binnenlands nieuws (NOS / Publieke Omroep RSS)
      () async {
        try {
          final rssResp = await _client
              .get(Uri.parse(nosBinnenlandRssUrl), headers: _headers)
              .timeout(_timeout);
          if (rssResp.statusCode == 200 && rssResp.bodyBytes.isNotEmpty) {
            news = parseNosRss(utf8.decode(rssResp.bodyBytes));
            anySuccess = true;
          }
        } catch (_) {
          // Houd gecachete berichten bij offline status.
        }
      }(),
    ]);

    if (!anySuccess) {
      return LiveFetchOutcome(
        isOnline: false,
        snapshot: fallback,
        note: 'Geen internetverbinding — opgeslagen offline gegevens actief.',
      );
    }

    return LiveFetchOutcome(
      isOnline: true,
      snapshot: LiveGovSnapshot(
        knmiAlerts: alerts,
        nlAlerts: nlAlerts,
        govNews: news,
        lastSyncedIso: DateTime.now().toIso8601String(),
        knmiSourceName: knmiSource,
      ),
    );
  }

  /// Parset de publieke NL-Alert JSON-feed (`api.public-warning.app`).
  static List<NlAlertItem> parseNlAlertsJson(String rawJson) {
    final decoded = jsonDecode(rawJson);
    final list = decoded is Map<String, dynamic>
        ? (decoded['data'] as List<dynamic>? ?? const [])
        : (decoded is List<dynamic> ? decoded : const []);

    final items = <NlAlertItem>[];
    for (final entry in list) {
      if (entry is! Map<String, dynamic>) continue;
      final message = (entry['message'] as String? ?? '').trim();
      if (message.isEmpty) continue;
      final id =
          (entry['id'] as String?) ??
          '${entry['start_at']}_${message.hashCode}';
      final type = (entry['type'] as String? ?? 'alert').trim();
      final startAt = entry['start_at'] as String?;
      final stopAt = entry['stop_at'] as String?;
      final polygon = _parseNlAlertPolygon(entry['area']);
      items.add(
        NlAlertItem(
          id: id,
          message: message,
          type: type,
          startAtIso: startAt,
          stopAtIso: stopAt,
          polygon: polygon,
        ),
      );
    }
    return items.take(20).toList(growable: false);
  }

  static List<LatLng> _parseNlAlertPolygon(Object? rawArea) {
    final candidates = <String>[];
    if (rawArea is List) {
      for (final item in rawArea) {
        if (item is String && item.trim().isNotEmpty) {
          candidates.add(item);
        }
      }
    } else if (rawArea is String && rawArea.trim().isNotEmpty) {
      candidates.add(rawArea);
    }
    if (candidates.isEmpty) return const [];

    final points = <LatLng>[];
    for (final token in candidates.first.trim().split(RegExp(r'\s+'))) {
      final parts = token.split(',');
      if (parts.length < 2) continue;
      final lat = double.tryParse(parts[0]);
      final lng = double.tryParse(parts[1]);
      if (lat != null &&
          lng != null &&
          lat >= 49.0 &&
          lat <= 55.0 &&
          lng >= 2.0 &&
          lng <= 8.5) {
        points.add(LatLng(lat, lng));
      }
    }
    return points;
  }

  /// Parset de officiële Meteoalarm/KNMI Atom XML feed voor Nederland.
  static List<KnmiWeatherAlert> parseMeteoalarmAtom(String xmlString) {
    final doc = XmlDocument.parse(xmlString);
    final entries = doc.findAllElements('entry');
    final alerts = <KnmiWeatherAlert>[];
    final seenKeys = <String>{};

    for (final entry in entries) {
      String textOf(String localName) {
        for (final node in entry.childElements) {
          if (node.name.local == localName) {
            return node.innerText.trim();
          }
        }
        return '';
      }

      final rawEvent = textOf('event');
      final rawTitle = textOf('title');
      final rawArea = textOf('areaDesc').isNotEmpty
          ? textOf('areaDesc')
          : 'Nederland';
      final severity = textOf('severity');
      final awareness = textOf('awareness_level');
      final summaryRaw = textOf('summary');
      final onset = textOf('onset');
      final expires = textOf('expires');

      // Sla verlopen waarschuwingen over als expires in het verleden ligt.
      final expiresDt = DateTime.tryParse(expires);
      if (expiresDt != null &&
          expiresDt.isBefore(
            DateTime.now().toUtc().subtract(const Duration(minutes: 5)),
          )) {
        continue;
      }

      String? link;
      for (final node in entry.childElements) {
        if (node.name.local == 'link') {
          final href = node.getAttribute('href');
          if (href != null && href.isNotEmpty && !href.endsWith('.cap')) {
            link = href;
            break;
          }
        }
      }

      final level = _detectAlertLevel(
        '$awareness $severity $rawEvent $rawTitle $summaryRaw',
      );
      if (rawEvent.isEmpty && rawTitle.isEmpty && summaryRaw.isEmpty) continue;
      if (level == KnmiAlertLevel.green &&
          rawTitle.toLowerCase().contains('geen waarschuwing')) {
        continue;
      }

      final areaNl = _translateAreaToDutch(rawArea);
      final titleNl = _translateEventToDutch(
        rawEvent.isNotEmpty ? rawEvent : rawTitle,
        level,
      );

      final dedupKey = '${level.name}|$titleNl|$areaNl';
      if (!seenKeys.add(dedupKey)) continue;

      final cleanedSummary = _cleanHtml(summaryRaw);
      final validityText = _formatValidityDutch(expiresDt);
      final summary = cleanedSummary.isNotEmpty
          ? cleanedSummary
          : '${level.label} voor $areaNl${validityText.isNotEmpty ? ' • $validityText' : ''}';

      alerts.add(
        KnmiWeatherAlert(
          title: titleNl,
          summary: summary,
          area: areaNl,
          level: level,
          validFrom: onset.isEmpty ? null : onset,
          validUntil: expires.isEmpty ? null : expires,
          link: link ?? 'https://www.knmi.nl/nederland-nu/weer/waarschuwingen',
        ),
      );
    }

    alerts.sort((a, b) => b.level.severityRank.compareTo(a.level.severityRank));
    return alerts;
  }

  /// Parset de officiële NOS Binnenland RSS XML feed (`feeds.nos.nl/nosnieuwsbinnenland`).
  static List<GovNewsItem> parseNosRss(String xmlString) {
    final doc = XmlDocument.parse(xmlString);
    final items = doc.findAllElements('item');
    final results = <GovNewsItem>[];

    for (final item in items) {
      final title = _cleanHtml(item.getElement('title')?.innerText ?? '');
      if (title.isEmpty) continue;
      final desc = _cleanHtml(item.getElement('description')?.innerText ?? '');
      final link = (item.getElement('link')?.innerText ?? 'https://nos.nl')
          .trim();
      final pubDate = (item.getElement('pubDate')?.innerText ?? '').trim();

      results.add(
        GovNewsItem(
          title: title,
          summary: desc,
          publishedAt: pubDate,
          url: link,
          sourceLabel: 'NOS Binnenland (Publieke Omroep)',
        ),
      );
      if (results.length >= 25) break;
    }
    return results;
  }

  static String _translateAreaToDutch(String rawArea) {
    const map = <String, String>{
      'Flushing': 'Vlissingen',
      'Hook of Holland': 'Hoek van Holland',
      'The Netherlands': 'Nederland',
      'North Holland': 'Noord-Holland',
      'South Holland': 'Zuid-Holland',
      'North Brabant': 'Noord-Brabant',
      'Wadden Sea': 'Waddenzee',
      'Wadden Islands': 'Waddeneilanden',
    };
    return map[rawArea.trim()] ?? rawArea.trim();
  }

  static String _translateEventToDutch(String rawEvent, KnmiAlertLevel level) {
    final lower = rawEvent.toLowerCase();
    if (lower.contains('wind')) {
      return switch (level) {
        KnmiAlertLevel.red => 'Zeer zware storm (Weeralarm)',
        KnmiAlertLevel.orange => 'Zware windstoten / storm',
        _ => 'Krachtige wind / windstoten',
      };
    }
    if (lower.contains('thunderstorm') || lower.contains('onweer')) {
      return 'Onweersbuien';
    }
    if (lower.contains('snow') ||
        lower.contains('ice') ||
        lower.contains('glad')) {
      return 'Gladheid / sneeuw';
    }
    if (lower.contains('rain') || lower.contains('regen')) {
      return 'Zware regenval';
    }
    if (lower.contains('fog') || lower.contains('mist')) {
      return 'Dichte mist';
    }
    if (lower.contains('high-temperature') ||
        lower.contains('heat') ||
        lower.contains('hitte')) {
      return 'Extreme hitte';
    }
    if (lower.contains('low-temperature') ||
        lower.contains('cold') ||
        lower.contains('kou')) {
      return 'Extreme kou';
    }
    if (lower.contains('coastal') || lower.contains('kust')) {
      return 'Kustwaarschuwing / hoogwater';
    }
    return rawEvent;
  }

  static String _formatValidityDutch(DateTime? utcExpires) {
    if (utcExpires == null) return '';
    final local = utcExpires.toLocal();
    final d = local.day.toString().padLeft(2, '0');
    final mo = local.month.toString().padLeft(2, '0');
    final h = local.hour.toString().padLeft(2, '0');
    final mi = local.minute.toString().padLeft(2, '0');
    return 'Geldig t/m $d-$mo $h:$mi';
  }

  static KnmiAlertLevel _detectAlertLevel(String text) {
    final lower = text.toLowerCase();
    if (lower.contains('code rood') ||
        lower.contains('extreme') ||
        lower.contains('4; red') ||
        lower.contains('red ') ||
        lower.contains('rood')) {
      return KnmiAlertLevel.red;
    }
    if (lower.contains('code oranje') ||
        lower.contains('severe') ||
        lower.contains('3; orange') ||
        lower.contains('orange ') ||
        lower.contains('oranje')) {
      return KnmiAlertLevel.orange;
    }
    if (lower.contains('code geel') ||
        lower.contains('moderate') ||
        lower.contains('2; yellow') ||
        lower.contains('yellow') ||
        lower.contains('geel')) {
      return KnmiAlertLevel.yellow;
    }
    return KnmiAlertLevel.green;
  }

  static String _cleanHtml(String input) {
    return input
        .replaceAll(RegExp(r'<[^>]*>'), ' ')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  void dispose() {
    _client.close();
  }
}
