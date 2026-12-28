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
    this.capUrl,
  });

  final String title;
  final String summary;
  final String area;
  final KnmiAlertLevel level;
  final String? validFrom;
  final String? validUntil;
  final String? link;
  final String? capUrl;

  DateTime? get validFromAt =>
      validFrom == null ? null : DateTime.tryParse(validFrom!);

  DateTime? get validUntilAt =>
      validUntil == null ? null : DateTime.tryParse(validUntil!);

  KnmiWeatherAlert copyWith({String? title, String? summary}) =>
      KnmiWeatherAlert(
        title: title ?? this.title,
        summary: summary ?? this.summary,
        area: area,
        level: level,
        validFrom: validFrom,
        validUntil: validUntil,
        link: link,
        capUrl: capUrl,
      );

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
