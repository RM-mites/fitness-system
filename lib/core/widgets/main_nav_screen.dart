import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/app_theme.dart';
import '../../features/ai_nutrition/screens/ai_nutrition_hub.dart';
import '../../features/dashboard/controllers/dashboard_controller.dart';
import '../../features/dashboard/data/supabase_dashboard_repository.dart';
import '../../features/dashboard/screens/dashboard_screen.dart';
import '../../features/exercises/screens/exercise_library_screen.dart';
import '../../features/workouts/screens/workout_hub_screen.dart';

class MainNavScreen extends StatefulWidget {
  const MainNavScreen({super.key});

  @override
  State<MainNavScreen> createState() => _MainNavScreenState();
}

class _MainNavScreenState extends State<MainNavScreen> {
  static const _icons = [
    Icons.dashboard_outlined,
    Icons.auto_awesome_outlined,
    Icons.fitness_center_outlined,
    Icons.menu_book_outlined,
  ];
  static const _selectedIcons = [
    Icons.dashboard,
    Icons.auto_awesome,
    Icons.fitness_center,
    Icons.menu_book,
  ];
  static const _labels = ['Home', 'AI Coach', 'Workouts', 'Exercises'];

  int _selectedIndex = 0;

  final _dashboardController = DashboardController(SupabaseDashboardRepository())
    ..load();

  List<Widget> get _screens => [
    ListenableBuilder(
      listenable: _dashboardController,
      builder: (context, _) =>
          DashboardScreen(controller: _dashboardController),
    ),
    const AiNutritionHub(),
    const WorkoutHubScreen(),
    const ExerciseLibraryScreen(),
  ];

  void _selectTab(int index) {
    setState(() => _selectedIndex = index);
    if (index == 0) {
      _dashboardController.load();
    }
  }

  Widget _navButton(
    BuildContext context,
    int index,
    AppPalette palette,
    Color navBorder,
  ) {
    final selected = _selectedIndex == index;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final idleColor = isDark ? palette.muted : const Color(0xFF4F4F63);
    final color = selected ? AppColors.onPrimary : idleColor;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 8),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Semantics(
          button: true,
          selected: selected,
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () => _selectTab(index),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  selected ? _selectedIcons[index] : _icons[index],
                  size: 21,
                  color: color,
                ),
                const SizedBox(height: 3),
                Text(
                  _labels[index],
                  style: TextStyle(
                    color: color,
                    fontSize: 10.5,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _floatingNav(BuildContext context) {
    final media = MediaQuery.of(context);
    if (media.viewInsets.bottom > 0) return const SizedBox.shrink();

    final palette = AppColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final navBorder = isDark ? palette.border : const Color(0xFFB8B8D0);
    return Positioned(
      left: 20,
      right: 20,
      bottom: 16 + media.padding.bottom,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: navBorder),
          boxShadow: [
            BoxShadow(
              color: isDark ? palette.shadow : const Color(0x26000000),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: SizedBox(
          height: 68,
          child: Row(
            children: [
              for (var i = 0; i < _labels.length; i++)
                Expanded(child: _navButton(context, i, palette, navBorder)),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final navBorder = isDark ? palette.border : const Color(0xFFB8B8D0);

    return Scaffold(
      backgroundColor: palette.background,
      extendBody: true,
      appBar: AppBar(
        backgroundColor: palette.surface,
        foregroundColor: palette.text,
        surfaceTintColor: Colors.transparent,
        elevation: isDark ? 0 : 0.8,
        scrolledUnderElevation: isDark ? 0 : 0.8,
        shadowColor: palette.shadow,
        title: const Text('Fitness System'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: navBorder),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Logout',
            onPressed: () async {
              await Supabase.instance.client.auth.signOut();
            },
          ),
        ],
      ),
      body: Stack(
        children: [
          IndexedStack(index: _selectedIndex, children: _screens),
          _floatingNav(context),
        ],
      ),
    );
  }
}
