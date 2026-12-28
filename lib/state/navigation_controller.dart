import 'package:flutter/foundation.dart';

import '../constants/app_constants.dart';
import '../models/nl_alert.dart';
import '../models/paraat_place.dart';

/// Beheert het actieve tabblad en eventuele diepe focus-verzoeken voor de kaart
/// (zoals springen naar een noodlocatie of een NL-Alert gebied).
class NavigationController extends ChangeNotifier {
  int _selectedIndex = ParaatTab.start.index;
  ParaatPlace? _focusedMapPlace;
  NlAlertItem? _focusedNlAlert;

  int get selectedIndex => _selectedIndex;
  ParaatPlace? get focusedMapPlace => _focusedMapPlace;
  NlAlertItem? get focusedNlAlert => _focusedNlAlert;

  void selectTab(int index) {
    if (_selectedIndex == index) return;
    _selectedIndex = index;
    notifyListeners();
  }

  void openPlaceOnMap(ParaatPlace place) {
    _focusedMapPlace = place;
    _focusedNlAlert = null;
    _selectedIndex = ParaatTab.kaarten.index;
    notifyListeners();
  }

  void clearFocusedMapPlace() {
    _focusedMapPlace = null;
  }

  void openNlAlertOnMap(NlAlertItem alert) {
    _focusedNlAlert = alert;
    _focusedMapPlace = null;
    _selectedIndex = ParaatTab.kaarten.index;
    notifyListeners();
  }

  void clearFocusedNlAlert() {
    _focusedNlAlert = null;
  }
}
