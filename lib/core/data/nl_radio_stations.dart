import 'dart:math' as math;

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

class _RegionAnchor {
  const _RegionAnchor(
    this.city,
    this.province,
    this.stationId,
    this.lat,
    this.lng,
  );

  final String city;
  final String province;
  final String stationId;
  final double lat;
  final double lng;
}

/// Model voor een officiële Nederlandse publieke of regionale rampenzender.
///
/// Bevat uitsluitend niet-commerciële Nederlandse publieke zenders (NPO en de
/// 13 officiële regionale rampenzenders), inclusief FM-frequenties voor
/// offline afstemmen op een standalone noodradio.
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

class ParaatRadioStations {
  static const int maxFavorites = 6;
  static const double minFmMhz = 87.5;
  static const double maxFmMhz = 108.0;

  /// Standaard landelijke noodzender: NPO Radio 1.
  static EmergencyRadioStation get npoRadio1 => all.first;

  /// Alle 18 niet-commerciële Nederlandse zenders:
  /// - 5 landelijke publieke NPO-zenders (met NPO Radio 1 als landelijke rampenzender)
  /// - 13 officiële regionale rampenzenders voor alle 12 provincies.
  static const List<EmergencyRadioStation> all = [
    // --- Landelijke publieke zenders (NPO) ---
    EmergencyRadioStation(
      id: 'npo_radio_1',
      name: 'NPO Radio 1',
      shortName: 'NPO Radio 1',
      region: 'Landelijk • Rampenzender',
      cities: 'Heel Nederland (IJsselstein, Smilde, Lopik, Roermond)',
      primaryFmMhz: 98.9,
      fmSummary: '98.9 MHz (Midden-NL) • 91.8 MHz (Noord) • 104.8 MHz (Zuid)',
      dabLabel: 'DAB+ 12C (Landelijk)',
      streamUrl: 'https://icecast.omroep.nl/radio1-bb-mp3',
      isNational: true,
      isOfficialEmergencyBroadcaster: true,
    ),
    EmergencyRadioStation(
      id: 'npo_radio_2',
      name: 'NPO Radio 2',
      shortName: 'NPO Radio 2',
      region: 'Landelijk • Publieke Omroep',
      cities: 'Heel Nederland',
      primaryFmMhz: 92.6,
      fmSummary: '92.6 MHz (Midden-NL) • 88.0 MHz (Noord) • 97.2 MHz (Zuid)',
      dabLabel: 'DAB+ 12C (Landelijk)',
      streamUrl: 'https://icecast.omroep.nl/radio2-bb-mp3',
      isNational: true,
      isOfficialEmergencyBroadcaster: false,
    ),
    EmergencyRadioStation(
      id: 'npo_3fm',
      name: 'NPO 3FM',
      shortName: 'NPO 3FM',
      region: 'Landelijk • Publieke Omroep',
      cities: 'Heel Nederland',
      primaryFmMhz: 96.8,
      fmSummary: '96.8 MHz (Midden-NL) • 88.6 MHz (Noord) • 90.9 MHz (Zuid)',
      dabLabel: 'DAB+ 12C (Landelijk)',
      streamUrl: 'https://icecast.omroep.nl/3fm-bb-mp3',
      isNational: true,
      isOfficialEmergencyBroadcaster: false,
    ),
    EmergencyRadioStation(
      id: 'npo_klassiek',
      name: 'NPO Klassiek',
      shortName: 'NPO Klassiek',
      region: 'Landelijk • Publieke Omroep',
      cities: 'Heel Nederland',
      primaryFmMhz: 94.3,
      fmSummary: '94.3 MHz (Midden-NL) • 94.8 MHz (Noord) • 98.7 MHz (Zuid)',
      dabLabel: 'DAB+ 12C (Landelijk)',
      streamUrl: 'https://icecast.omroep.nl/radio4-bb-mp3',
      isNational: true,
      isOfficialEmergencyBroadcaster: false,
    ),
    EmergencyRadioStation(
      id: 'npo_radio_5',
      name: 'NPO Radio 5',
      shortName: 'NPO Radio 5',
      region: 'Landelijk • Publieke Omroep',
      cities: 'Heel Nederland',
      primaryFmMhz: null,
      fmSummary: 'Alleen DAB+ en internet (geen FM)',
      dabLabel: 'DAB+ 12C (Landelijk)',
      streamUrl: 'https://icecast.omroep.nl/radio5-bb-mp3',
      isNational: true,
      isOfficialEmergencyBroadcaster: false,
    ),

    // --- Alle 13 officiële regionale rampenzenders ---
    EmergencyRadioStation(
      id: 'rtv_noord',
      name: 'RTV Noord',
      shortName: 'RTV Noord',
      region: 'Groningen',
      provinceName: 'Groningen',
      cities: 'Groningen, Hoogezand, Delfzijl, Veendam',
      primaryFmMhz: 97.5,
      fmSummary: '97.5 MHz (Hoogezand)',
      dabLabel: 'DAB+ 7C (Noord-NL)',
      streamUrl: 'https://media.rtvnoord.nl/icecast/rtvnoord/radio',
      isNational: false,
      isOfficialEmergencyBroadcaster: true,
    ),
    EmergencyRadioStation(
      id: 'omrop_fryslan',
      name: 'Omrop Fryslân',
      shortName: 'Omrop Fryslân',
      region: 'Friesland',
      provinceName: 'Friesland',
      cities: 'Leeuwarden, Irnsum, Heerenveen, Drachten, Harlingen',
      primaryFmMhz: 92.2,
      fmSummary: '92.2 MHz (Irnsum)',
      dabLabel: 'DAB+ 7C (Noord-NL)',
      streamUrl: 'https://d3pvma9xb2775h.cloudfront.net/icecast/omropfryslan/radio.mp3',
      isNational: false,
      isOfficialEmergencyBroadcaster: true,
    ),
    EmergencyRadioStation(
      id: 'rtv_drenthe',
      name: 'RTV Drenthe',
      shortName: 'RTV Drenthe',
      region: 'Drenthe',
      provinceName: 'Drenthe',
      cities: 'Assen, Smilde, Emmen, Hoogeveen, Meppel',
      primaryFmMhz: 90.8,
      fmSummary: '90.8 MHz (Smilde) • 99.3 MHz (Emmen)',
      dabLabel: 'DAB+ 7C (Noord-NL)',
      streamUrl: 'https://cdn.rtvdrenthe.nl/icecast/rtvdrenthe/rtvradio',
      isNational: false,
      isOfficialEmergencyBroadcaster: true,
    ),
    EmergencyRadioStation(
      id: 'rtv_oost',
      name: 'RTV Oost',
      shortName: 'RTV Oost',
      region: 'Overijssel',
      provinceName: 'Overijssel',
      cities: 'Zwolle, Enschede, Deventer, Hengelo, Almelo',
      primaryFmMhz: 89.4,
      fmSummary: '89.4 MHz (Losser) • 99.4 MHz (Zwolle) • 95.6 MHz (Markelo)',
      dabLabel: 'DAB+ 6A (Oost-NL)',
      streamUrl: 'https://d34cg2bnc08ruf.cloudfront.net/icecast/rtvoost/radio-oost-mp3',
      isNational: false,
      isOfficialEmergencyBroadcaster: true,
    ),
    EmergencyRadioStation(
      id: 'omroep_gelderland',
      name: 'Omroep Gelderland',
      shortName: 'Gelderland',
      region: 'Gelderland',
      provinceName: 'Gelderland',
      cities: 'Arnhem, Nijmegen, Apeldoorn, Ede, Doetinchem',
      primaryFmMhz: 88.9,
      fmSummary: '88.9 MHz (Arnhem) • 89.1 MHz (Megen) • 103.5 MHz (Ugchelen)',
      dabLabel: 'DAB+ 6A (Oost-NL)',
      streamUrl: 'https://d2od87akyl46nm.cloudfront.net/icecast/omroepgelderland/radiogelderland',
      isNational: false,
      isOfficialEmergencyBroadcaster: true,
    ),
    EmergencyRadioStation(
      id: 'omroep_flevoland',
      name: 'Omroep Flevoland',
      shortName: 'Flevoland',
      region: 'Flevoland',
      provinceName: 'Flevoland',
      cities: 'Lelystad, Almere, Dronten, Emmeloord',
      primaryFmMhz: 89.8,
      fmSummary: '89.8 MHz (Lelystad)',
      dabLabel: 'DAB+ 8B (Midden-NL)',
      streamUrl:
          'https://stream.omroepflevoland.nl/icecast/omroepflevoland/stream1',
      isNational: false,
      isOfficialEmergencyBroadcaster: true,
    ),
    EmergencyRadioStation(
      id: 'rtv_utrecht',
      name: 'RTV Utrecht (Radio M)',
      shortName: 'RTV Utrecht',
      region: 'Utrecht',
      provinceName: 'Utrecht',
      cities: 'Utrecht, Amersfoort, IJsselstein, Nieuwegein, Veenendaal',
      primaryFmMhz: 93.1,
      fmSummary: '93.1 MHz (IJsselstein)',
      dabLabel: 'DAB+ 8B (Midden-NL)',
      streamUrl: 'https://d18rwjdhpr8dcw.cloudfront.net/icecast/rtvutrecht/radiomutrecht-bb-mp3',
      isNational: false,
      isOfficialEmergencyBroadcaster: true,
    ),
    EmergencyRadioStation(
      id: 'nh_radio',
      name: 'NH Radio',
      shortName: 'NH Radio',
      region: 'Noord-Holland',
      provinceName: 'Noord-Holland',
      cities: 'Amsterdam, Haarlem, Alkmaar, Hilversum, Den Helder',
      primaryFmMhz: 93.9,
      fmSummary: '88.9 MHz (Amsterdam) • 93.9 MHz (Wieringermeer)',
      dabLabel: 'DAB+ 8A (Randstad)',
      streamUrl:
          'https://ice.cr1.streamzilla.xlcdn.com:8000/sz=nhnieuws=NHRadio_mp3',
      isNational: false,
      isOfficialEmergencyBroadcaster: true,
    ),
    EmergencyRadioStation(
      id: 'omroep_west',
      name: 'Omroep West',
      shortName: 'Omroep West',
      region: 'Zuid-Holland (Noord/Midden)',
      provinceName: 'Zuid-Holland',
      cities: 'Den Haag, Leiden, Delft, Zoetermeer, Gouda',
      primaryFmMhz: 89.3,
      fmSummary: '89.3 MHz (Den Haag / Rotterdam)',
      dabLabel: 'DAB+ 8A (Randstad)',
      streamUrl:
          'https://d3jhv0ayn0z3fg.cloudfront.net/icecast/omroepwest/radio',
      isNational: false,
      isOfficialEmergencyBroadcaster: true,
    ),
    EmergencyRadioStation(
      id: 'rijnmond',
      name: 'Rijnmond',
      shortName: 'Rijnmond',
      region: 'Zuid-Holland (Rotterdam/Zuid)',
      provinceName: 'Zuid-Holland',
      cities: 'Rotterdam, Dordrecht, Schiedam, Vlaardingen, Spijkenisse',
      primaryFmMhz: 93.4,
      fmSummary: '93.4 MHz (Rotterdam)',
      dabLabel: 'DAB+ 8A (Randstad)',
      streamUrl:
          'https://d2e9xgjjdd9cr5.cloudfront.net/icecast/rijnmond/radio-mp3',
      isNational: false,
      isOfficialEmergencyBroadcaster: true,
    ),
    EmergencyRadioStation(
      id: 'omroep_zeeland',
      name: 'Omroep Zeeland',
      shortName: 'Zeeland',
      region: 'Zeeland',
      provinceName: 'Zeeland',
      cities: 'Middelburg, Goes, Vlissingen, Terneuzen',
      primaryFmMhz: 87.9,
      fmSummary: '87.9 MHz (Goes)',
      dabLabel: 'DAB+ 7A (Zuid-NL)',
      streamUrl: 'https://d3isaxd2t6q8zm.cloudfront.net/icecast/omroepzeeland/omroepzeeland_radio',
      isNational: false,
      isOfficialEmergencyBroadcaster: true,
    ),
    EmergencyRadioStation(
      id: 'omroep_brabant',
      name: 'Omroep Brabant',
      shortName: 'Brabant',
      region: 'Noord-Brabant',
      provinceName: 'Noord-Brabant',
      cities: 'Eindhoven, Tilburg, Breda, ’s-Hertogenbosch, Roosendaal',
      primaryFmMhz: 87.6,
      fmSummary:
          '87.6 MHz (Mierlo) • 91.0 MHz (Roosendaal) • 91.9 MHz (Loon op Zand)',
      dabLabel: 'DAB+ 7A (Zuid-NL)',
      streamUrl: 'https://av.omroepbrabant.nl/icecast/omroepbrabant/mp3hq',
      isNational: false,
      isOfficialEmergencyBroadcaster: true,
    ),
    EmergencyRadioStation(
      id: 'l1_radio',
      name: 'L1 Radio',
      shortName: 'L1 Radio',
      region: 'Limburg',
      provinceName: 'Limburg',
      cities: 'Maastricht, Heerlen, Roermond, Venlo, Sittard',
      primaryFmMhz: 95.3,
      fmSummary: '95.3 MHz (Hulsberg) • 100.3 MHz (Roermond)',
      dabLabel: 'DAB+ 7A (Zuid-NL)',
      streamUrl:
          'https://d34pj260kw1xmk.cloudfront.net/icecast/l1/radio-bb-mp3',
      isNational: false,
      isOfficialEmergencyBroadcaster: true,
    ),
  ];

  static List<EmergencyRadioStation> get nationalStations =>
      all.where((s) => s.isNational).toList(growable: false);

  static List<EmergencyRadioStation> get regionalStations =>
      all.where((s) => !s.isNational).toList(growable: false);

  /// Alle zenders met een FM-frequentie, oplopend gesorteerd voor de FM-schaal en scan-knoppen.
  static List<EmergencyRadioStation> get fmTunerStations {
    final list = all.where((s) => s.primaryFmMhz != null).toList()
      ..sort((a, b) => a.primaryFmMhz!.compareTo(b.primaryFmMhz!));
    return list;
  }

  static EmergencyRadioStation? byId(String id) {
    for (final s in all) {
      if (s.id == id) return s;
    }
    return null;
  }

  /// Geeft alle regionale rampenzenders voor een provincie terug (Zuid-Holland heeft er 2).
  static List<EmergencyRadioStation> forProvince(String provinceName) {
    final lower = provinceName.trim().toLowerCase();
    final matches = regionalStations
        .where((s) => (s.provinceName ?? '').toLowerCase() == lower)
        .toList();
    if (matches.isNotEmpty) return matches;
    return [byId('rtv_utrecht')!];
  }

  static EmergencyRadioStation primaryForProvince(String provinceName) =>
      forProvince(provinceName).first;

  /// Offline ankerpunten in heel Nederland om op basis van GPS-coördinaten
  /// direct (zonder internet) de juiste provincie en regionale rampenzender
  /// te bepalen — inclusief de splitsing Omroep West / Rijnmond in Zuid-Holland.
  static const List<_RegionAnchor> _regionAnchors = [
    // Noord-Holland
    _RegionAnchor('Amsterdam', 'Noord-Holland', 'nh_radio', 52.3676, 4.9041),
    _RegionAnchor('Haarlem', 'Noord-Holland', 'nh_radio', 52.3874, 4.6462),
    _RegionAnchor('Alkmaar', 'Noord-Holland', 'nh_radio', 52.6324, 4.7534),
    _RegionAnchor('Den Helder', 'Noord-Holland', 'nh_radio', 52.9563, 4.7608),
    _RegionAnchor('Hoorn', 'Noord-Holland', 'nh_radio', 52.6425, 5.0597),
    _RegionAnchor('Hilversum', 'Noord-Holland', 'nh_radio', 52.2292, 5.1669),
    _RegionAnchor('Zaandam', 'Noord-Holland', 'nh_radio', 52.4420, 4.8292),
    _RegionAnchor('Hoofddorp', 'Noord-Holland', 'nh_radio', 52.3025, 4.6889),
    _RegionAnchor('Texel', 'Noord-Holland', 'nh_radio', 53.0544, 4.7977),
    // Zuid-Holland (Noord/Midden -> Omroep West)
    _RegionAnchor('Den Haag', 'Zuid-Holland', 'omroep_west', 52.0705, 4.3007),
    _RegionAnchor('Leiden', 'Zuid-Holland', 'omroep_west', 52.1601, 4.4970),
    _RegionAnchor('Delft', 'Zuid-Holland', 'omroep_west', 52.0116, 4.3571),
    _RegionAnchor('Zoetermeer', 'Zuid-Holland', 'omroep_west', 52.0575, 4.4931),
    _RegionAnchor(
      'Alphen aan den Rijn',
      'Zuid-Holland',
      'omroep_west',
      52.1292,
      4.6555,
    ),
    _RegionAnchor('Gouda', 'Zuid-Holland', 'omroep_west', 52.0115, 4.7104),
    // Zuid-Holland (Rotterdam/Zuid -> Rijnmond)
    _RegionAnchor('Rotterdam', 'Zuid-Holland', 'rijnmond', 51.9244, 4.4777),
    _RegionAnchor('Dordrecht', 'Zuid-Holland', 'rijnmond', 51.8133, 4.6901),
    _RegionAnchor('Spijkenisse', 'Zuid-Holland', 'rijnmond', 51.8450, 4.3297),
    _RegionAnchor('Gorinchem', 'Zuid-Holland', 'rijnmond', 51.8369, 4.9742),
    _RegionAnchor('Middelharnis', 'Zuid-Holland', 'rijnmond', 51.7575, 4.1656),
    // Utrecht
    _RegionAnchor('Utrecht', 'Utrecht', 'rtv_utrecht', 52.0907, 5.1214),
    _RegionAnchor('Amersfoort', 'Utrecht', 'rtv_utrecht', 52.1561, 5.3878),
    _RegionAnchor('Veenendaal', 'Utrecht', 'rtv_utrecht', 52.0286, 5.5589),
    _RegionAnchor('Woerden', 'Utrecht', 'rtv_utrecht', 52.0858, 4.8833),
    _RegionAnchor('Nieuwegein', 'Utrecht', 'rtv_utrecht', 52.0292, 5.0806),
    // Flevoland
    _RegionAnchor('Almere', 'Flevoland', 'omroep_flevoland', 52.3508, 5.2647),
    _RegionAnchor('Lelystad', 'Flevoland', 'omroep_flevoland', 52.5185, 5.4714),
    _RegionAnchor(
      'Emmeloord',
      'Flevoland',
      'omroep_flevoland',
      52.7108,
      5.7486,
    ),
    _RegionAnchor('Dronten', 'Flevoland', 'omroep_flevoland', 52.5244, 5.7181),
    // Groningen
    _RegionAnchor('Groningen', 'Groningen', 'rtv_noord', 53.2194, 6.5665),
    _RegionAnchor('Delfzijl', 'Groningen', 'rtv_noord', 53.3303, 6.9181),
    _RegionAnchor('Winschoten', 'Groningen', 'rtv_noord', 53.1442, 7.0347),
    _RegionAnchor('Stadskanaal', 'Groningen', 'rtv_noord', 52.9894, 6.9539),
    // Friesland
    _RegionAnchor('Leeuwarden', 'Friesland', 'omrop_fryslan', 53.2012, 5.7999),
    _RegionAnchor('Heerenveen', 'Friesland', 'omrop_fryslan', 52.9599, 5.9185),
    _RegionAnchor('Drachten', 'Friesland', 'omrop_fryslan', 53.1125, 6.0989),
    _RegionAnchor('Sneek', 'Friesland', 'omrop_fryslan', 53.0329, 5.6589),
    _RegionAnchor('Harlingen', 'Friesland', 'omrop_fryslan', 53.1748, 5.4240),
    // Drenthe
    _RegionAnchor('Assen', 'Drenthe', 'rtv_drenthe', 52.9925, 6.5649),
    _RegionAnchor('Emmen', 'Drenthe', 'rtv_drenthe', 52.7858, 6.8976),
    _RegionAnchor('Hoogeveen', 'Drenthe', 'rtv_drenthe', 52.7286, 6.4767),
    _RegionAnchor('Meppel', 'Drenthe', 'rtv_drenthe', 52.6958, 6.1944),
    // Overijssel
    _RegionAnchor('Zwolle', 'Overijssel', 'rtv_oost', 52.5168, 6.0830),
    _RegionAnchor('Enschede', 'Overijssel', 'rtv_oost', 52.2215, 6.8937),
    _RegionAnchor('Deventer', 'Overijssel', 'rtv_oost', 52.2550, 6.1639),
    _RegionAnchor('Almelo', 'Overijssel', 'rtv_oost', 52.3567, 6.6625),
    _RegionAnchor('Hengelo', 'Overijssel', 'rtv_oost', 52.2658, 6.7931),
    // Gelderland
    _RegionAnchor('Arnhem', 'Gelderland', 'omroep_gelderland', 51.9851, 5.8987),
    _RegionAnchor(
      'Nijmegen',
      'Gelderland',
      'omroep_gelderland',
      51.8426,
      5.8546,
    ),
    _RegionAnchor(
      'Apeldoorn',
      'Gelderland',
      'omroep_gelderland',
      52.2112,
      5.9699,
    ),
    _RegionAnchor('Ede', 'Gelderland', 'omroep_gelderland', 52.0486, 5.6719),
    _RegionAnchor(
      'Doetinchem',
      'Gelderland',
      'omroep_gelderland',
      51.9650,
      6.2889,
    ),
    _RegionAnchor(
      'Harderwijk',
      'Gelderland',
      'omroep_gelderland',
      52.3417,
      5.6208,
    ),
    _RegionAnchor('Tiel', 'Gelderland', 'omroep_gelderland', 51.8869, 5.4281),
    // Zeeland
    _RegionAnchor('Middelburg', 'Zeeland', 'omroep_zeeland', 51.4988, 3.6109),
    _RegionAnchor('Goes', 'Zeeland', 'omroep_zeeland', 51.5042, 3.8889),
    _RegionAnchor('Terneuzen', 'Zeeland', 'omroep_zeeland', 51.3358, 3.8278),
    _RegionAnchor('Zierikzee', 'Zeeland', 'omroep_zeeland', 51.6497, 3.9164),
    // Noord-Brabant
    _RegionAnchor(
      'Eindhoven',
      'Noord-Brabant',
      'omroep_brabant',
      51.4416,
      5.4697,
    ),
    _RegionAnchor(
      'Tilburg',
      'Noord-Brabant',
      'omroep_brabant',
      51.5555,
      5.0913,
    ),
    _RegionAnchor('Breda', 'Noord-Brabant', 'omroep_brabant', 51.5719, 4.7683),
    _RegionAnchor(
      '’s-Hertogenbosch',
      'Noord-Brabant',
      'omroep_brabant',
      51.6978,
      5.3037,
    ),
    _RegionAnchor(
      'Roosendaal',
      'Noord-Brabant',
      'omroep_brabant',
      51.5308,
      4.4653,
    ),
    _RegionAnchor(
      'Helmond',
      'Noord-Brabant',
      'omroep_brabant',
      51.4792,
      5.6572,
    ),
    _RegionAnchor(
      'Bergen op Zoom',
      'Noord-Brabant',
      'omroep_brabant',
      51.4946,
      4.2872,
    ),
    // Limburg
    _RegionAnchor('Maastricht', 'Limburg', 'l1_radio', 50.8514, 5.6910),
    _RegionAnchor('Venlo', 'Limburg', 'l1_radio', 51.3704, 6.1724),
    _RegionAnchor('Roermond', 'Limburg', 'l1_radio', 51.1942, 5.9875),
    _RegionAnchor('Heerlen', 'Limburg', 'l1_radio', 50.8882, 5.9795),
    _RegionAnchor('Weert', 'Limburg', 'l1_radio', 51.2517, 5.7069),
    _RegionAnchor('Venray', 'Limburg', 'l1_radio', 51.5258, 5.9747),
  ];

  /// Bepaalt 100% offline de dichtstbijzijnde Nederlandse regio en regionale
  /// rampenzender op basis van GPS-coördinaten.
  static DetectedRadioRegion detectByLocation(double lat, double lng) {
    final cosLat = math.cos(lat * math.pi / 180.0);
    var best = _regionAnchors.first;
    var bestDistSq = double.infinity;
    for (final anchor in _regionAnchors) {
      final dLat = anchor.lat - lat;
      final dLng = (anchor.lng - lng) * cosLat;
      final distSq = dLat * dLat + dLng * dLng;
      if (distSq < bestDistSq) {
        bestDistSq = distSq;
        best = anchor;
      }
    }
    return DetectedRadioRegion(
      station: byId(best.stationId) ?? byId('rtv_utrecht')!,
      provinceName: best.province,
      nearestCity: best.city,
    );
  }

  /// Vindt de dichtstbijzijnde zender op de FM-band (87.5 – 108.0 MHz).
  static EmergencyRadioStation nearestOnFmBand(double mhz) {
    final stations = fmTunerStations;
    var best = stations.first;
    var bestDiff = (best.primaryFmMhz! - mhz).abs();
    for (final s in stations.skip(1)) {
      final diff = (s.primaryFmMhz! - mhz).abs();
      if (diff < bestDiff) {
        best = s;
        bestDiff = diff;
      }
    }
    return best;
  }
}
