import 'package:material_ui/material_ui.dart';

import '../../../models/ehbo_handbook.dart';

/// Compacte Material-chip voor het urgentieniveau van een EHBO-onderwerp.
class EhboUrgencyChip extends StatelessWidget {
  const EhboUrgencyChip({super.key, required this.urgency});

  final EhboUrgency urgency;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final bg = urgency.colorFor(scheme);
    final fg = urgency.onColorFor(scheme);

    return Chip(
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      color: WidgetStatePropertyAll(bg),
      side: BorderSide(color: bg),
      avatar: Icon(urgency.icon, size: 15, color: fg),
      label: Text(
        urgency.label.toUpperCase(),
        style: theme.textTheme.labelSmall?.copyWith(
          color: fg,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}
