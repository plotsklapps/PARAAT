import 'package:material_ui/material_ui.dart';

import '../../../utils/ui_helpers.dart';
import '../../../widgets/paraat_button_spinner.dart';

enum UpdateItemStatus {
  checking,
  upToDate,
  updateAvailable,
  updating,
  done,
  error,
  unavailable,
}

class UpdateItemState {
  const UpdateItemState({
    required this.status,
    required this.subtitle,
    this.detail,
    this.progress,
  });

  final UpdateItemStatus status;
  final String subtitle;
  final String? detail;
  final double? progress;

  bool get needsUpdate =>
      status == UpdateItemStatus.updateAvailable ||
      status == UpdateItemStatus.error;

  bool get isCompleted =>
      status == UpdateItemStatus.upToDate || status == UpdateItemStatus.done;

  UpdateItemState copyWith({
    UpdateItemStatus? status,
    String? subtitle,
    String? detail,
    double? progress,
    bool clearDetail = false,
    bool clearProgress = false,
  }) {
    return UpdateItemState(
      status: status ?? this.status,
      subtitle: subtitle ?? this.subtitle,
      detail: clearDetail ? null : (detail ?? this.detail),
      progress: clearProgress ? null : (progress ?? this.progress),
    );
  }
}

class UpdateRowCard extends StatelessWidget {
  const UpdateRowCard({
    super.key,
    required this.icon,
    required this.title,
    required this.state,
  });

  final IconData icon;
  final String title;
  final UpdateItemState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final Widget statusLeading;
    final String statusTag;
    final Color? tagColor;

    switch (state.status) {
      case UpdateItemStatus.checking:
        statusLeading = const ParaatButtonSpinner(size: 18);
        statusTag = 'Controleren';
        tagColor = null;
      case UpdateItemStatus.updating:
        statusLeading = const ParaatButtonSpinner(size: 18);
        statusTag = 'Bezig...';
        tagColor = scheme.primary;
      case UpdateItemStatus.upToDate:
      case UpdateItemStatus.done:
        final okColor = paraatSuccessColor(scheme);
        statusLeading = Icon(
          Icons.check_circle_rounded,
          color: okColor,
          size: 22,
        );
        statusTag = state.status == UpdateItemStatus.done
            ? 'Bijgewerkt'
            : 'Actueel';
        tagColor = okColor;
      case UpdateItemStatus.updateAvailable:
        statusLeading = Icon(
          Icons.arrow_circle_down_rounded,
          color: scheme.primary,
          size: 22,
        );
        statusTag = 'Update klaar';
        tagColor = scheme.primary;
      case UpdateItemStatus.error:
        statusLeading = Icon(
          Icons.error_rounded,
          color: scheme.error,
          size: 22,
        );
        statusTag = 'Mislukt';
        tagColor = scheme.error;
      case UpdateItemStatus.unavailable:
        statusLeading = const Icon(
          Icons.remove_circle_outline_rounded,
          size: 20,
        );
        statusTag = 'Offline';
        tagColor = null;
    }

    return Card(
      color: state.status == UpdateItemStatus.updating
          ? scheme.primaryContainer.withValues(alpha: 0.25)
          : null,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(state.subtitle, style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    statusLeading,
                    const SizedBox(height: 2),
                    Text(
                      statusTag,
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: tagColor,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            if (state.detail != null) ...[
              const SizedBox(height: 6),
              Text(
                state.detail!,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: state.status == UpdateItemStatus.error
                      ? scheme.error
                      : scheme.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            if (state.status == UpdateItemStatus.updating) ...[
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  minHeight: 6,
                  value: state.progress,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
