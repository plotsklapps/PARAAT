import 'package:material_ui/material_ui.dart';

/// Rendert de gestructureerde tekst (tussenkopjes, opsommingen en alinea's)
/// van een offline NOS-nieuwsbericht met instelbare tekstschaling.
class StructuredArticleBody extends StatelessWidget {
  const StructuredArticleBody({
    super.key,
    required this.markdownBody,
    required this.textScale,
    required this.bodyStyle,
  });

  final String markdownBody;
  final double textScale;
  final TextStyle? bodyStyle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final headingStyle = theme.textTheme.titleMedium?.copyWith(
      fontSize: (theme.textTheme.titleMedium?.fontSize ?? 18) * textScale,
      fontWeight: FontWeight.w800,
      color: scheme.primary,
      height: 1.3,
    );

    final blocks = markdownBody
        .split('\n\n')
        .map((b) => b.trim())
        .where((b) => b.isNotEmpty)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final block in blocks)
          if (block.startsWith('## '))
            Padding(
              padding: const EdgeInsets.only(top: 10, bottom: 8),
              child: SelectableText(
                block.substring(3).trim(),
                style: headingStyle,
              ),
            )
          else if (block.startsWith('- '))
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final line in block.split('\n'))
                    if (line.trim().isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('•  ', style: bodyStyle),
                            Expanded(
                              child: SelectableText(
                                line.trim().replaceFirst(RegExp(r'^- '), ''),
                                style: bodyStyle,
                              ),
                            ),
                          ],
                        ),
                      ),
                ],
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: SelectableText(block, style: bodyStyle),
            ),
      ],
    );
  }
}
