import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fitness_system/core/theme/theme_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('ThemeController loads and updates mode', () async {
    SharedPreferences.setMockInitialValues({});
    final controller = await ThemeController.load();

    expect(controller.value, ThemeMode.system);

    await controller.setMode(ThemeMode.dark);
    expect(controller.value, ThemeMode.dark);

    await controller.setMode(ThemeMode.light);
    expect(controller.value, ThemeMode.light);
  });
}
