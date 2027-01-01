import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../constants/app_constants.dart';
import '../../models/knmi_alert.dart';
import '../../models/live_gov_snapshot.dart';
import '../../models/news_item.dart';
import '../../models/nl_alert.dart';
import 'knmi_feed_parser.dart';
import 'nl_alert_parser.dart';
import 'nos_rss_parser.dart';

/// Haalt live openbare Nederlandse weerwaarschuwingen (KNMI via Meteoalarm NL),
/// NL-Alerts en actueel Nederlands binnenlands nieuws (NOS RSS) op zonder API-key.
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
    'User-Agent': IkRedMeConstants.userAgent,
    'Accept': '*/*',
  };
  static const Map<String, String> _jsonHeaders = {
    'User-Agent': IkRedMeConstants.userAgent,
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

    final mergedKnmiHistory = KnmiFeedParser.mergeHistory(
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

  /// Haalt per unieke CAP-URL de officiële Nederlandse KNMI-toelichting op.
  Future<List<KnmiWeatherAlert>> _enrichKnmiAlertsWithCapDutch(
    List<KnmiWeatherAlert> alerts,
  ) async {
    if (alerts.isEmpty) return alerts;
    return Future.wait(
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
  }

  static List<NlAlertItem> parseNlAlertsJson(String rawJson) =>
      NlAlertParser.parseJson(rawJson);

  static List<KnmiWeatherAlert> parseMeteoalarmAtom(String xmlString) =>
      KnmiFeedParser.parseMeteoalarmAtom(xmlString);

  static String? parseMeteoalarmCapDutch(String xmlString) =>
      KnmiFeedParser.parseMeteoalarmCapDutch(xmlString);

  static List<GovNewsItem> parseNosRss(String xmlString) =>
      NosRssParser.parseRss(xmlString);

  void dispose() {
    _client.close();
  }
}
