import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/noodplan_model.dart';

/// Beheert het persoonlijke 72-uurs noodplan en afgevinkte checklist-items.
class NoodplanController extends ChangeNotifier {
  static const _prefNoodplan = 'ikredme_noodplan_v1';
  static const _prefChecklist = 'ikredme_checklist_done';

  SharedPreferences? _prefs;
  PersonalEmergencyPlan _plan = const PersonalEmergencyPlan();
  Set<String> _completedChecklist = <String>{};

  PersonalEmergencyPlan get plan => _plan;

  bool isChecklistDone(String key) => _completedChecklist.contains(key);

  void loadFromPrefs(SharedPreferences prefs) {
    _prefs = prefs;
    _completedChecklist =
        (prefs.getStringList(_prefChecklist) ?? const <String>[]).toSet();

    final raw = prefs.getString(_prefNoodplan);
    if (raw != null && raw.isNotEmpty) {
      try {
        _plan = PersonalEmergencyPlan.fromJson(
          jsonDecode(raw) as Map<String, dynamic>,
        );
      } catch (_) {
        _plan = const PersonalEmergencyPlan();
      }
    } else {
      _plan = const PersonalEmergencyPlan();
    }
    notifyListeners();
  }

  Future<void> save(PersonalEmergencyPlan updated) async {
    _plan = updated;
    notifyListeners();
    final prefs = _prefs ??= await SharedPreferences.getInstance();
    await prefs.setString(_prefNoodplan, jsonEncode(_plan.toJson()));
  }

  Future<void> markKitCheckedToday() {
    return save(
      _plan.copyWith(lastKitCheckIso: DateTime.now().toIso8601String()),
    );
  }

  Future<void> toggleChecklistItem(String key) async {
    if (_completedChecklist.contains(key)) {
      _completedChecklist.remove(key);
    } else {
      _completedChecklist.add(key);
    }
    notifyListeners();
    final prefs = _prefs ??= await SharedPreferences.getInstance();
    await prefs.setStringList(_prefChecklist, _completedChecklist.toList());
  }
}
