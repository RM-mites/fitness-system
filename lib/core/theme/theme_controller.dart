import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ThemeController extends ValueNotifier<ThemeMode> {
  ThemeController(super.value);

  static const _storageKey = 'theme_mode';

  static Future<ThemeController> load() async {
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getString(_storageKey);
    ThemeMode mode = ThemeMode.system;
    if (stored == 'light') mode = ThemeMode.light;
    if (stored == 'dark') mode = ThemeMode.dark;
    return ThemeController(mode);
  }

  Future<void> setMode(ThemeMode mode) async {
    value = mode;
    final prefs = await SharedPreferences.getInstance();
    switch (mode) {
      case ThemeMode.light:
        await prefs.setString(_storageKey, 'light');
      case ThemeMode.dark:
        await prefs.setString(_storageKey, 'dark');
      case ThemeMode.system:
        await prefs.remove(_storageKey);
    }
  }
}

class ThemeModeScope extends InheritedNotifier<ThemeController> {
  const ThemeModeScope({
    super.key,
    required ThemeController controller,
    required super.child,
  }) : super(notifier: controller);

  static ThemeController of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<ThemeModeScope>();
    assert(scope != null, 'ThemeModeScope not found in context');
    return scope!.notifier!;
  }
}
