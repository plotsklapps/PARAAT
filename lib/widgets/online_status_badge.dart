import 'package:material_ui/material_ui.dart';

import '../utils/ui_helpers.dart';
import 'ikredme_button_spinner.dart';

/// Standaard Material Chip voor live / offline verbindingsstatus.
class OnlineStatusBadge extends StatelessWidget {
  const OnlineStatusBadge({
    super.key,
    required this.isOnline,
    required this.label,
    this.isLoading = false,
    this.onTap,
    this.expand = false,
  });

  final bool? isOnline;
  final String label;
  final bool isLoading;
  final VoidCallback? onTap;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final offline = isOnline == false;

    final avatar = isLoading
        ? IkRedMeButtonSpinner(size: 14, strokeWidth: 2, color: scheme.primary)
        : Icon(
            offline ? Icons.cloud_off_rounded : Icons.cloud_done_rounded,
            size: 16,
            color: offline ? scheme.error : ikRedMeSuccessColor(scheme),
          );

    final labelWidget = expand
        ? SizedBox(
            width: double.infinity,
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: theme.textTheme.labelSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          )
        : Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          );

    if (onTap != null) {
      return ActionChip(
        avatar: avatar,
        label: labelWidget,
        visualDensity: VisualDensity.compact,
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        onPressed: onTap,
      );
    }

    return Chip(
      avatar: avatar,
      label: labelWidget,
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
  }
}
