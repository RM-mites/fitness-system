class WorkoutSessionExerciseMatcher {
  const WorkoutSessionExerciseMatcher._();

  static bool hasValidSequence(List<Map<String, dynamic>> rows) {
    return matchesByOrder(expected: rows, actual: rows);
  }

  static bool matchesByOrder({
    required List<Map<String, dynamic>> expected,
    required List<Map<String, dynamic>> actual,
  }) {
    if (expected.isEmpty || expected.length != actual.length) return false;
    final expectedByOrder = _indexByOrder(expected);
    final actualByOrder = _indexByOrder(actual);
    if (expectedByOrder == null || actualByOrder == null) return false;
    if (!_hasContiguousOrders(expectedByOrder) ||
        !_hasContiguousOrders(actualByOrder)) {
      return false;
    }

    for (final order in expectedByOrder.keys) {
      final expectedRow = expectedByOrder[order]!;
      final actualRow = actualByOrder[order]!;
      if (expectedRow['exercise_id'] is! String ||
          actualRow['exercise_id'] is! String ||
          (expectedRow['variation_id'] != null &&
              expectedRow['variation_id'] is! String) ||
          (actualRow['variation_id'] != null &&
              actualRow['variation_id'] is! String) ||
          expectedRow['exercise_id'] != actualRow['exercise_id'] ||
          expectedRow['variation_id'] != actualRow['variation_id']) {
        return false;
      }
    }
    return true;
  }

  static Map<int, Map<String, dynamic>>? _indexByOrder(
    List<Map<String, dynamic>> rows,
  ) {
    final indexed = <int, Map<String, dynamic>>{};
    for (final row in rows) {
      final order = (row['exercise_order'] as num?)?.toInt();
      if (order == null || order < 1 || indexed.containsKey(order)) {
        return null;
      }
      indexed[order] = row;
    }
    return indexed;
  }

  static bool _hasContiguousOrders(Map<int, Map<String, dynamic>> rows) {
    for (var order = 1; order <= rows.length; order++) {
      if (!rows.containsKey(order)) return false;
    }
    return true;
  }
}
