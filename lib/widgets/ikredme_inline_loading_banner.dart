import 'package:material_ui/material_ui.dart';

import 'ikredme_button_spinner.dart';

/// Inline Material 3 laadstrook met spinner en contextuele melding.
class IkRedMeInlineLoadingBanner extends StatelessWidget {
  const IkRedMeInlineLoadingBanner({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Card.filled(
      margin: EdgeInsets.zero,
      color: scheme.primaryContainer.withValues(alpha: 0.35),
      child: ListTile(
        dense: true,
        leading: IkRedMeButtonSpinner(size: 16, color: scheme.primary),
        title: Text(
          message,
          style: theme.textTheme.bodySmall?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
