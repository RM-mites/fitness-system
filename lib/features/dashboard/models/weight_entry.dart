import '../utils/format.dart';

class WeightEntry {
  WeightEntry({required DateTime date, required this.kg}) : date = dateOnly(date);

  final DateTime date;
  final double kg;

  Map<String, dynamic> toMap() => {'date': date.toIso8601String(), 'kg': kg};

  factory WeightEntry.fromMap(Map<String, dynamic> m) => WeightEntry(
        date: DateTime.parse(m['date'] as String),
        kg: (m['kg'] as num).toDouble(),
      );
}
