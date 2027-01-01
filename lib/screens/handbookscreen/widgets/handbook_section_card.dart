import 'package:material_ui/material_ui.dart';

/// Gestructureerde sectiekaart voor één blok uit een handboekonderwerp
/// (bijv. *Doe dit*, *Als hulp uitblijft*, *Doe dit NIET*, *Let op* of *Tips*).
class HandbookSectionCard extends StatelessWidget {
  const HandbookSectionCard({
    super.key,
    required this.title,
    required this.icon,
    required this.accentColor,
    required this.items,
    this.subtitle,
    this.numbered = false,
    this.tintBackground = false,
  });

  final String title;
  final String? subtitle;
  final IconData icon;
  final Color accentColor;
  final List<String> items;
  final bool numbered;
  final bool tintBackground;

  static final RegExp _leadingMarkerPattern = RegExp(
    r'^\s*(?:(?:\d+\s*[.)]|[-•*▪▸])\s+)+',
  );

  /// Verwijdert eventuele ingebakken lijstnummers of opsommingstekens aan het
  /// begin van een item zodat nooit dubbele nummers of bolletje+nummer ontstaan.
  static String cleanItemText(String raw) =>
      raw.trimLeft().replaceFirst(_leadingMarkerPattern, '').trimLeft();

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();

    final theme = Theme.of(context);

    return Card(
      margin: EdgeInsets.zero,
      color: tintBackground ? accentColor.withValues(alpha: 0.12) : null,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: accentColor, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(subtitle!, style: theme.textTheme.labelSmall),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            for (var i = 0; i < items.length; i++) ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (numbered)
                    CircleAvatar(
                      radius: 12,
                      backgroundColor: accentColor.withValues(alpha: 0.18),
                      foregroundColor: accentColor,
                      child: Text(
                        '${i + 1}',
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: accentColor,
                        ),
                      ),
                    )
                  else
                    Padding(
                      padding: const EdgeInsets.only(top: 7),
                      child: Icon(Icons.circle, size: 7, color: accentColor),
                    ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      cleanItemText(items[i]),
                      style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
                    ),
                  ),
                ],
              ),
              if (i < items.length - 1) const SizedBox(height: 10),
            ],
          ],
        ),
      ),
    );
  }
}
