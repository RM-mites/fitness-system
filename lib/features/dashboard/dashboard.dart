/// Public entry point of the DRECK dashboard module.
///
/// Usage:
/// ```dart
/// final controller = DashboardController(SupabaseDashboardRepository())..load();
/// ...
/// DashboardScreen(controller: controller)
/// ```
library;

export 'controllers/dashboard_controller.dart';
export 'data/dashboard_repository.dart';
export 'data/supabase_dashboard_repository.dart';
export 'models/daily_record.dart';
export 'models/fitness_goal.dart';
export 'models/user_profile.dart';
export 'models/weight_entry.dart';
export 'screens/dashboard_screen.dart';
export 'screens/profile_screen.dart';
export 'screens/notifications_screen.dart';
export 'screens/steps_screen.dart';
export 'screens/water_screen.dart';
export 'screens/weight_screen.dart';
