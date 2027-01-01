import 'package:flutter/foundation.dart';

import '../constants/app_constants.dart';
import '../models/ikredme_place.dart';
import '../models/nl_alert.dart';

/// Beheert het actieve tabblad en eventuele diepe focus-verzoeken voor de kaart
/// (zoals springen naar een noodlocatie of een NL-Alert gebied).
class NavigationController extends ChangeNotifier {
  int _selectedIndex = IkRedMeTab.start.index;
  IkRedMePlace? _focusedMapPlace;
  NlAlertItem? _focusedNlAlert;

  int get selectedIndex => _selectedIndex;
  IkRedMePlace? get focusedMapPlace => _focusedMapPlace;
  NlAlertItem? get focusedNlAlert => _focusedNlAlert;

  void selectTab(int index) {
    if (_selectedIndex == index) return;
    _selectedIndex = index;
    notifyListeners();
  }

  void openPlaceOnMap(IkRedMePlace place) {
    _focusedMapPlace = place;
    _focusedNlAlert = null;
    _selectedIndex = IkRedMeTab.kaarten.index;
    notifyListeners();
  }

  void clearFocusedMapPlace() {
    _focusedMapPlace = null;
  }

  void openNlAlertOnMap(NlAlertItem alert) {
    _focusedNlAlert = alert;
    _focusedMapPlace = null;
    _selectedIndex = IkRedMeTab.kaarten.index;
    notifyListeners();
  }

  void clearFocusedNlAlert() {
    _focusedNlAlert = null;
  }
}
