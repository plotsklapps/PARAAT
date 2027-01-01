import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:xml/xml.dart';

import '../../models/knmi_alert.dart';
import '../../models/live_gov_snapshot.dart';
import '../../models/news_item.dart';
import '../../models/nl_alert.dart';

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
  static const Duration _capDetailTimeout = Duration(seconds: 5);
  // Meteoalarm NL geeft HTTP 406 op een strikte XML-Accept header; `*/*` werkt
  // zowel voor Meteoalarm Atom/CAP als voor NOS RSS.
  static const Map<String, String> _headers = {
    'User-Agent': 'IkRedMe-Nederland/1.3 (https://ikredme.nl)',
    'Accept': '*/*',
  };
  static const Map<String, String> _jsonHeaders = {
    'User-Agent': 'IkRedMe-Nederland/1.3 (https://ikredme.nl)',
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
      // 1. Live KNMI weerwaarschuwingen via Meteoalarm NL Atom-feed + CAP nl-NL details
      () async {
        try {
          final resp = await _client
              .get(Uri.parse(meteoalarmNlUrl), headers: _headers)
              .timeout(_timeout);
          if (resp.statusCode == 200 && resp.bodyBytes.isNotEmpty) {
            final parsed = parseMeteoalarmAtom(utf8.decode(resp.bodyBytes));
            alerts = await _enrichKnmiAlertsWithCapDutch(parsed);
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

    final mergedKnmiHistory = _mergeKnmiHistory(
      latest: alerts,
      previous: fallback.knmiAlertHistory,
    );

    return LiveFetchOutcome(
      isOnline: true,
      snapshot: LiveGovSnapshot(
        knmiAlerts: alerts,
        knmiAlertHistory: mergedKnmiHistory,
        nlAlerts: nlAlerts,
        govNews: news,
        lastSyncedIso: DateTime.now().toIso8601String(),
        knmiSourceName: knmiSource,
      ),
    );
  }

  static List<KnmiWeatherAlert> _mergeKnmiHistory({
    required List<KnmiWeatherAlert> latest,
    required List<KnmiWeatherAlert> previous,
  }) {
    final merged = <KnmiWeatherAlert>[];
    final seen = <String>{};
    for (final item in [...latest, ...previous]) {
      final key = '${item.title}|${item.area}|${item.validFrom ?? ''}';
      if (seen.add(key)) {
        merged.add(item);
        if (merged.length >= 20) break;
      }
    }
    return merged;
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
      String? capUrl;
      for (final node in entry.childElements) {
        if (node.name.local == 'link') {
          final href = node.getAttribute('href')?.trim();
          if (href == null || href.isEmpty) continue;
          final type = node.getAttribute('type')?.toLowerCase() ?? '';
          if (type.contains('cap+xml') || href.endsWith('.cap')) {
            capUrl ??= href;
          } else {
            link ??= href;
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
          capUrl: capUrl,
        ),
      );
    }

    alerts.sort((a, b) => b.level.severityRank.compareTo(a.level.severityRank));
    return alerts.take(20).toList(growable: false);
  }

  /// Haalt per unieke CAP-URL de officiële Nederlandse KNMI-toelichting op.
  Future<List<KnmiWeatherAlert>> _enrichKnmiAlertsWithCapDutch(
    List<KnmiWeatherAlert> alerts,
  ) async {
    if (alerts.isEmpty) return alerts;
    final enriched = await Future.wait(
      alerts.map((alert) async {
        final capUrl = alert.capUrl;
        if (capUrl == null || !capUrl.startsWith('https://')) {
          return alert;
        }
        try {
          final resp = await _client
              .get(Uri.parse(capUrl), headers: _headers)
              .timeout(_capDetailTimeout);
          if (resp.statusCode == 200 && resp.bodyBytes.isNotEmpty) {
            final dutchSummary = parseMeteoalarmCapDutch(
              utf8.decode(resp.bodyBytes),
            );
            if (dutchSummary != null && dutchSummary.isNotEmpty) {
              return alert.copyWith(summary: dutchSummary);
            }
          }
        } catch (_) {
          // Val geruisloos terug op de Atom-samenvatting.
        }
        return alert;
      }),
    );
    return enriched;
  }

  /// Extraheert de Nederlandse (`nl-NL`) KNMI-beschrijving en eventuele
  /// instructies uit een officiële Meteoalarm CAP 1.2 XML-melding.
  static String? parseMeteoalarmCapDutch(String xmlString) {
    try {
      final doc = XmlDocument.parse(xmlString);
      final infos = doc.findAllElements('info').toList();
      if (infos.isEmpty) return null;

      XmlElement? chosen;
      for (final info in infos) {
        final lang = info
            .getElement('language')
            ?.innerText
            .trim()
            .toLowerCase();
        if (lang != null && lang.startsWith('nl')) {
          chosen = info;
          break;
        }
      }
      chosen ??= infos.first;

      String cleanField(String tag) {
        final raw = chosen!.getElement(tag)?.innerText ?? '';
        return _decodeHtmlEntities(raw)
            .replaceAll(RegExp(r'\r\n?'), '\n')
            .replaceAll(RegExp(r'\n{3,}'), '\n\n')
            .trim();
      }

      final headline = cleanField('headline');
      final description = cleanField('description');
      final instruction = cleanField('instruction');

      final parts = <String>[];
      if (description.isNotEmpty) {
        parts.add(description);
      } else if (headline.isNotEmpty) {
        parts.add(headline);
      }

      final lowerInst = instruction.toLowerCase();
      if (instruction.isNotEmpty &&
          !lowerInst.contains('geen instructies beschikbaar') &&
          !lowerInst.contains('no instructions available')) {
        parts.add('Advies: $instruction');
      }

      if (parts.isEmpty) return null;
      return parts.join('\n\n');
    } catch (_) {
      return null;
    }
  }

  /// Parset de officiële NOS Binnenland RSS XML feed (`feeds.nos.nl/nosnieuwsbinnenland`).
  static List<GovNewsItem> parseNosRss(String xmlString) {
    final doc = XmlDocument.parse(xmlString);
    final items = doc.findAllElements('item');
    final results = <GovNewsItem>[];

    for (final item in items) {
      final title = _cleanHtml(item.getElement('title')?.innerText ?? '');
      if (title.isEmpty) continue;
      final rawDesc = item.getElement('description')?.innerText ?? '';
      final fullMarkdown = _htmlToStructuredMarkdown(rawDesc);
      final summary = _extractLeadSummary(fullMarkdown, rawDesc);
      final link = (item.getElement('link')?.innerText ?? 'https://nos.nl')
          .trim();
      final pubDate = (item.getElement('pubDate')?.innerText ?? '').trim();
      String? imageUrl;
      final enclosure = item.getElement('enclosure');
      final enclosureUrl = enclosure?.getAttribute('url')?.trim() ?? '';
      final enclosureType =
          enclosure?.getAttribute('type')?.toLowerCase() ?? '';
      if (enclosureUrl.startsWith('https://') &&
          (enclosureType.isEmpty || enclosureType.startsWith('image/'))) {
        imageUrl = enclosureUrl;
      }

      results.add(
        GovNewsItem(
          title: title,
          summary: summary,
          fullContent: fullMarkdown,
          publishedAt: pubDate,
          url: link,
          sourceLabel: 'NOS Binnenland (Publieke Omroep)',
          imageUrl: imageUrl,
        ),
      );
      if (results.length >= 20) break;
    }
    return results;
  }

  /// Zet NOS RSS HTML (`<p>`, `<h2>`, `<h3>`, `<li>`, `<br>`) om naar schone
  /// gestructureerde Markdown zodat het hele artikel prettig in-app leesbaar is.
  static String _htmlToStructuredMarkdown(String rawHtml) {
    if (rawHtml.trim().isEmpty) return '';
    var text = rawHtml
        .replaceAll(RegExp(r'\r\n?'), '\n')
        .replaceAllMapped(
          RegExp(
            r'<h[1-4][^>]*>(.*?)</h[1-4]>',
            caseSensitive: false,
            dotAll: true,
          ),
          (m) => '\n\n## ${_cleanHtml(m.group(1) ?? '')}\n\n',
        )
        .replaceAllMapped(
          RegExp(r'<li[^>]*>(.*?)</li>', caseSensitive: false, dotAll: true),
          (m) => '\n- ${_cleanHtml(m.group(1) ?? '')}',
        )
        .replaceAll(RegExp(r'</p\s*>', caseSensitive: false), '\n\n')
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'<[^>]*>'), '');

    text = _decodeHtmlEntities(text);

    final lines = text
        .split('\n')
        .map((line) => line.replaceAll(RegExp(r'[ \t]+'), ' ').trim())
        .toList();
    final buffer = StringBuffer();
    var lastWasBlank = true;
    for (final line in lines) {
      if (line.isEmpty) {
        if (!lastWasBlank) {
          buffer.writeln();
          lastWasBlank = true;
        }
      } else {
        buffer.writeln(line);
        lastWasBlank = false;
      }
    }
    return buffer.toString().trim();
  }

  static String _extractLeadSummary(String fullMarkdown, String rawDesc) {
    for (final block in fullMarkdown.split('\n\n')) {
      final cleaned = block.trim();
      if (cleaned.isEmpty || cleaned.startsWith('##')) continue;
      final plain = cleaned.replaceFirst(RegExp(r'^- '), '').trim();
      if (plain.isNotEmpty) return plain;
    }
    return _cleanHtml(rawDesc);
  }

  static String _decodeHtmlEntities(String input) {
    return input
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&apos;', "'")
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&euro;', '€')
        .replaceAll('&ndash;', '–')
        .replaceAll('&mdash;', '—')
        .replaceAll('&lsquo;', '‘')
        .replaceAll('&rsquo;', '’')
        .replaceAll('&ldquo;', '“')
        .replaceAll('&rdquo;', '”');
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
