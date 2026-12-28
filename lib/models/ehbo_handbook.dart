import 'package:material_ui/material_ui.dart';

/// Urgentieniveau van een onderwerp in het PARAAT. EHBO Noodhandboek.
enum EhboUrgency {
  kritiek('kritiek', 'Kritiek', 0, Icons.crisis_alert_rounded),
  hoog('hoog', 'Hoog', 1, Icons.priority_high_rounded),
  middel('middel', 'Middel', 2, Icons.warning_amber_rounded),
  laag('laag', 'Laag', 3, Icons.info_outline_rounded);

  const EhboUrgency(this.id, this.label, this.rank, this.icon);

  final String id;
  final String label;
  final int rank;
  final IconData icon;

  Color colorFor(ColorScheme scheme) => switch (this) {
    EhboUrgency.kritiek => scheme.error,
    EhboUrgency.hoog => scheme.secondary,
    EhboUrgency.middel => scheme.tertiary,
    EhboUrgency.laag => scheme.primary,
  };

  Color onColorFor(ColorScheme scheme) => switch (this) {
    EhboUrgency.kritiek => scheme.onError,
    EhboUrgency.hoog => scheme.onSecondary,
    EhboUrgency.middel => scheme.onTertiary,
    EhboUrgency.laag => scheme.onPrimary,
  };

  static EhboUrgency fromJson(String? raw) {
    final normalized = (raw ?? '').trim().toLowerCase();
    for (final value in EhboUrgency.values) {
      if (value.id == normalized) return value;
    }
    return EhboUrgency.middel;
  }
}

/// Eén eerste-hulponderwerp met acute richtlijnen (NREH 2026) én langdurige
/// noodzorg wanneer professionele hulp uitblijft (Where There Is No Doctor).
class EhboTopic {
  const EhboTopic({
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
  });

  final String id;
  final String title;
  final EhboUrgency urgency;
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

  bool get isCritical => urgency == EhboUrgency.kritiek;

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

  factory EhboTopic.fromJson(
    Map<String, dynamic> json, {
    required String categoryId,
    required String categoryName,
  }) {
    List<String> stringList(String key) =>
        (json[key] as List<dynamic>? ?? const [])
            .map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toList(growable: false);

    return EhboTopic(
      id: json['id'] as String? ?? '',
      title: json['titel'] as String? ?? '',
      urgency: EhboUrgency.fromJson(json['urgentie'] as String?),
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
    );
  }
}

/// Eén van de 8 hoofdstukken in het PARAAT. EHBO Noodhandboek.
class EhboCategory {
  const EhboCategory({
    required this.id,
    required this.name,
    required this.batchNumber,
    required this.version,
    required this.topics,
  });

  final String id;
  final String name;
  final int batchNumber;
  final String version;
  final List<EhboTopic> topics;

  int get criticalCount =>
      topics.where((t) => t.urgency == EhboUrgency.kritiek).length;

  IconData get icon => switch (id) {
    'basis_veiligheid_mentaal' => Icons.health_and_safety_rounded,
    'levensbedreigend_vitale_functies' => Icons.monitor_heart_rounded,
    'bewustzijn_neurologisch' => Icons.psychology_rounded,
    'wonden_brandwonden' => Icons.healing_rounded,
    'bewegingsapparaat_aangezicht' => Icons.accessibility_new_rounded,
    'omgeving_stoffen_natuur' => Icons.eco_rounded,
    'ziekte_uitdroging_zwangerschap' => Icons.medical_services_rounded,
    'langdurige_noodsituatie_overlevingszorg' => Icons.backpack_rounded,
    _ => Icons.medical_information_rounded,
  };

  Color accentColorFor(ColorScheme scheme) => switch (id) {
    'levensbedreigend_vitale_functies' => scheme.error,
    'bewustzijn_neurologisch' || 'wonden_brandwonden' => scheme.secondary,
    'omgeving_stoffen_natuur' ||
    'langdurige_noodsituatie_overlevingszorg' => scheme.tertiary,
    _ => scheme.primary,
  };

  factory EhboCategory.fromJson(Map<String, dynamic> json) {
    final id = json['categorie_id'] as String? ?? '';
    final name = json['categorie_naam'] as String? ?? '';
    final rawTopics = json['onderwerpen'] as List<dynamic>? ?? const [];
    final topics = rawTopics
        .map(
          (e) => EhboTopic.fromJson(
            e as Map<String, dynamic>,
            categoryId: id,
            categoryName: name,
          ),
        )
        .toList(growable: false);
    return EhboCategory(
      id: id,
      name: name,
      batchNumber: (json['batch_nummer'] as num?)?.toInt() ?? 0,
      version: json['versie'] as String? ?? '1.0',
      topics: topics,
    );
  }
}

/// Totaalmodel voor `assets/handbook/paraat_handboek.json`.
class EhboHandbook {
  const EhboHandbook({
    required this.app,
    required this.title,
    required this.version,
    required this.sourcesOverview,
    required this.disclaimer,
    required this.categories,
  });

  final String app;
  final String title;
  final String version;
  final List<String> sourcesOverview;
  final String disclaimer;
  final List<EhboCategory> categories;

  static const _featuredSpoedIds = <String>[
    'reanimeren_volwassenen',
    'levensbedreigend_bloedverlies',
    'bedreigde_luchtweg_en_verstikking',
    'stoornis_in_het_bewustzijn',
    'shock',
    'allergische_reactie_anafylaxie',
  ];

  List<EhboTopic> get allTopics => [
    for (final cat in categories) ...cat.topics,
  ];

  int get totalTopicCount =>
      categories.fold<int>(0, (sum, c) => sum + c.topics.length);

  EhboTopic? topicById(String id) {
    for (final cat in categories) {
      for (final topic in cat.topics) {
        if (topic.id == id) return topic;
      }
    }
    return null;
  }

  /// Meest kritieke levensreddende EHBO-onderwerpen voor 'Direct handelen (Spoed)'.
  List<EhboTopic> get featuredUrgentTopics {
    final picked = <EhboTopic>[];
    for (final id in _featuredSpoedIds) {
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

  /// Zoekt offline door alle 65 onderwerpen op titel, zoektermen en inhoud.
  List<EhboTopic> search(String rawQuery, {EhboUrgency? urgencyFilter}) {
    final query = rawQuery.trim().toLowerCase();
    final scored = <({EhboTopic topic, int score})>[];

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

  factory EhboHandbook.fromJson(Map<String, dynamic> json) {
    final rawCats = json['categorieen'] as List<dynamic>? ?? const [];
    final categories = rawCats
        .map((e) => EhboCategory.fromJson(e as Map<String, dynamic>))
        .toList(growable: false);
    categories.sort((a, b) => a.batchNumber.compareTo(b.batchNumber));

    return EhboHandbook(
      app: json['app'] as String? ?? 'PARAAT.',
      title: json['titel'] as String? ?? 'PARAAT. Noodhandboek Eerste Hulp',
      version: json['versie'] as String? ?? '1.0',
      sourcesOverview: (json['bronnen_overzicht'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(growable: false),
      disclaimer: (json['disclaimer'] as String? ?? '').trim(),
      categories: categories,
    );
  }
}
