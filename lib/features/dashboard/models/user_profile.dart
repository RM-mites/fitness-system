import 'fitness_goal.dart';

class UserProfile {
  const UserProfile({
    required this.name,
    required this.email,
    this.avatarUrl,
    this.goal = FitnessGoal.generalFitness,
    this.calorieTarget = 2000,
    this.waterTargetMl = 2500,
    this.stepTarget = 8000,
    required this.startWeightKg,
    required this.targetWeightKg,
  });

  final String name;
  final String email;
  final String? avatarUrl;
  final FitnessGoal goal;
  final int calorieTarget;
  final int waterTargetMl;
  final int stepTarget;
  final double startWeightKg;
  final double targetWeightKg;

  String get firstName => name.split(' ').first;

  // Macro targets are derived from the calorie target (30% / 45% / 25%).
  int get proteinTargetG => (calorieTarget * 0.30 / 4).round();
  int get carbsTargetG => (calorieTarget * 0.45 / 4).round();
  int get fatsTargetG => (calorieTarget * 0.25 / 9).round();

  UserProfile copyWith({
    String? name,
    String? email,
    String? avatarUrl,
    FitnessGoal? goal,
    int? calorieTarget,
    int? waterTargetMl,
    int? stepTarget,
    double? startWeightKg,
    double? targetWeightKg,
  }) =>
      UserProfile(
        name: name ?? this.name,
        email: email ?? this.email,
        avatarUrl: avatarUrl ?? this.avatarUrl,
        goal: goal ?? this.goal,
        calorieTarget: calorieTarget ?? this.calorieTarget,
        waterTargetMl: waterTargetMl ?? this.waterTargetMl,
        stepTarget: stepTarget ?? this.stepTarget,
        startWeightKg: startWeightKg ?? this.startWeightKg,
        targetWeightKg: targetWeightKg ?? this.targetWeightKg,
      );

  Map<String, dynamic> toMap() => {
        'name': name,
        'email': email,
        'avatarUrl': avatarUrl,
        'goal': goal.name,
        'calorieTarget': calorieTarget,
        'waterTargetMl': waterTargetMl,
        'stepTarget': stepTarget,
        'startWeightKg': startWeightKg,
        'targetWeightKg': targetWeightKg,
      };

  factory UserProfile.fromMap(Map<String, dynamic> m) => UserProfile(
        name: m['name'] as String,
        email: m['email'] as String,
        avatarUrl: m['avatarUrl'] as String?,
        goal: FitnessGoal.values.byName(m['goal'] as String),
        calorieTarget: m['calorieTarget'] as int,
        waterTargetMl: m['waterTargetMl'] as int,
        stepTarget: m['stepTarget'] as int,
        startWeightKg: (m['startWeightKg'] as num).toDouble(),
        targetWeightKg: (m['targetWeightKg'] as num).toDouble(),
      );
}
