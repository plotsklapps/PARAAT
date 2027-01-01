import 'package:material_ui/material_ui.dart';

import 'ikredme_category.dart';

/// Welk offline IkRedMe-handboek dit betreft.
enum HandbookKind {
  ehbo(
    assetPath: 'assets/handbook/ikredme_handboek.json',
    tabTitle: 'Eerste Hulp (EHBO)',
    shortLabel: 'EHBO',
    searchHint:
        'Zoek op klacht of letsel (bijv. reanimatie, bloeding, beet)...',
    doThisSubtitle: 'Directe eerste hulp (stappenplan)',
    whenHelpUnavailableSubtitle: 'Noodzorg wanneer 112 of arts onbereikbaar is',
    icon: Icons.medical_services_rounded,
    searchCategory: IkRedMeCategory.ehbo,
    featuredUrgentIds: [
      'reanimeren_volwassenen',
      'levensbedreigend_bloedverlies',
      'bedreigde_luchtweg_en_verstikking',
      'stoornis_in_het_bewustzijn',
      'shock',
      'allergische_reactie_anafylaxie',
    ],
  ),
  overleven(
    assetPath: 'assets/handbook/ikredme_overleven.json',
    tabTitle: 'Overleven & Noodsituaties',
    shortLabel: 'Overleven',
    searchHint: 'Zoek op noodsituatie of techniek (bijv. brand, water, stroom, schuilen)...',
    doThisSubtitle: 'Direct handelen (stappenplan)',
    whenHelpUnavailableSubtitle:
        'Zelfredzaamheid bij langdurige uitval of crisis',
    icon: Icons.forest_rounded,
    searchCategory: IkRedMeCategory.survival,
    featuredUrgentIds: [
      'brand_in_huis',
      'overstroming_en_hoog_water',
      'evacuatie_beslissen_en_uitvoeren',
      'luchtaanval_explosies_tweemurenregel',
      'water_zuiveren_koken_en_chemisch',
      'veilig_koken_verwarmen_koolmonoxide',
    ],
  );

  const HandbookKind({
    required this.assetPath,
    required this.tabTitle,
    required this.shortLabel,
    required this.searchHint,
    required this.doThisSubtitle,
    required this.whenHelpUnavailableSubtitle,
    required this.icon,
    required this.searchCategory,
    required this.featuredUrgentIds,
  });

  final String assetPath;
  final String tabTitle;
  final String shortLabel;
  final String searchHint;
  final String doThisSubtitle;
  final String whenHelpUnavailableSubtitle;
  final IconData icon;
  final IkRedMeCategory searchCategory;
  final List<String> featuredUrgentIds;

  Color heroAccentColor(ColorScheme scheme) => switch (this) {
    HandbookKind.ehbo => scheme.error,
    HandbookKind.overleven => scheme.tertiary,
  };
}

/// Urgentieniveau van een onderwerp in een IkRedMe-handboek.
enum HandbookUrgency {
  kritiek('kritiek', 'Kritiek', 0, Icons.crisis_alert_rounded),
  hoog('hoog', 'Hoog', 1, Icons.priority_high_rounded),
  middel('middel', 'Middel', 2, Icons.warning_amber_rounded),
  laag('laag', 'Laag', 3, Icons.info_outline_rounded);

  const HandbookUrgency(this.id, this.label, this.rank, this.icon);

  final String id;
  final String label;
  final int rank;
  final IconData icon;

  Color colorFor(ColorScheme scheme) => switch (this) {
    HandbookUrgency.kritiek => scheme.error,
    HandbookUrgency.hoog => scheme.secondary,
    HandbookUrgency.middel => scheme.tertiary,
    HandbookUrgency.laag => scheme.primary,
  };

  Color onColorFor(ColorScheme scheme) => switch (this) {
    HandbookUrgency.kritiek => scheme.onError,
    HandbookUrgency.hoog => scheme.onSecondary,
    HandbookUrgency.middel => scheme.onTertiary,
    HandbookUrgency.laag => scheme.onPrimary,
  };

  static HandbookUrgency fromJson(String? raw) {
    final normalized = (raw ?? '').trim().toLowerCase();
    for (final value in HandbookUrgency.values) {
      if (value.id == normalized) return value;
    }
    return HandbookUrgency.middel;
  }
}

/// Eén onderwerp uit een IkRedMe-handboek (EHBO of Overleven).
class HandbookTopic {
  const HandbookTopic({
    required this.kind,
    required this.id,
    required this.title,
    required this.urgency,
    required this.searchTerms,
    required this.exampleScenario,
    required this.doThis,
    required this.whenHelpIsUnavailable,
    required this.doNot,
    required this.tips,
    required this.watchOut,
    required this.sources,
    required this.categoryId,
    required this.categoryName,
    this.illustrationId,
    this.illustrationDescription,
  });

  final HandbookKind kind;
  final String id;
  final String title;
  final HandbookUrgency urgency;
  final List<String> searchTerms;
  final String exampleScenario;
  final List<String> doThis;
  final List<String> whenHelpIsUnavailable;
  final List<String> doNot;
  final List<String> tips;
  final List<String> watchOut;
  final List<String> sources;
  final String categoryId;
  final String categoryName;
  final String? illustrationId;
  final String? illustrationDescription;

  bool get isCritical => urgency == HandbookUrgency.kritiek;

  /// Geeft een relevantiescore terug (>0 bij match, 0 bij geen match).
  int matchScore(String lowerQuery) {
    if (lowerQuery.isEmpty) return 1;
    final lowerTitle = title.toLowerCase();
    if (lowerTitle == lowerQuery) return 100;
    if (lowerTitle.contains(lowerQuery)) return 80;
    for (final term in searchTerms) {
      final lowerTerm = term.toLowerCase();
      if (lowerTerm == lowerQuery) return 70;
      if (lowerTerm.contains(lowerQuery)) return 50;
    }
    if (categoryName.toLowerCase().contains(lowerQuery)) return 35;
    if (exampleScenario.toLowerCase().contains(lowerQuery)) return 25;
    if (doThis.any((s) => s.toLowerCase().contains(lowerQuery)) ||
        whenHelpIsUnavailable.any(
          (s) => s.toLowerCase().contains(lowerQuery),
        ) ||
        doNot.any((s) => s.toLowerCase().contains(lowerQuery)) ||
        watchOut.any((s) => s.toLowerCase().contains(lowerQuery)) ||
        tips.any((s) => s.toLowerCase().contains(lowerQuery))) {
      return 15;
    }
    return 0;
  }

  bool matchesQuery(String lowerQuery) => matchScore(lowerQuery) > 0;

  factory HandbookTopic.fromJson(
    Map<String, dynamic> json, {
    required HandbookKind kind,
    required String categoryId,
    required String categoryName,
  }) {
    List<String> stringList(String key) =>
        (json[key] as List<dynamic>? ?? const [])
            .map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toList(growable: false);

    String? optionalString(String key) {
      final raw = json[key];
      if (raw is! String) return null;
      final trimmed = raw.trim();
      return trimmed.isEmpty ? null : trimmed;
    }

    return HandbookTopic(
      kind: kind,
      id: json['id'] as String? ?? '',
      title: json['titel'] as String? ?? '',
      urgency: HandbookUrgency.fromJson(json['urgentie'] as String?),
      searchTerms: stringList('zoektermen'),
      exampleScenario: (json['voorbeeldsituatie'] as String? ?? '').trim(),
      doThis: stringList('doe_dit'),
      whenHelpIsUnavailable: stringList('als_hulp_uitblijft'),
      doNot: stringList('doe_dit_niet'),
      tips: stringList('tips'),
      watchOut: stringList('let_op'),
      sources: stringList('bronnen'),
      categoryId: categoryId,
      categoryName: categoryName,
      illustrationId: optionalString('illustratie_id'),
      illustrationDescription: optionalString('illustratie_omschrijving'),
    );
  }
}

/// Eén hoofdstuk in een IkRedMe-handboek.
class HandbookCategory {
  const HandbookCategory({
    required this.kind,
    required this.id,
    required this.name,
    required this.batchNumber,
    required this.version,
    required this.topics,
  });

  final HandbookKind kind;
  final String id;
  final String name;
  final int batchNumber;
  final String version;
  final List<HandbookTopic> topics;

  int get criticalCount =>
      topics.where((t) => t.urgency == HandbookUrgency.kritiek).length;

  IconData get icon => switch (id) {
    // EHBO hoofdstukken
    'basis_veiligheid_mentaal' => Icons.health_and_safety_rounded,
    'levensbedreigend_vitale_functies' => Icons.monitor_heart_rounded,
    'bewustzijn_neurologisch' => Icons.psychology_rounded,
    'wonden_brandwonden' => Icons.healing_rounded,
    'bewegingsapparaat_aangezicht' => Icons.accessibility_new_rounded,
    'omgeving_stoffen_natuur' => Icons.eco_rounded,
    'ziekte_uitdroging_zwangerschap' => Icons.medical_services_rounded,
    'langdurige_noodsituatie_overlevingszorg' => Icons.backpack_rounded,
    // Overleven hoofdstukken
    'voorbereiding_noodpakket_evacuatie' => Icons.backpack_rounded,
    'alarmering_communicatie_informatie' => Icons.campaign_rounded,
    'schuilen_oorlog_extreme_dreigingen' => Icons.shield_rounded,
    'warmte_licht_koken_vuur' => Icons.local_fire_department_rounded,
    'water_vinden_filteren_zuiveren' => Icons.water_drop_rounded,
    'voedsel_conserveren_buiten' => Icons.restaurant_rounded,
    'onderkomen_knopen_orientatie' => Icons.explore_rounded,
    'mentale_weerbaarheid_hygiene_terugkeer' => Icons.psychology_rounded,
    _ => kind.icon,
  };

  Color accentColorFor(ColorScheme scheme) => switch (id) {
    'levensbedreigend_vitale_functies' ||
    'schuilen_oorlog_extreme_dreigingen' => scheme.error,
    'bewustzijn_neurologisch' ||
    'wonden_brandwonden' ||
    'alarmering_communicatie_informatie' ||
    'warmte_licht_koken_vuur' => scheme.secondary,
    'omgeving_stoffen_natuur' ||
    'langdurige_noodsituatie_overlevingszorg' ||
    'water_vinden_filteren_zuiveren' ||
    'onderkomen_knopen_orientatie' => scheme.tertiary,
    _ => scheme.primary,
  };

  factory HandbookCategory.fromJson(
    Map<String, dynamic> json, {
    required HandbookKind kind,
  }) {
    final id = json['categorie_id'] as String? ?? '';
    final name = json['categorie_naam'] as String? ?? '';
    final rawTopics = json['onderwerpen'] as List<dynamic>? ?? const [];
    final topics = rawTopics
        .map(
          (e) => HandbookTopic.fromJson(
            e as Map<String, dynamic>,
            kind: kind,
            categoryId: id,
            categoryName: name,
          ),
        )
        .toList(growable: false);
    return HandbookCategory(
      kind: kind,
      id: id,
      name: name,
      batchNumber: (json['batch_nummer'] as num?)?.toInt() ?? 0,
      version: json['versie'] as String? ?? '1.0',
      topics: topics,
    );
  }
}

/// Generiek totaalmodel voor elk IkRedMe-handboek JSON-bestand.
class IkRedMeHandbook {
  const IkRedMeHandbook({
    required this.kind,
    required this.app,
    required this.title,
    required this.version,
    required this.sourcesOverview,
    required this.disclaimer,
    required this.categories,
  });

  final HandbookKind kind;
  final String app;
  final String title;
  final String version;
  final List<String> sourcesOverview;
  final String disclaimer;
  final List<HandbookCategory> categories;

  List<HandbookTopic> get allTopics => [
    for (final cat in categories) ...cat.topics,
  ];

  int get totalTopicCount =>
      categories.fold<int>(0, (sum, c) => sum + c.topics.length);

  HandbookTopic? topicById(String id) {
    for (final cat in categories) {
      for (final topic in cat.topics) {
        if (topic.id == id) return topic;
      }
    }
    return null;
  }

  /// Meest kritieke onderwerpen van dit handboek voor 'Direct handelen (Spoed)'.
  List<HandbookTopic> get featuredUrgentTopics {
    final picked = <HandbookTopic>[];
    for (final id in kind.featuredUrgentIds) {
      final topic = topicById(id);
      if (topic != null) picked.add(topic);
    }
    if (picked.length < 6) {
      for (final topic in allTopics) {
        if (topic.isCritical && !picked.any((p) => p.id == topic.id)) {
          picked.add(topic);
          if (picked.length >= 6) break;
        }
      }
    }
    return List.unmodifiable(picked);
  }

  /// Zoekt offline door alle onderwerpen van dit handboek.
  List<HandbookTopic> search(
    String rawQuery, {
    HandbookUrgency? urgencyFilter,
  }) {
    final query = rawQuery.trim().toLowerCase();
    final scored = <({HandbookTopic topic, int score})>[];

    for (final topic in allTopics) {
      if (urgencyFilter != null && topic.urgency != urgencyFilter) continue;
      final score = topic.matchScore(query);
      if (score > 0) {
        scored.add((topic: topic, score: score));
      }
    }

    scored.sort((a, b) {
      final scoreCmp = b.score.compareTo(a.score);
      if (scoreCmp != 0) return scoreCmp;
      return a.topic.urgency.rank.compareTo(b.topic.urgency.rank);
    });

    return scored.map((e) => e.topic).toList(growable: false);
  }

  factory IkRedMeHandbook.fromJson(
    Map<String, dynamic> json, {
    required HandbookKind kind,
  }) {
    final rawCats = json['categorieen'] as List<dynamic>? ?? const [];
    final categories = rawCats
        .map(
          (e) =>
              HandbookCategory.fromJson(e as Map<String, dynamic>, kind: kind),
        )
        .toList(growable: false);
    categories.sort((a, b) => a.batchNumber.compareTo(b.batchNumber));

    return IkRedMeHandbook(
      kind: kind,
      app: json['app'] as String? ?? 'IkRedMe',
      title: json['titel'] as String? ?? kind.tabTitle,
      version: json['versie'] as String? ?? '1.0',
      sourcesOverview: (json['bronnen_overzicht'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(growable: false),
      disclaimer: (json['disclaimer'] as String? ?? '').trim(),
      categories: categories,
    );
  }
}
