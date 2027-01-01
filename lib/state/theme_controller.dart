import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Beheert de lichte/donkere weergavemodus van IkRedMe via Flutter's native
/// [ValueNotifier].
class ThemeController extends ValueNotifier<ThemeMode> {
  ThemeController([super.value = ThemeMode.dark]);

  static const _prefThemeMode = 'ikredme_theme_mode';

  SharedPreferences? _prefs;

  bool get isDark => value == ThemeMode.dark;

  void loadFromPrefs(SharedPreferences prefs) {
    _prefs = prefs;
    final saved = prefs.getString(_prefThemeMode);
    value = saved == 'light' ? ThemeMode.light : ThemeMode.dark;
  }

  Future<void> toggle() async {
    value = isDark ? ThemeMode.light : ThemeMode.dark;
    final prefs = _prefs ??= await SharedPreferences.getInstance();
    await prefs.setString(
      _prefThemeMode,
      value == ThemeMode.light ? 'light' : 'dark',
    );
  }
}
