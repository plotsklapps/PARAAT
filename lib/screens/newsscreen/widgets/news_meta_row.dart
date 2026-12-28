import 'package:material_ui/material_ui.dart';

class NewsMetaRow extends StatelessWidget {
  const NewsMetaRow({
    super.key,
    required this.sourceLabel,
    required this.formattedDate,
  });

  final String sourceLabel;
  final String formattedDate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Row(
      children: [
        Icon(Icons.public_rounded, size: 13, color: scheme.primary),
        const SizedBox(width: 5),
        Expanded(
          child: Text(
            formattedDate.isNotEmpty
                ? '$sourceLabel • $formattedDate'
                : sourceLabel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
