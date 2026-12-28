import 'package:material_ui/material_ui.dart';

/// Standaard helper om alle modal bottom sheets in PARAAT op een uniforme,
/// overflow-vrije manier te openen.
///
/// Gebruik in de `builder` bij voorkeur [ParaatBottomSheetFrame] zodat:
/// - de sheet altijd de **minimale verticale ruimte** inneemt;
/// - lange inhoud automatisch **scrollbaar** wordt (nooit overflow, ook bij toetsenbord of landscape);
/// - de drag handle gecentreerd bovenaan staat met de **sluitknop (X)** netjes rechts ervan op één lijn.
Future<T?> showParaatModalBottomSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: false,
    builder: builder,
  );
}

/// Herbruikbare template-wrapper voor alle PARAAT modal bottom sheets.
class ParaatBottomSheetFrame extends StatelessWidget {
  const ParaatBottomSheetFrame({
    super.key,
    required this.body,
    this.title,
    this.subtitle,
    this.icon,
    this.header,
    this.footer,
    this.maxHeightFraction = 0.9,
    this.contentPadding = const EdgeInsets.fromLTRB(20, 4, 20, 20),
  });

  final Widget body;
  final String? title;
  final String? subtitle;
  final IconData? icon;
  final Widget? header;
  final Widget? footer;
  final double maxHeightFraction;
  final EdgeInsetsGeometry contentPadding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final viewInsetsBottom = MediaQuery.viewInsetsOf(context).bottom;
    final screenHeight = MediaQuery.sizeOf(context).height;
    final maxHeight = (screenHeight - viewInsetsBottom) * maxHeightFraction;

    final resolvedHeader =
        header ??
        (title != null
            ? Row(
                crossAxisAlignment: subtitle != null
                    ? CrossAxisAlignment.start
                    : CrossAxisAlignment.center,
                children: [
                  if (icon != null) ...[
                    Icon(icon, color: scheme.primary, size: 26),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title!,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (subtitle != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            subtitle!,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              )
            : null);

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(bottom: viewInsetsBottom),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: maxHeight > 160 ? maxHeight : screenHeight * 0.9,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Bovenbalk: gecentreerde Material 3 drag handle met sluitknop (X) rechts op dezelfde lijn
              SizedBox(
                height: 44,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: scheme.onSurfaceVariant.withValues(alpha: 0.4),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    Positioned(
                      right: 8,
                      child: IconButton(
                        tooltip: 'Sluiten',
                        visualDensity: VisualDensity.compact,
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ),
                  ],
                ),
              ),
              if (resolvedHeader != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                  child: resolvedHeader,
                ),
              Flexible(
                child: SingleChildScrollView(
                  padding: contentPadding,
                  child: body,
                ),
              ),
              if (footer != null) ...[
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                  child: footer,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
