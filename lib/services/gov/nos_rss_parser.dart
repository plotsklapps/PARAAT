import 'package:xml/xml.dart';

import '../../models/news_item.dart';
import 'feed_text_utils.dart';

/// Parset de officiële NOS Binnenland RSS XML-feed naar offline-leesbare
/// artikelen met gestructureerde Markdown-tekst.
abstract final class NosRssParser {
  static List<GovNewsItem> parseRss(String xmlString) {
    final doc = XmlDocument.parse(xmlString);
    final items = doc.findAllElements('item');
    final results = <GovNewsItem>[];

    for (final item in items) {
      final title = stripHtmlTags(item.getElement('title')?.innerText ?? '');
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
          (m) => '\n\n## ${stripHtmlTags(m.group(1) ?? '')}\n\n',
        )
        .replaceAllMapped(
          RegExp(r'<li[^>]*>(.*?)</li>', caseSensitive: false, dotAll: true),
          (m) => '\n- ${stripHtmlTags(m.group(1) ?? '')}',
        )
        .replaceAll(RegExp(r'</p\s*>', caseSensitive: false), '\n\n')
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'<[^>]*>'), '');

    text = decodeHtmlEntities(text);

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
    return stripHtmlTags(rawDesc);
  }
}
