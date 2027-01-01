import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/ikredme_handbook.dart';

/// Laadt en beheert de offline IkRedMe-handboeken (EHBO en Overleven) uit
/// `assets/handbook/`.
class HandbookController extends ChangeNotifier {
  HandbookController({Future<String> Function(String key)? assetLoader})
    : _assetLoader = assetLoader ?? rootBundle.loadString;

  final Future<String> Function(String key) _assetLoader;

  final Map<HandbookKind, IkRedMeHandbook> _handbooks = {};
  final Map<HandbookKind, String> _errors = {};
  bool _isLoading = false;

  bool get isLoading => _isLoading;

  IkRedMeHandbook? get ehbo => _handbooks[HandbookKind.ehbo];
  IkRedMeHandbook? get overleven => _handbooks[HandbookKind.overleven];
  IkRedMeHandbook? byKind(HandbookKind kind) => _handbooks[kind];

  bool isLoaded(HandbookKind kind) => _handbooks.containsKey(kind);
  String? errorFor(HandbookKind kind) => _errors[kind];

  List<HandbookTopic> get allTopics => [
    for (final kind in HandbookKind.values)
      ...(_handbooks[kind]?.allTopics ?? const <HandbookTopic>[]),
  ];

  /// Meest kritieke onderwerpen uit zowel EHBO als Overleven voor Start.
  List<HandbookTopic> get featuredUrgentTopics => [
    ...(ehbo?.featuredUrgentTopics ?? const <HandbookTopic>[]),
    ...(overleven?.featuredUrgentTopics ?? const <HandbookTopic>[]),
  ];

  Future<void> initialize() async {
    if (_isLoading) return;
    _isLoading = true;
    _errors.clear();
    notifyListeners();

    await Future.wait([
      for (final kind in HandbookKind.values) _loadKind(kind),
    ]);

    _isLoading = false;
    notifyListeners();
  }

  Future<void> _loadKind(HandbookKind kind) async {
    try {
      final raw = await _assetLoader(kind.assetPath);
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      _handbooks[kind] = IkRedMeHandbook.fromJson(decoded, kind: kind);
    } catch (_) {
      _handbooks.remove(kind);
      _errors[kind] =
          'Het ${kind.shortLabel}-handboek is niet beschikbaar in deze build.';
    }
  }

  List<HandbookTopic> search(
    HandbookKind kind,
    String query, {
    HandbookUrgency? urgencyFilter,
  }) {
    final hb = _handbooks[kind];
    if (hb == null) return const [];
    return hb.search(query, urgencyFilter: urgencyFilter);
  }

  /// Doorzoekt alle geladen handboeken samen, gesorteerd op relevantie en urgentie.
  List<HandbookTopic> searchAll(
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
}
