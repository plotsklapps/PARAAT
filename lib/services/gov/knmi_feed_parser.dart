import 'package:xml/xml.dart';

import '../../models/knmi_alert.dart';
import '../../utils/formatters.dart';
import 'feed_text_utils.dart';

/// Parset officiële Meteoalarm/KNMI Atom- en CAP 1.2 XML-feeds voor Nederland.
abstract final class KnmiFeedParser {
  static List<KnmiWeatherAlert> mergeHistory({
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

      final cleanedSummary = stripHtmlTags(summaryRaw);
      final validityText = formatDutchValidity(expiresDt);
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
        return decodeHtmlEntities(raw)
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
}
