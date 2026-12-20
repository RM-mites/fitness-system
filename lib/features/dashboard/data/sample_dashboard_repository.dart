import 'dart:math';

import '../models/daily_record.dart';
import '../models/fitness_goal.dart';
import '../models/user_profile.dart';
import '../models/weight_entry.dart';
import '../utils/format.dart';
import 'dashboard_repository.dart';

/// In-memory sample data so the UI works before the shared DB exists.
class SampleDashboardRepository implements DashboardRepository {
  SampleDashboardRepository({UserProfile? profile})
    : _profile =
          profile ??
          const UserProfile(
            name: 'Alex Rivera',
            email: 'alex.rivera@email.com',
            goal: FitnessGoal.weightLoss,
            calorieTarget: 2000,
            waterTargetMl: 2500,
            stepTarget: 8000,
            startWeightKg: 68,
            targetWeightKg: 60,
          ) {
    final today = dateOnly(DateTime.now());
    final rng = Random(7);

    for (var i = 1; i <= 59; i++) {
      final d = today.subtract(Duration(days: i));
      _records[d] = DailyRecord(
        date: d,
        calories: 1650 + rng.nextInt(550),
        proteinG: 100 + rng.nextInt(60),
        carbsG: 170 + rng.nextInt(80),
        fatsG: 45 + rng.nextInt(30),
        waterMl: 1400 + rng.nextInt(1400),
        steps: 4500 + rng.nextInt(7000),
      );
    }
    _records[today] = DailyRecord(
      date: today,
      calories: 1450,
      proteinG: 98,
      carbsG: 165,
      fatsG: 52,
      waterMl: 1500,
      steps: 6230,
    );

    const kgs = [68.0, 67.6, 67.1, 66.8, 66.2, 65.9, 65.3, 65.0, 64.8, 64.5];
    for (var i = 0; i < kgs.length; i++) {
      _weights.add(
        WeightEntry(
          date: today.subtract(Duration(days: (kgs.length - 1 - i) * 3)),
          kg: kgs[i],
        ),
      );
    }
  }

  UserProfile _profile;
  final Map<DateTime, DailyRecord> _records = {};
  final List<WeightEntry> _weights = [];

  @override
  Future<UserProfile> getProfile() async => _profile;

  @override
  Future<void> saveProfile(UserProfile profile) async => _profile = profile;

  @override
  Future<List<DailyRecord>> getRecords({
    required DateTime from,
    required DateTime to,
  }) async {
    final a = dateOnly(from), b = dateOnly(to);
    return _records.values
        .where((r) => !r.date.isBefore(a) && !r.date.isAfter(b))
        .toList();
  }

  @override
  Future<void> saveRecord(DailyRecord record) async =>
      _records[dateOnly(record.date)] = record;

  @override
  Future<List<WeightEntry>> getWeightHistory() async => List.of(_weights);

  @override
  Future<void> saveWeight(WeightEntry entry) async {
    _weights.removeWhere((w) => isSameDay(w.date, entry.date));
    _weights.add(entry);
  }
}
