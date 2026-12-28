import 'knmi_alert.dart';
import 'news_item.dart';
import 'nl_alert.dart';

class LiveGovSnapshot {
  const LiveGovSnapshot({
    this.knmiAlerts = const [],
    this.knmiAlertHistory = const [],
    this.nlAlerts = const [],
    this.govNews = const [],
    this.lastSyncedIso,
    this.knmiSourceName = 'KNMI (via Meteoalarm NL)',
  });

  final List<KnmiWeatherAlert> knmiAlerts;

  /// Laatste 20 ontvangen KNMI-waarschuwingen (lokaal bewaard voor overzicht).
  final List<KnmiWeatherAlert> knmiAlertHistory;
  final List<NlAlertItem> nlAlerts;
  final List<GovNewsItem> govNews;
  final String? lastSyncedIso;
  final String knmiSourceName;

  LiveGovSnapshot copyWith({
    List<KnmiWeatherAlert>? knmiAlerts,
    List<KnmiWeatherAlert>? knmiAlertHistory,
    List<NlAlertItem>? nlAlerts,
    List<GovNewsItem>? govNews,
    String? lastSyncedIso,
    String? knmiSourceName,
  }) {
    return LiveGovSnapshot(
      knmiAlerts: knmiAlerts ?? this.knmiAlerts,
      knmiAlertHistory: knmiAlertHistory ?? this.knmiAlertHistory,
      nlAlerts: nlAlerts ?? this.nlAlerts,
      govNews: govNews ?? this.govNews,
      lastSyncedIso: lastSyncedIso ?? this.lastSyncedIso,
      knmiSourceName: knmiSourceName ?? this.knmiSourceName,
    );
  }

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
    'knmiAlertHistory': knmiAlertHistory.map((e) => e.toJson()).toList(),
    'nlAlerts': nlAlerts.map((e) => e.toJson()).toList(),
    'govNews': govNews.map((e) => e.toJson()).toList(),
    'lastSyncedIso': lastSyncedIso,
    'knmiSourceName': knmiSourceName,
  };

  factory LiveGovSnapshot.fromJson(Map<String, dynamic> json) {
    final currentKnmi = (json['knmiAlerts'] as List<dynamic>? ?? const [])
        .map((e) => KnmiWeatherAlert.fromJson(e as Map<String, dynamic>))
        .toList();
    final historyKnmi = (json['knmiAlertHistory'] as List<dynamic>? ?? const [])
        .map((e) => KnmiWeatherAlert.fromJson(e as Map<String, dynamic>))
        .toList();
    return LiveGovSnapshot(
      knmiAlerts: currentKnmi,
      knmiAlertHistory: historyKnmi.isNotEmpty ? historyKnmi : currentKnmi,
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
