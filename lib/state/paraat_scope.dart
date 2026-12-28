import 'package:material_ui/material_ui.dart';

import 'paraat_app_state.dart';

/// Native Flutter [InheritedNotifier] voor toegang tot [ParaatAppState] en zijn
/// domein-controllers door de hele widget-tree.
class ParaatScope extends InheritedNotifier<ParaatAppState> {
  const ParaatScope({
    super.key,
    required ParaatAppState state,
    required super.child,
  }) : super(notifier: state);

  /// Abonneert de widget op wijzigingen van [ParaatAppState].
  static ParaatAppState? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ParaatScope>()?.notifier;

  /// Abonneert de widget op wijzigingen van [ParaatAppState].
  static ParaatAppState of(BuildContext context) {
    final notifier = maybeOf(context);
    assert(notifier != null, 'ParaatScope niet gevonden in widget tree');
    return notifier!;
  }

  /// Leest [ParaatAppState] eenmalig zonder herbouw-abonnement (ideaal voor
  /// callbacks zoals `onPressed` of `ListenableBuilder` op 1 sub-controller).
  static ParaatAppState? maybeRead(BuildContext context) =>
      context.getInheritedWidgetOfExactType<ParaatScope>()?.notifier;

  static ParaatAppState read(BuildContext context) {
    final notifier = maybeRead(context);
    assert(notifier != null, 'ParaatScope niet gevonden in widget tree');
    return notifier!;
  }
}
