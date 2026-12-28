/// Resultaat van offline GPS-detectie naar Nederlandse provincie & rampenzender.
class DetectedRadioRegion {
  const DetectedRadioRegion({
    required this.station,
    required this.provinceName,
    required this.nearestCity,
  });

  final EmergencyRadioStation station;
  final String provinceName;
  final String nearestCity;
}

/// Model voor een officiële Nederlandse publieke of regionale rampenzender.
class EmergencyRadioStation {
  const EmergencyRadioStation({
    required this.id,
    required this.name,
    required this.shortName,
    required this.region,
    required this.cities,
    required this.primaryFmMhz,
    required this.fmSummary,
    required this.dabLabel,
    required this.streamUrl,
    required this.isNational,
    required this.isOfficialEmergencyBroadcaster,
    this.provinceName,
  });

  final String id;
  final String name;
  final String shortName;
  final String region;
  final String? provinceName;
  final String cities;

  /// Hoofdfrequentie op de FM-band in MHz (null als zender alleen via DAB+/online uitzendt).
  final double? primaryFmMhz;
  final String fmSummary;
  final String dabLabel;
  final String streamUrl;
  final bool isNational;
  final bool isOfficialEmergencyBroadcaster;

  String get frequencyBadge => primaryFmMhz != null
      ? '${primaryFmMhz!.toStringAsFixed(1)} MHz'
      : 'DAB+ / Online';
}
