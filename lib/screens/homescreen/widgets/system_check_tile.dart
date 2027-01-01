import 'package:material_ui/material_ui.dart';

import '../../../utils/ui_helpers.dart';
import '../../../widgets/ikredme_button_spinner.dart';

enum CheckTileState { ok, warning, error, loading, neutral }

class SystemCheckTile extends StatelessWidget {
  const SystemCheckTile({
    super.key,
    required this.title,
    required this.statusText,
    required this.state,
    required this.leadingIcon,
    required this.tooltip,
    required this.onTap,
  });

  final String title;
  final String statusText;
  final CheckTileState state;
  final IconData leadingIcon;
  final String tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final successColor = ikRedMeSuccessColor(scheme);
    final isWarning = state == CheckTileState.warning;
    final isError = state == CheckTileState.error;
    final isHighlighted = isWarning || isError;

    final Color? tileBackground = isError
        ? scheme.error
        : (isWarning ? scheme.secondary : null);

    final Color borderColor = switch (state) {
      CheckTileState.ok => successColor.withValues(alpha: 0.65),
      CheckTileState.warning => scheme.secondary,
      CheckTileState.error => scheme.error,
      CheckTileState.loading => scheme.primary.withValues(alpha: 0.65),
      CheckTileState.neutral => scheme.outlineVariant,
    };

    final Color? leadingColor = switch (state) {
      CheckTileState.ok => successColor,
      CheckTileState.warning => scheme.onSecondary,
      CheckTileState.error => scheme.onError,
      CheckTileState.loading => scheme.primary,
      CheckTileState.neutral => null,
    };

    final Color? titleColor = isError
        ? scheme.onError
        : (isWarning ? scheme.onSecondary : null);

    final Color? subtitleColor = isError
        ? scheme.onError
        : (isWarning ? scheme.onSecondary : null);

    final Widget badgeWidget = switch (state) {
      CheckTileState.ok => Icon(
        Icons.check_circle_rounded,
        size: 16,
        color: successColor,
      ),
      CheckTileState.warning => Icon(
        Icons.warning_amber_rounded,
        size: 16,
        color: scheme.onSecondary,
      ),
      CheckTileState.error => Icon(
        Icons.error_rounded,
        size: 16,
        color: scheme.onError,
      ),
      CheckTileState.loading => const IkRedMeButtonSpinner(size: 14),
      CheckTileState.neutral => const Icon(
        Icons.radio_button_unchecked_rounded,
        size: 15,
      ),
    };

    return Tooltip(
      message: tooltip,
      child: Card.outlined(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        color: tileBackground,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: borderColor),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Icon(leadingIcon, size: 16, color: leadingColor),
                    const Spacer(),
                    badgeWidget,
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: titleColor,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  statusText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: subtitleColor,
                    fontWeight: isHighlighted
                        ? FontWeight.w700
                        : FontWeight.w600,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
