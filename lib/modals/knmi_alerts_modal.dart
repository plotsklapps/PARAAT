import 'package:material_ui/material_ui.dart';

import '../models/knmi_alert.dart';
import '../state/paraat_app_state.dart';
import '../utils/formatters.dart';
import '../utils/ui_helpers.dart';
import 'paraat_bottom_sheet.dart';

Color knmiAlertColor(KnmiAlertLevel level, ColorScheme scheme) {
  return switch (level) {
    KnmiAlertLevel.green => paraatSuccessColor(scheme),
    KnmiAlertLevel.yellow => scheme.secondary,
    KnmiAlertLevel.orange => scheme.secondary,
    KnmiAlertLevel.red => scheme.error,
  };
}

Color knmiAlertOnColor(KnmiAlertLevel level, ColorScheme scheme) {
  return switch (level) {
    KnmiAlertLevel.green => scheme.onPrimary,
    KnmiAlertLevel.yellow => scheme.onSecondary,
    KnmiAlertLevel.orange => scheme.onSecondary,
    KnmiAlertLevel.red => scheme.onError,
  };
}

Future<void> showKnmiAlertsModal(
  BuildContext context, {
  required ParaatAppState appState,
}) {
  return showParaatModalBottomSheet<void>(
    context: context,
    builder: (sheetCtx) {
      return ListenableBuilder(
        listenable: appState.live,
        builder: (ctx, _) {
          final theme = Theme.of(ctx);
          final scheme = theme.colorScheme;
          final activeAlerts = appState.live.snapshot.knmiAlerts;
          final recentAlerts = appState.live.recentKnmiAlerts;
          final combined = recentAlerts.isNotEmpty
              ? recentAlerts
              : activeAlerts;

          return ParaatBottomSheetFrame(
            icon: Icons.thunderstorm_rounded,
            title: 'KNMI-weerwaarschuwingen',
            subtitle: 'Actuele en laatste 20 KNMI-meldingen in Nederland',
            body: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (combined.isEmpty)
                  Card(
                    color: paraatSuccessColor(scheme).withValues(alpha: 0.14),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.check_circle_rounded,
                            color: paraatSuccessColor(scheme),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Code Groen in heel Nederland',
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Er zijn op dit moment geen actieve KNMI-weerwaarschuwingen. '
                                  'Zodra het KNMI een waarschuwing uitgeeft, verschijnt die '
                                  'automatisch in dit overzicht (max. 20 meldingen lokaal bewaard).',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  for (final alert in combined.take(20)) ...[
                    Builder(
                      builder: (_) {
                        final isActive = activeAlerts.any(
                          (a) =>
                              a.title == alert.title &&
                              a.area == alert.area &&
                              a.validFrom == alert.validFrom,
                        );
                        final badgeColor = knmiAlertColor(alert.level, scheme);
                        final onBadgeColor = knmiAlertOnColor(
                          alert.level,
                          scheme,
                        );
                        final validUntilText = formatDutchDateTimeShort(
                          alert.validUntilAt,
                        );
                        return Card(
                          color: isActive
                              ? badgeColor.withValues(alpha: 0.16)
                              : null,
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Chip(
                                      visualDensity: VisualDensity.compact,
                                      materialTapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                      color: isActive
                                          ? WidgetStatePropertyAll(badgeColor)
                                          : null,
                                      label: Text(
                                        isActive ? 'ACTIEF' : 'RECENT',
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                              fontWeight: FontWeight.w800,
                                              color: isActive
                                                  ? onBadgeColor
                                                  : null,
                                            ),
                                      ),
                                    ),
                                    Chip(
                                      visualDensity: VisualDensity.compact,
                                      materialTapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                      color: WidgetStatePropertyAll(
                                        badgeColor.withValues(alpha: 0.22),
                                      ),
                                      label: Text(
                                        alert.level.label.toUpperCase(),
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                              fontWeight: FontWeight.w800,
                                            ),
                                      ),
                                    ),
                                    Text(
                                      alert.area,
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                    if (validUntilText.isNotEmpty)
                                      Text(
                                        '• t/m $validUntilText',
                                        style: theme.textTheme.labelSmall,
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  alert.title,
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                if (alert.summary.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    alert.summary,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      height: 1.4,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 8),
                  ],
              ],
            ),
          );
        },
      );
    },
  );
}
