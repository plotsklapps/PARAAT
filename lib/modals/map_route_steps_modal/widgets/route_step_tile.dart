import 'package:material_ui/material_ui.dart';

import '../../../models/routing_models.dart';

class RouteStepTile extends StatelessWidget {
  const RouteStepTile({super.key, required this.index, required this.step});

  final int index;
  final IkRedMeRouteStep step;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return ListTile(
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      leading: CircleAvatar(
        radius: 17,
        backgroundColor: scheme.surfaceContainerHigh,
        foregroundColor: scheme.primary,
        child: Icon(step.icon, size: 19),
      ),
      title: Text(
        '${index + 1}. ${step.instruction}',
        style: theme.textTheme.bodyMedium?.copyWith(
          fontWeight: FontWeight.w700,
        ),
      ),
      subtitle: step.roadName.isNotEmpty
          ? Text(step.roadName, style: theme.textTheme.bodySmall)
          : null,
      trailing: step.distanceMeters >= 5
          ? Text(
              step.distanceLabel,
              style: theme.textTheme.labelMedium?.copyWith(
                color: scheme.primary,
                fontWeight: FontWeight.w800,
              ),
            )
          : null,
    );
  }
}
