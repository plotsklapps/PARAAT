import 'package:material_ui/material_ui.dart';

/// Gecentreerde, responsive paginabreedte-container voor overzichtspagina's.
class IkRedMePageContainer extends StatelessWidget {
  const IkRedMePageContainer({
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
