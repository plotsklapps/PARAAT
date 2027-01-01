import 'package:material_ui/material_ui.dart';

import 'ikredme_app_state.dart';

/// Native Flutter [InheritedNotifier] voor toegang tot [IkRedMeAppState] en zijn
/// domein-controllers door de hele widget-tree.
class IkRedMeScope extends InheritedNotifier<IkRedMeAppState> {
  const IkRedMeScope({
    super.key,
    required IkRedMeAppState state,
    required super.child,
  }) : super(notifier: state);

  /// Abonneert de widget op wijzigingen van [IkRedMeAppState].
  static IkRedMeAppState? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<IkRedMeScope>()?.notifier;

  /// Abonneert de widget op wijzigingen van [IkRedMeAppState].
  static IkRedMeAppState of(BuildContext context) {
    final notifier = maybeOf(context);
    assert(notifier != null, 'IkRedMeScope niet gevonden in widget tree');
    return notifier!;
  }

  /// Leest [IkRedMeAppState] eenmalig zonder herbouw-abonnement (ideaal voor
  /// callbacks zoals `onPressed` of `ListenableBuilder` op 1 sub-controller).
  static IkRedMeAppState? maybeRead(BuildContext context) =>
      context.getInheritedWidgetOfExactType<IkRedMeScope>()?.notifier;

  static IkRedMeAppState read(BuildContext context) {
    final notifier = maybeRead(context);
    assert(notifier != null, 'IkRedMeScope niet gevonden in widget tree');
    return notifier!;
  }
}
