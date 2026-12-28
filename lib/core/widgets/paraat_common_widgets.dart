import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../constants/app_constants.dart';

/// Centrale, thema-aangepaste statuskleur voor expliciet groene "OK / Code Groen /
/// Op koers"-indicatoren (met hoog contrast in zowel licht als donker thema).
Color paraatSuccessColor(ColorScheme scheme) =>
    scheme.brightness == Brightness.dark
    ? const Color(0xFF4CAF50)
    : const Color(0xFF2E7D32);

/// Toont een korte melding en vervangt een eventuele vorige SnackBar.
void showParaatSnackBar(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Vaste Home-knop rechtsboven in de AppBar (hoofdscherm én subpagina's) die
/// met één tik vanuit de hele app teruggaat naar de Startpagina.
class ParaatHomeActionButton extends StatelessWidget {
  const ParaatHomeActionButton({super.key});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Naar Start',
      onPressed: () {
        final scope = ParaatScope.maybeOf(context);
        scope?.selectNavIndex(ParaatTab.start.index);
        Navigator.of(context).popUntil((route) => route.isFirst);
      },
      icon: const Icon(Icons.home_rounded),
    );
  }
}

/// Opent een nieuwe pagina met standaard `MaterialPageRoute`.
Future<T?> pushParaatPage<T>(BuildContext context, Widget page) {
  return Navigator.of(context)
      .push<T>(MaterialPageRoute<T>(builder: (_) => page));
}

/// Gecentreerde, responsive paginabreedte-container voor overzichtspagina's.
class ParaatPageContainer extends StatelessWidget {
  const ParaatPageContainer({
    super.key,
    required this.child,
    this.maxWidth = 960,
  });

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}

/// Gedeelde sectiekop met icoon en vette titel.
class ParaatSectionHeader extends StatelessWidget {
  const ParaatSectionHeader({
    super.key,
    required this.icon,
    required this.title,
    this.iconColor,
  });

  final IconData icon;
  final String title;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Icon(icon, color: iconColor ?? theme.colorScheme.primary),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }
}

/// Herbruikbare gekleurde hero-kaart bovenaan categorie-, kennisbank- en noodplanpagina's.
class ParaatHeroCard extends StatelessWidget {
  const ParaatHeroCard({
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
    return Card(
      color: color.withValues(alpha: 0.12),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, size: 30, color: color),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Compacte Material 3 spinner voor in knoppen, chips en icon-buttons.
class ParaatButtonSpinner extends StatelessWidget {
  const ParaatButtonSpinner({
    super.key,
    this.size = 18,
    this.strokeWidth = 2.2,
    this.color,
  });

  final double size;
  final double strokeWidth;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CircularProgressIndicator(strokeWidth: strokeWidth, color: color),
    );
  }
}

/// Gecentreerde Material 3 laadstatus met duidelijke toelichting.
class ParaatLoadingView extends StatelessWidget {
  const ParaatLoadingView({super.key, required this.message, this.textColor});

  final String message;
  final Color? textColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 14),
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: textColor ?? theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Inline Material 3 laadstrook met spinner en contextuele melding.
class ParaatInlineLoadingBanner extends StatelessWidget {
  const ParaatInlineLoadingBanner({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: scheme.primaryContainer.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ParaatButtonSpinner(size: 16, color: scheme.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurface,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Statuspill voor live / offline verbindingsstatus in de AppBar en op het startscherm.
class OnlineStatusBadge extends StatelessWidget {
  const OnlineStatusBadge({
    super.key,
    required this.isOnline,
    required this.label,
    this.isLoading = false,
    this.onTap,
    this.padding = const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
  });

  final bool? isOnline;
  final String label;
  final bool isLoading;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final offline = isOnline == false;

    final badge = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isLoading)
            ParaatButtonSpinner(size: 13, strokeWidth: 2, color: scheme.primary)
          else
            Icon(
              offline ? Icons.cloud_off_rounded : Icons.cloud_done_rounded,
              size: 14,
              color: offline ? scheme.error : paraatSuccessColor(scheme),
            ),
          const SizedBox(width: 6),
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: onTap != null ? scheme.onSurfaceVariant : null,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );

    if (onTap == null) return badge;
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: badge,
    );
  }
}
