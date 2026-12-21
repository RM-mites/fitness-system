import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/constants/supabase_constants.dart';
import '../models/daily_record.dart';
import '../models/fitness_goal.dart';
import '../models/user_profile.dart';
import '../models/weight_entry.dart';
import '../utils/format.dart';
import 'dashboard_repository.dart';

class SupabaseDashboardRepository implements DashboardRepository {
  SupabaseDashboardRepository({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  String get _userId {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw StateError('No signed-in user for dashboard data');
    }
    return user.id;
  }

  @override
  Future<UserProfile> getProfile() async {
    final row = await _client
        .from(SupabaseConstants.profiles)
        .select()
        .eq('id', _userId)
        .maybeSingle();

    final user = _client.auth.currentUser!;
    final base = _profileFromAuth(user);
    if (row == null) return base;

    final goalRow = await _goalRow();
    return _profileFromRow(row, goalRow, base);
  }

  Future<Map<String, dynamic>?> _goalRow() async {
    try {
      return await _client
          .from(SupabaseConstants.fitnessGoals)
          .select()
          .eq('user_id', _userId)
          .maybeSingle();
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> saveProfile(UserProfile profile) async {
    final userId = _userId;
    await _client.from(SupabaseConstants.profiles).upsert({
      'id': userId,
      'name': profile.name,
      'email': profile.email,
      'avatar_url': profile.avatarUrl,
      'goal': profile.goal.name,
      'calorie_target': profile.calorieTarget,
      'water_target_ml': profile.waterTargetMl,
      'step_target': profile.stepTarget,
      'start_weight_kg': profile.startWeightKg,
      'target_weight_kg': profile.targetWeightKg,
    }, onConflict: 'id');

    try {
      await _client.from(SupabaseConstants.fitnessGoals).upsert({
        'user_id': userId,
        'goal': profile.goal.name,
        'calorie_target': profile.calorieTarget,
        'water_target_ml': profile.waterTargetMl,
        'step_target': profile.stepTarget,
        'start_weight_kg': profile.startWeightKg,
        'target_weight_kg': profile.targetWeightKg,
      }, onConflict: 'user_id');
    } catch (_) {
      return;
    }
  }

  @override
  Future<List<DailyRecord>> getRecords({
    required DateTime from,
    required DateTime to,
  }) async {
    final userId = _userId;
    final start = dateOnly(from);
    final end = dateOnly(to);

    final days = <DateTime, DailyRecord>{};
    for (var day = start; !day.isAfter(end); day = day.add(const Duration(days: 1))) {
      days[day] = DailyRecord.empty(day);
    }

    final meals = await _client
        .from(SupabaseConstants.mealLogs)
        .select()
        .eq('user_id', userId);
    final waters = await _client
        .from(SupabaseConstants.waterLogs)
        .select()
        .eq('user_id', userId);
    final steps = await _client
        .from(SupabaseConstants.stepLogs)
        .select()
        .eq('user_id', userId);

    for (final row in List<Map<String, dynamic>>.from(meals)) {
      final day = _dayOf(row);
      final current = days[day];
      if (current == null) continue;
      days[day] = current.copyWith(
        calories: current.calories + _int(_first(row, ['calories'])),
        proteinG: current.proteinG + _int(_first(row, ['protein', 'protein_g'])),
        carbsG: current.carbsG + _int(_first(row, ['carbs', 'carbs_g'])),
        fatsG: current.fatsG + _int(_first(row, ['fats', 'fats_g'])),
      );
    }

    for (final row in List<Map<String, dynamic>>.from(waters)) {
      final day = _dayOf(row);
      final current = days[day];
      if (current == null) continue;
      days[day] = current.copyWith(
        waterMl:
            current.waterMl +
            _int(_first(row, ['amount_ml', 'water_ml', 'ml', 'amount'])),
      );
    }

    for (final row in List<Map<String, dynamic>>.from(steps)) {
      final day = _dayOf(row);
      final current = days[day];
      if (current == null) continue;
      days[day] = current.copyWith(
        steps: current.steps + _int(_first(row, ['steps', 'step_count', 'count'])),
      );
    }

    return days.values
        .where(
          (r) =>
              r.calories > 0 ||
              r.proteinG > 0 ||
              r.carbsG > 0 ||
              r.fatsG > 0 ||
              r.waterMl > 0 ||
              r.steps > 0,
        )
        .toList();
  }

  @override
  Future<void> saveRecord(DailyRecord record) async {
    final userId = _userId;
    final day = dateOnly(record.date);
    final existing = await getRecords(from: day, to: day);
    final previous = existing.isEmpty ? DailyRecord.empty(day) : existing.first;

    final waterDelta = record.waterMl - previous.waterMl;
    final stepDelta = record.steps - previous.steps;
    final createdAt = DateTime(
      day.year,
      day.month,
      day.day,
      12,
    ).toUtc().toIso8601String();

    if (waterDelta != 0) {
      await _client.from(SupabaseConstants.waterLogs).insert({
        'user_id': userId,
        'amount_ml': waterDelta,
        'created_at': createdAt,
      });
    }

    if (stepDelta != 0) {
      await _client.from(SupabaseConstants.stepLogs).insert({
        'user_id': userId,
        'steps': stepDelta,
        'created_at': createdAt,
      });
    }
  }

  @override
  Future<List<WeightEntry>> getWeightHistory() async {
    final response = await _client
        .from(SupabaseConstants.weightLogs)
        .select()
        .eq('user_id', _userId)
        .order('date');

    final entries = <WeightEntry>[];
    for (final row in List<Map<String, dynamic>>.from(response)) {
      final date = _parseDate(_first(row, ['date', 'logged_on', 'created_at']));
      if (date == null) continue;
      entries.add(
        WeightEntry(
          date: date,
          kg: _double(_first(row, ['kg', 'weight_kg', 'weight'])),
        ),
      );
    }
    entries.sort((a, b) => a.date.compareTo(b.date));
    return entries;
  }

  @override
  Future<void> saveWeight(WeightEntry entry) async {
    await _client.from(SupabaseConstants.weightLogs).upsert({
      'user_id': _userId,
      'date': dateOnly(entry.date).toIso8601String().substring(0, 10),
      'kg': entry.kg,
    }, onConflict: 'user_id,date');
  }

  UserProfile _profileFromAuth(User user) {
    final metadata = user.userMetadata ?? const <String, dynamic>{};
    final name = _str(
      _first(metadata, ['username', 'full_name', 'name']),
    );
    final resolvedName = name.isEmpty
        ? (user.email?.split('@').first ?? 'User')
        : name;
    return UserProfile(
      name: resolvedName,
      email: user.email ?? '',
      startWeightKg: 70,
      targetWeightKg: 65,
    );
  }

  UserProfile _profileFromRow(
    Map<String, dynamic> row,
    Map<String, dynamic>? goalRow,
    UserProfile fallback,
  ) {
    final name = _str(_first(row, ['name', 'username', 'full_name']));
    final email = _str(_first(row, ['email']));
    final avatar = _first(row, ['avatar_url', 'avatarUrl']);
    final goal = _goal(_first(goalRow, ['goal', 'goal_type']) ?? _first(row, ['goal']));

    return UserProfile(
      name: name.isEmpty ? fallback.name : name,
      email: email.isEmpty ? fallback.email : email,
      avatarUrl: avatar?.toString(),
      goal: goal ?? fallback.goal,
      calorieTarget: _intOrDefault(
        _first(goalRow, ['calorie_target']) ??
            _first(row, ['calorie_target', 'calorieTarget']),
        fallback.calorieTarget,
      ),
      waterTargetMl: _intOrDefault(
        _first(goalRow, ['water_target_ml']) ??
            _first(row, ['water_target_ml', 'waterTargetMl']),
        fallback.waterTargetMl,
      ),
      stepTarget: _intOrDefault(
        _first(goalRow, ['step_target']) ??
            _first(row, ['step_target', 'stepTarget']),
        fallback.stepTarget,
      ),
      startWeightKg: _doubleOrDefault(
        _first(goalRow, ['start_weight_kg']) ??
            _first(row, ['start_weight_kg', 'startWeightKg']),
        fallback.startWeightKg,
      ),
      targetWeightKg: _doubleOrDefault(
        _first(goalRow, ['target_weight_kg']) ??
            _first(row, ['target_weight_kg', 'targetWeightKg']),
        fallback.targetWeightKg,
      ),
    );
  }

  DateTime _dayOf(Map<String, dynamic> row) {
    final parsed = _parseDate(_first(row, ['date', 'created_at', 'logged_at']));
    return dateOnly(parsed ?? DateTime.now());
  }

  DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return value;
    if (value is String) {
      return DateTime.tryParse(value)?.toLocal();
    }
    return null;
  }

  FitnessGoal? _goal(dynamic value) {
    if (value is FitnessGoal) return value;
    final normalized = value?.toString().toLowerCase().replaceAll(
      RegExp(r'[\s_-]'),
      '',
    );
    for (final goal in FitnessGoal.values) {
      if (goal.name.toLowerCase() == normalized) return goal;
    }
    return null;
  }

  dynamic _first(Map<String, dynamic>? row, List<String> keys) {
    if (row == null) return null;
    for (final key in keys) {
      final value = row[key];
      if (value != null) return value;
    }
    return null;
  }

  String _str(dynamic value) => value?.toString() ?? '';

  int _int(dynamic value) => (value as num?)?.round() ?? 0;

  int _intOrDefault(dynamic value, int fallback) {
    final parsed = (value as num?)?.round();
    return parsed ?? fallback;
  }

  double _double(dynamic value) => (value as num?)?.toDouble() ?? 0;

  double _doubleOrDefault(dynamic value, double fallback) {
    final parsed = (value as num?)?.toDouble();
    return parsed ?? fallback;
  }
}
