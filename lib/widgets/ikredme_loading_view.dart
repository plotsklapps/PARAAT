import 'package:material_ui/material_ui.dart';

/// Gecentreerde Material 3 laadstatus met duidelijke toelichting.
class IkRedMeLoadingView extends StatelessWidget {
  const IkRedMeLoadingView({super.key, required this.message, this.textColor});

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
                color: textColor,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
