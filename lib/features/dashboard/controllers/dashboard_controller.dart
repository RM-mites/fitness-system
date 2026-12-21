import 'package:flutter/foundation.dart';

import '../data/dashboard_repository.dart';
import '../models/daily_record.dart';
import '../models/user_profile.dart';
import '../models/weight_entry.dart';
import '../utils/format.dart';

/// Holds dashboard state and all tracking actions.
///
/// Integration hooks for other modules:
///  - Food Logger  -> [logMeal]
///  - AI Coach     -> read [profile], [todayRecord], [weekRecords], [weightHistory]
class DashboardController extends ChangeNotifier {
  DashboardController(this._repo);

  final DashboardRepository _repo;

  /// A day counts as "goal achieved" when at least this many of the three
  /// daily goals (calories, water, steps) are met.
  static const int goalsRequired = 2;

  UserProfile? _profile;
  Map<DateTime, DailyRecord> _records = {};
  List<WeightEntry> _weights = [];
  bool _loading = true;
  String? _error;

  bool get isLoading => _loading;
  String? get errorMessage => _error;
  UserProfile get profile =>
      _profile ??
      const UserProfile(
        name: 'User',
        email: '',
        startWeightKg: 70,
        targetWeightKg: 65,
      );
  DateTime get today => dateOnly(DateTime.now());

  Future<void> load() async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      _profile = await _repo.getProfile();
      final recs = await _repo.getRecords(
        from: today.subtract(const Duration(days: 59)),
        to: today,
      );
      _records = {for (final r in recs) dateOnly(r.date): r};
      final weights = await _repo.getWeightHistory();
      weights.sort((a, b) => a.date.compareTo(b.date));
      _weights = weights;
    } catch (e) {
      _error = e.toString();
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  // ---------- Reads ----------

  DailyRecord recordFor(DateTime d) =>
      _records[dateOnly(d)] ?? DailyRecord.empty(d);

  DailyRecord get todayRecord => recordFor(today);

  /// Most recent first, including today.
  List<DailyRecord> recentRecords(int days) => [
    for (var i = 0; i < days; i++) recordFor(today.subtract(Duration(days: i))),
  ];

  List<WeightEntry> get weightHistory => List.unmodifiable(_weights);
  WeightEntry? get latestWeight => _weights.isEmpty ? null : _weights.last;

  /// Monday to Sunday of the current week.
  List<DateTime> get weekDays {
    final monday = today.subtract(Duration(days: today.weekday - 1));
    return [for (var i = 0; i < 7; i++) monday.add(Duration(days: i))];
  }

  List<DailyRecord> get weekRecords => weekDays.map(recordFor).toList();

  List<DailyRecord> get _weekSoFar =>
      weekRecords.where((r) => !r.date.isAfter(today)).toList();

  bool isGoalDay(DailyRecord r) {
    final p = profile;
    final caloriesOk =
        r.calories >= p.calorieTarget * 0.8 &&
        r.calories <= p.calorieTarget * 1.05;
    final waterOk = r.waterMl >= p.waterTargetMl;
    final stepsOk = r.steps >= p.stepTarget;
    return [caloriesOk, waterOk, stepsOk].where((e) => e).length >=
        goalsRequired;
  }

  int get daysAchieved => _weekSoFar.where(isGoalDay).length;
  int get daysElapsed => _weekSoFar.length;
  double get consistency => daysElapsed == 0 ? 0 : daysAchieved / daysElapsed;

  double get avgCalories {
    final logged = _weekSoFar.where((r) => r.calories > 0).toList();
    if (logged.isEmpty) return 0;
    return logged.fold<int>(0, (s, r) => s + r.calories) / logged.length;
  }

  double get avgWaterMl => _weekSoFar.isEmpty
      ? 0
      : _weekSoFar.fold<int>(0, (s, r) => s + r.waterMl) / _weekSoFar.length;

  double get avgSteps => _weekSoFar.isEmpty
      ? 0
      : _weekSoFar.fold<int>(0, (s, r) => s + r.steps) / _weekSoFar.length;

  double get calorieProgress =>
      _ratio(todayRecord.calories, profile.calorieTarget);
  double get waterProgress =>
      _ratio(todayRecord.waterMl, profile.waterTargetMl);
  double get stepProgress => _ratio(todayRecord.steps, profile.stepTarget);

  /// Overall daily completion shown in the header ring.
  double get overallProgress =>
      (calorieProgress + waterProgress + stepProgress) / 3;

  /// 0..1 progress from starting weight toward target weight.
  double get weightProgress {
    final w = latestWeight?.kg;
    if (w == null) return 0;
    final start = profile.startWeightKg, target = profile.targetWeightKg;
    if (start == target) return 1;
    return ((w - start) / (target - start)).clamp(0.0, 1.0);
  }

  double _ratio(num value, num target) =>
      target <= 0 ? 0 : (value / target).clamp(0.0, 1.0).toDouble();

  // ---------- Writes ----------

  Future<void> _save(DailyRecord r) async {
    _records[dateOnly(r.date)] = r;
    notifyListeners();
    await _repo.saveRecord(r);
  }

  Future<void> addWater(int ml, {DateTime? date}) {
    final r = recordFor(date ?? today);
    return _save(r.copyWith(waterMl: r.waterMl + ml));
  }

  Future<void> setWater(int ml, {DateTime? date}) =>
      _save(recordFor(date ?? today).copyWith(waterMl: ml));

  Future<void> setSteps(int steps, {DateTime? date}) =>
      _save(recordFor(date ?? today).copyWith(steps: steps));

  /// Called by the Food Logger module after a meal is confirmed.
  Future<void> logMeal({
    required int calories,
    int proteinG = 0,
    int carbsG = 0,
    int fatsG = 0,
    DateTime? date,
  }) {
    final r = recordFor(date ?? today);
    return _save(
      r.copyWith(
        calories: r.calories + calories,
        proteinG: r.proteinG + proteinG,
        carbsG: r.carbsG + carbsG,
        fatsG: r.fatsG + fatsG,
      ),
    );
  }

  Future<void> updateProfile(UserProfile p) async {
    _profile = p;
    notifyListeners();
    await _repo.saveProfile(p);
  }

  Future<void> addWeight(double kg, {DateTime? date}) async {
    final entry = WeightEntry(date: date ?? today, kg: kg);
    _weights
      ..removeWhere((w) => isSameDay(w.date, entry.date))
      ..add(entry)
      ..sort((a, b) => a.date.compareTo(b.date));
    notifyListeners();
    await _repo.saveWeight(entry);
  }

  Future<void> setTargetWeight(double kg) =>
      updateProfile(profile.copyWith(targetWeightKg: kg));
}
