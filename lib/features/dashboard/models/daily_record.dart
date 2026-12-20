import '../utils/format.dart';

/// Everything tracked for a single calendar day.
class DailyRecord {
  const DailyRecord({
    required this.date,
    this.calories = 0,
    this.proteinG = 0,
    this.carbsG = 0,
    this.fatsG = 0,
    this.waterMl = 0,
    this.steps = 0,
  });

  factory DailyRecord.empty(DateTime date) =>
      DailyRecord(date: dateOnly(date));

  final DateTime date;
  final int calories;
  final int proteinG;
  final int carbsG;
  final int fatsG;
  final int waterMl;
  final int steps;

  DailyRecord copyWith({
    int? calories,
    int? proteinG,
    int? carbsG,
    int? fatsG,
    int? waterMl,
    int? steps,
  }) =>
      DailyRecord(
        date: date,
        calories: calories ?? this.calories,
        proteinG: proteinG ?? this.proteinG,
        carbsG: carbsG ?? this.carbsG,
        fatsG: fatsG ?? this.fatsG,
        waterMl: waterMl ?? this.waterMl,
        steps: steps ?? this.steps,
      );

  Map<String, dynamic> toMap() => {
        'date': date.toIso8601String(),
        'calories': calories,
        'proteinG': proteinG,
        'carbsG': carbsG,
        'fatsG': fatsG,
        'waterMl': waterMl,
        'steps': steps,
      };

  factory DailyRecord.fromMap(Map<String, dynamic> m) => DailyRecord(
        date: dateOnly(DateTime.parse(m['date'] as String)),
        calories: m['calories'] as int? ?? 0,
        proteinG: m['proteinG'] as int? ?? 0,
        carbsG: m['carbsG'] as int? ?? 0,
        fatsG: m['fatsG'] as int? ?? 0,
        waterMl: m['waterMl'] as int? ?? 0,
        steps: m['steps'] as int? ?? 0,
      );
}
