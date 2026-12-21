import '../models/daily_record.dart';
import '../models/user_profile.dart';
import '../models/weight_entry.dart';

/// Storage contract for the dashboard module.
///
/// Swap [SampleDashboardRepository] for a real implementation
/// (SQLite / Firebase / REST) once the shared database is ready.
abstract class DashboardRepository {
  Future<UserProfile> getProfile();
  Future<void> saveProfile(UserProfile profile);

  Future<List<DailyRecord>> getRecords({
    required DateTime from,
    required DateTime to,
  });
  Future<void> saveRecord(DailyRecord record);

  Future<List<WeightEntry>> getWeightHistory();
  Future<void> saveWeight(WeightEntry entry);
}
