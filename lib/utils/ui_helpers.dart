import 'package:material_ui/material_ui.dart';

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

/// Opent een nieuwe pagina met standaard `MaterialPageRoute`.
Future<T?> pushParaatPage<T>(BuildContext context, Widget page) {
  return Navigator.of(context)
      .push<T>(MaterialPageRoute<T>(builder: (_) => page));
}
