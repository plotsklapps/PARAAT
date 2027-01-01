import 'package:material_ui/material_ui.dart';

import '../../../widgets/ikredme_button_spinner.dart';

class NewsImageBox extends StatelessWidget {
  const NewsImageBox({super.key, required this.provider});

  final ImageProvider provider;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(color: scheme.surfaceContainerHighest),
      child: Image(
        image: provider,
        fit: BoxFit.cover,
        frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
          if (wasSynchronouslyLoaded || frame != null) return child;
          return const Center(child: IkRedMeButtonSpinner(size: 18));
        },
        errorBuilder: (_, _, _) => const Center(
          child: Icon(Icons.image_not_supported_outlined, size: 24),
        ),
      ),
    );
  }
}
