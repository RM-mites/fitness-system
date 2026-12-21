import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/constants/supabase_constants.dart';

class NutritionService {
  final _supabase = Supabase.instance.client;

  // Fetch preloaded foods + user's custom foods along with their serving sizes
  Future<List<Map<String, dynamic>>> fetchFoods([String query = '']) async {
    var request = _supabase
        .from(SupabaseConstants.foodItems)
        .select('*, food_servings(*)')
        .eq('is_active', true);

    if (query.trim().isNotEmpty) {
      request = request.ilike('food_name', '%${query.trim()}%');
    }

    final response = await request.order('food_name');
    return List<Map<String, dynamic>>.from(response);
  }

  // Insert a confirmed meal into meal_logs
  Future<void> logMeal({
    String? foodId,
    String? servingId,
    required String foodName,
    required double quantityG,
    required double calories,
    required double protein,
    required double carbs,
    required double fats,
    required String mealType, // 'breakfast', 'lunch', 'dinner', 'snack'
  }) async {
    final userId = _supabase.auth.currentUser!.id;

    await _supabase.from(SupabaseConstants.mealLogs).insert({
      'user_id': userId,
      'food_id': foodId,
      'serving_id': servingId,
      'food_name_snapshot': foodName,
      'quantity_g': quantityG,
      'calories': calories,
      'protein': protein,
      'carbs': carbs,
      'fats': fats,
      'meal_type': mealType,
    });
  }

  // Save a user-created custom food (per 100g) + its default serving size
  Future<void> createCustomFood({
    required String foodName,
    required String servingName,
    required double servingGrams,
    required double caloriesForServing,
    required double proteinForServing,
    required double carbsForServing,
    required double fatsForServing,
  }) async {
    final userId = _supabase.auth.currentUser!.id;
    final factor = 100.0 / servingGrams;

    // 1. Insert into food_items (normalized to per 100g)
    final insertedFood = await _supabase
        .from(SupabaseConstants.foodItems)
        .insert({
          'created_by':
              userId, // Marks this as a private custom food for this user
          'food_name': foodName.trim(),
          'category': 'Custom',
          'calories_per_100g': caloriesForServing * factor,
          'protein_per_100g': proteinForServing * factor,
          'carbs_per_100g': carbsForServing * factor,
          'fats_per_100g': fatsForServing * factor,
        })
        .select('id')
        .single();

    // 2. Insert their custom serving size into food_servings
    await _supabase.from(SupabaseConstants.foodServings).insert({
      'food_id': insertedFood['id'],
      'serving_name': '$servingName (${servingGrams.toStringAsFixed(0)}g)',
      'weight_in_grams': servingGrams,
    });
  }

  // Fetch all meals logged by the current user today
  Future<List<Map<String, dynamic>>> fetchTodayMeals() async {
    final userId = _supabase.auth.currentUser!.id;
    final now = DateTime.now();
    final startOfDay = DateTime(
      now.year,
      now.month,
      now.day,
    ).toUtc().toIso8601String();

    final response = await _supabase
        .from(SupabaseConstants.mealLogs)
        .select()
        .eq('user_id', userId)
        .gte('created_at', startOfDay)
        .order('created_at', ascending: false);

    return List<Map<String, dynamic>>.from(response);
  }

  // Delete a logged meal by its ID
  Future<void> deleteMealLog(String mealLogId) async {
    await _supabase
        .from(SupabaseConstants.mealLogs)
        .delete()
        .eq('id', mealLogId);
  }
}
