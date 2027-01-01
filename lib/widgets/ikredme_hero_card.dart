import 'package:material_ui/material_ui.dart';

/// Herbruikbare gekleurde hero-kaart bovenaan categorie-, kennisbank- en noodplanpagina's.
class IkRedMeHeroCard extends StatelessWidget {
  const IkRedMeHeroCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.accentColor,
  });

  final Color? accentColor;
  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final color = accentColor ?? scheme.primary;
    return Card.filled(
      color: color.withValues(alpha: 0.12),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 10,
        ),
        leading: CircleAvatar(
          radius: 24,
          backgroundColor: color.withValues(alpha: 0.18),
          foregroundColor: color,
          child: Icon(icon, size: 26),
        ),
        title: Text(
          title,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        subtitle: Text(subtitle, style: theme.textTheme.bodyMedium),
      ),
    );
  }
}
