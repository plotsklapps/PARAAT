import 'package:material_ui/material_ui.dart';

import '../constants/app_constants.dart';
import '../state/ikredme_scope.dart';

/// Vaste Home-knop rechtsboven in de AppBar (hoofdscherm én subpagina's) die
/// met één tik vanuit de hele app teruggaat naar de Startpagina.
class IkRedMeHomeActionButton extends StatelessWidget {
  const IkRedMeHomeActionButton({super.key});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Naar Start',
      onPressed: () {
        final scope = IkRedMeScope.maybeRead(context);
        scope?.navigation.selectTab(IkRedMeTab.start.index);
        Navigator.of(context).popUntil((route) => route.isFirst);
      },
      icon: const Icon(Icons.home_rounded),
    );
  }
}
