import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/ehbo_handbook.dart';

/// Laadt en beheert het offline PARAAT. EHBO Noodhandboek uit
/// `assets/handbook/paraat_handboek.json`.
class HandbookController extends ChangeNotifier {
  HandbookController({
    Future<String> Function(String key)? assetLoader,
    this.assetPath = defaultAssetPath,
  }) : _assetLoader = assetLoader ?? rootBundle.loadString;

  static const String defaultAssetPath = 'assets/handbook/paraat_handboek.json';

  final Future<String> Function(String key) _assetLoader;
  final String assetPath;

  EhboHandbook? _handbook;
  bool _isLoading = false;
  String? _errorMessage;

  EhboHandbook? get handbook => _handbook;
  bool get isLoading => _isLoading;
  bool get isLoaded => _handbook != null;
  String? get errorMessage => _errorMessage;

  List<EhboCategory> get categories => _handbook?.categories ?? const [];
  List<EhboTopic> get allTopics => _handbook?.allTopics ?? const [];
  List<EhboTopic> get featuredUrgentTopics =>
      _handbook?.featuredUrgentTopics ?? const [];

  Future<void> initialize() async {
    if (_isLoading) return;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final raw = await _assetLoader(assetPath);
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      _handbook = EhboHandbook.fromJson(decoded);
    } catch (_) {
      _handbook = null;
      _errorMessage =
          'Het EHBO-noodhandboek is niet beschikbaar in deze build.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  List<EhboTopic> search(String query, {EhboUrgency? urgencyFilter}) {
    final hb = _handbook;
    if (hb == null) return const [];
    return hb.search(query, urgencyFilter: urgencyFilter);
  }
}
