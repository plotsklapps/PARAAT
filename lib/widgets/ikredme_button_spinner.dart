import 'package:material_ui/material_ui.dart';

/// Compacte Material 3 spinner voor in knoppen, chips en icon-buttons.
class IkRedMeButtonSpinner extends StatelessWidget {
  const IkRedMeButtonSpinner({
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
