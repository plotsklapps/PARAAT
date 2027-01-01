class NlProvinceInfo {
  const NlProvinceInfo({
    required this.name,
    required this.broadcaster,
    required this.frequencies,
    required this.matchKeywords,
  });

  final String name;
  final String broadcaster;
  final String frequencies;
  final List<String> matchKeywords;

  bool matchesArea(String areaText) {
    final lower = areaText.toLowerCase();
    if (lower.contains('nederland') ||
        lower.contains('netherlands') ||
        lower.contains('heel het land') ||
        lower.contains('landelijk')) {
      return true;
    }
    for (final kw in matchKeywords) {
      if (lower.contains(kw.toLowerCase())) return true;
    }
    return false;
  }
}

class OfficialGovLink {
  const OfficialGovLink({
    required this.title,
    required this.subtitle,
    required this.url,
    required this.badge,
  });

  final String title;
  final String subtitle;
  final String url;
  final String badge;
}

class IkRedMeNetherlandsData {
  static const String appStoreDisclaimer =
      'IkRedMe (ikredme.nl) is een onafhankelijke Nederlandse app voor noodvoorbereiding en is '
      'GEEN officiële applicatie van de Nederlandse overheid, het KNMI of een veiligheidsregio. '
      'De opgenomen teksten en noodplannen zijn gebaseerd op openbare overheidsinformatie '
      '(CC0 1.0 Publiek Domein) van Rijksoverheid.nl, Denk vooruit (denkvooruit.nl), '
      'KNMI.nl en Crisis.nl. Volg tijdens een echte noodsituatie altijd direct aanwijzingen '
      'van hulpdiensten, NL-Alert en de regionale rampenzender op.';

  static const List<NlProvinceInfo> provinces = [
    NlProvinceInfo(
      name: 'Drenthe',
      broadcaster: 'RTV Drenthe',
      frequencies: '90.8 MHz (Smilde) • 99.3 MHz (Emmen)',
      matchKeywords: ['drenthe'],
    ),
    NlProvinceInfo(
      name: 'Flevoland',
      broadcaster: 'Omroep Flevoland',
      frequencies: '89.8 MHz (Lelystad)',
      matchKeywords: ['flevoland', 'ijsselmeer'],
    ),
    NlProvinceInfo(
      name: 'Friesland',
      broadcaster: 'Omrop Fryslân',
      frequencies: '92.2 MHz (Irnsum)',
      matchKeywords: ['friesland', 'fryslân', 'fryslan', 'wadden', 'harlingen'],
    ),
    NlProvinceInfo(
      name: 'Gelderland',
      broadcaster: 'Omroep Gelderland',
      frequencies:
          '88.9 MHz (Arnhem) • 89.1 MHz (Megen) • 103.5 MHz (Ugchelen)',
      matchKeywords: ['gelderland'],
    ),
    NlProvinceInfo(
      name: 'Groningen',
      broadcaster: 'RTV Noord',
      frequencies: '97.5 MHz (Hoogezand)',
      matchKeywords: ['groningen', 'wadden', 'delfzijl', 'rottum'],
    ),
    NlProvinceInfo(
      name: 'Limburg',
      broadcaster: 'L1 Radio',
      frequencies: '95.3 MHz (Hulsberg) • 100.3 MHz (Roermond)',
      matchKeywords: ['limburg'],
    ),
    NlProvinceInfo(
      name: 'Noord-Brabant',
      broadcaster: 'Omroep Brabant',
      frequencies:
          '87.6 MHz (Mierlo) • 91.0 MHz (Roosendaal) • 91.9 MHz (Loon op Zand)',
      matchKeywords: ['noord-brabant', 'brabant'],
    ),
    NlProvinceInfo(
      name: 'Noord-Holland',
      broadcaster: 'NH Radio',
      frequencies: '88.9 MHz (Amsterdam) • 93.9 MHz (Wieringermeer)',
      matchKeywords: [
        'noord-holland',
        'wadden',
        'ijsselmeer',
        'ijmuiden',
        'texel',
        'marken',
      ],
    ),
    NlProvinceInfo(
      name: 'Overijssel',
      broadcaster: 'RTV Oost',
      frequencies: '89.4 MHz (Losser) • 99.4 MHz (Zwolle)',
      matchKeywords: ['overijssel'],
    ),
    NlProvinceInfo(
      name: 'Utrecht',
      broadcaster: 'RTV Utrecht',
      frequencies: '93.1 MHz (IJsselstein)',
      matchKeywords: ['utrecht'],
    ),
    NlProvinceInfo(
      name: 'Zeeland',
      broadcaster: 'Omroep Zeeland',
      frequencies: '87.9 MHz (Goes)',
      matchKeywords: ['zeeland', 'zierikzee', 'vlissingen', 'flushing'],
    ),
    NlProvinceInfo(
      name: 'Zuid-Holland',
      broadcaster: 'Radio Rijnmond / Radio West',
      frequencies: '93.4 MHz (Rotterdam) • 89.3 MHz (Den Haag)',
      matchKeywords: ['zuid-holland', 'hoek van holland', 'hook of holland'],
    ),
  ];

  static NlProvinceInfo provinceByName(String name) {
    return provinces.firstWhere(
      (p) => p.name.toLowerCase() == name.toLowerCase(),
      orElse: () => provinces[9], // Utrecht als neutraal middelpunt NL
    );
  }

  static const List<OfficialGovLink> officialLinks = [
    OfficialGovLink(
      title: 'Denk vooruit (Rijksoverheid)',
      subtitle: 'Officiële voorbereidingscampagne, 72-uurs advies & noodpakket',
      url: 'https://www.denkvooruit.nl',
      badge: 'Rijksoverheid',
    ),
    OfficialGovLink(
      title: 'Overstroomik.nl',
      subtitle: 'Check direct de maximale waterhoogte op jouw postcode',
      url: 'https://www.overstroomik.nl',
      badge: 'Waterveiligheid',
    ),
    OfficialGovLink(
      title: 'KNMI Weerwaarschuwingen',
      subtitle: 'Actuele kleurcodes (geel, oranje, rood) voor Nederland',
      url: 'https://www.knmi.nl/nederland-nu/weer/waarschuwingen',
      badge: 'KNMI',
    ),
    OfficialGovLink(
      title: 'Crisis.nl',
      subtitle: 'Centrale overheidswebsite tijdens grote rampen en crises',
      url: 'https://www.crisis.nl',
      badge: 'Crisis',
    ),
    OfficialGovLink(
      title: 'NL-Alert informatie',
      subtitle: 'Uitleg over alarmering via je mobiele telefoon & instellingen',
      url: 'https://www.nl-alert.nl',
      badge: 'Alarmering',
    ),
    OfficialGovLink(
      title: 'Rijksoverheid.nl',
      subtitle: 'Officiële nieuwsberichten, regelgeving en publieksinformatie',
      url: 'https://www.rijksoverheid.nl',
      badge: 'Overheid',
    ),
  ];
}
