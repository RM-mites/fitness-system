import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

import '../services/nutrition_service.dart';
import '../widgets/ai_coach_view.dart';

class AiNutritionHub extends StatefulWidget {
  const AiNutritionHub({super.key});

  @override
  State<AiNutritionHub> createState() => _AiNutritionHubState();
}

class _AiNutritionHubState extends State<AiNutritionHub> {
  bool _isAiTab = false;
  final _nutritionService = NutritionService();
  final _searchController = TextEditingController();

  List<Map<String, dynamic>> _foods = [];
  List<Map<String, dynamic>> _todayMeals = [];
  bool _isLoading = true;
  bool _isLoadingMeals = false;

  @override
  void initState() {
    super.initState();
    _loadFoods();
    _loadTodayMeals();
  }

  Future<void> _loadTodayMeals() async {
    try {
      final meals = await _nutritionService.fetchTodayMeals();
      if (mounted) setState(() => _todayMeals = meals);
    } catch (_) {}
  }

  Future<void> _loadFoods([String query = '']) async {
    setState(() => _isLoading = true);
    try {
      final results = await _nutritionService.fetchFoods(query);
      if (mounted) setState(() => _foods = results);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error loading foods: $e')));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _openLogModal(Map<String, dynamic> food) {
    final servings = List<Map<String, dynamic>>.from(
      food['food_servings'] ?? [],
    );
    final double grams = servings.isNotEmpty
        ? (servings.first['weight_in_grams'] as num).toDouble()
        : 100.0;
    final String? selectedServingId = servings.isNotEmpty
        ? servings.first['id']
        : null;
    String mealType = 'lunch';
    bool isLogging = false;

    final gramsController = TextEditingController(
      text: grams.toStringAsFixed(0),
    );

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.of(context).surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final currentGrams = double.tryParse(gramsController.text) ?? 0;
            final factor = currentGrams / 100.0;
            final cal = ((food['calories_per_100g'] as num) * factor)
                .toDouble();
            final pro = ((food['protein_per_100g'] as num) * factor).toDouble();
            final carb = ((food['carbs_per_100g'] as num) * factor).toDouble();
            final fat = ((food['fats_per_100g'] as num) * factor).toDouble();

            return Padding(
              padding: EdgeInsets.only(
                left: 24,
                right: 24,
                top: 24,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    food['food_name'],
                    style: TextStyle(
                      color: AppColors.of(context).text,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    initialValue: mealType,
                    dropdownColor: AppColors.of(context).background,
                    style: TextStyle(color: AppColors.of(context).text),
                    decoration: InputDecoration(
                      labelText: 'Meal Type',
                      labelStyle: TextStyle(color: AppColors.of(context).muted),
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      DropdownMenuItem(
                        value: 'breakfast',
                        child: Text('Breakfast'),
                      ),
                      DropdownMenuItem(value: 'lunch', child: Text('Lunch')),
                      DropdownMenuItem(value: 'dinner', child: Text('Dinner')),
                      DropdownMenuItem(value: 'snack', child: Text('Snack')),
                    ],
                    onChanged: (val) => setModalState(() => mealType = val!),
                  ),
                  SizedBox(height: 16),
                  TextField(
                    controller: gramsController,
                    keyboardType: TextInputType.number,
                    style: TextStyle(color: AppColors.of(context).text),
                    decoration: InputDecoration(
                      labelText: servings.isNotEmpty
                          ? 'Quantity in grams (Default: ${servings.first['serving_name']})'
                          : 'Quantity in grams',
                      labelStyle: TextStyle(color: AppColors.of(context).muted),
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (_) => setModalState(() {}),
                  ),
                  SizedBox(height: 16),
                  Container(
                    padding: EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.of(context).background,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _macroStat(
                          'Calories',
                          '${cal.toStringAsFixed(0)} kcal',
                        ),
                        _macroStat('Protein', '${pro.toStringAsFixed(1)}g'),
                        _macroStat('Carbs', '${carb.toStringAsFixed(1)}g'),
                        _macroStat('Fats', '${fat.toStringAsFixed(1)}g'),
                      ],
                    ),
                  ),
                  SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: (currentGrams <= 0 || isLogging)
                        ? null
                        : () async {
                            setModalState(() => isLogging = true);
                            try {
                              await _nutritionService.logMeal(
                                foodId: food['id'],
                                servingId: selectedServingId,
                                foodName: food['food_name'],
                                quantityG: currentGrams,
                                calories: cal,
                                protein: pro,
                                carbs: carb,
                                fats: fat,
                                mealType: mealType,
                              );
                              await _loadTodayMeals();
                              if (ctx.mounted) Navigator.pop(ctx);
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Logged ${food['food_name']}!',
                                    ),
                                    backgroundColor: AppColors.success,
                                  ),
                                );
                              }
                            } catch (e) {
                              setModalState(() => isLogging = false);
                              if (ctx.mounted) {
                                ScaffoldMessenger.of(ctx).showSnackBar(
                                  SnackBar(
                                    content: Text('Error logging meal: $e'),
                                    backgroundColor: AppColors.error,
                                  ),
                                );
                              }
                            }
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: AppColors.onPrimary,
                      padding: EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(30),
                      ),
                    ),
                    child: isLogging
                        ? SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              color: AppColors.onPrimary,
                              strokeWidth: 2,
                            ),
                          )
                        : Text(
                            'Log Meal',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _openCreateCustomFoodModal() {
    final nameCtrl = TextEditingController();
    final servingNameCtrl = TextEditingController(text: '1 serving');
    final gramsCtrl = TextEditingController(text: '100');
    final calCtrl = TextEditingController();
    final proCtrl = TextEditingController(text: '0');
    final carbCtrl = TextEditingController(text: '0');
    final fatCtrl = TextEditingController(text: '0');
    bool isSaving = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.of(context).surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 24,
                right: 24,
                top: 24,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Create Custom Food',
                      style: TextStyle(
                        color: AppColors.of(context).text,
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 16),
                    _customField(nameCtrl, 'Food Name (e.g., Pancit Canton)'),
                    SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _customField(
                            servingNameCtrl,
                            'Serving (e.g., 1 pack)',
                          ),
                        ),
                        SizedBox(width: 12),
                        Expanded(
                          child: _customField(
                            gramsCtrl,
                            'Weight (g)',
                            isNumber: true,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 12),
                    _customField(calCtrl, 'Calories (kcal)', isNumber: true),
                    SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _customField(
                            proCtrl,
                            'Protein (g)',
                            isNumber: true,
                          ),
                        ),
                        SizedBox(width: 8),
                        Expanded(
                          child: _customField(
                            carbCtrl,
                            'Carbs (g)',
                            isNumber: true,
                          ),
                        ),
                        SizedBox(width: 8),
                        Expanded(
                          child: _customField(
                            fatCtrl,
                            'Fats (g)',
                            isNumber: true,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 20),
                    ElevatedButton(
                      onPressed: isSaving
                          ? null
                          : () async {
                              final name = nameCtrl.text.trim();
                              final grams =
                                  double.tryParse(gramsCtrl.text) ?? 0;
                              final cal = double.tryParse(calCtrl.text) ?? -1;

                              if (name.isEmpty || grams <= 0 || cal < 0) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Enter a valid name, weight, and calories.',
                                    ),
                                    backgroundColor: AppColors.error,
                                  ),
                                );
                                return;
                              }

                              setModalState(() => isSaving = true);
                              try {
                                await _nutritionService.createCustomFood(
                                  foodName: name,
                                  servingName:
                                      servingNameCtrl.text.trim().isEmpty
                                      ? '1 serving'
                                      : servingNameCtrl.text.trim(),
                                  servingGrams: grams,
                                  caloriesForServing: cal,
                                  proteinForServing:
                                      double.tryParse(proCtrl.text) ?? 0,
                                  carbsForServing:
                                      double.tryParse(carbCtrl.text) ?? 0,
                                  fatsForServing:
                                      double.tryParse(fatCtrl.text) ?? 0,
                                );
                                if (ctx.mounted) Navigator.pop(ctx);
                                _loadFoods(_searchController.text);
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'Saved custom food: $name!',
                                      ),
                                      backgroundColor: AppColors.success,
                                    ),
                                  );
                                }
                              } catch (e) {
                                setModalState(() => isSaving = false);
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text('Error: $e')),
                                  );
                                }
                              }
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: AppColors.of(context).text,
                        padding: EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(30),
                        ),
                      ),
                      child: isSaving
                          ? SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                color: AppColors.of(context).text,
                                strokeWidth: 2,
                              ),
                            )
                          : Text(
                              'Save Custom Food',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _customField(
    TextEditingController ctrl,
    String label, {
    bool isNumber = false,
  }) {
    return TextField(
      controller: ctrl,
      keyboardType: isNumber
          ? TextInputType.numberWithOptions(decimal: true)
          : TextInputType.text,
      style: TextStyle(color: AppColors.of(context).text),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: AppColors.of(context).muted, fontSize: 13),
        filled: true,
        fillColor: AppColors.of(context).background,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }

  Widget _macroStat(String label, String value) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            color: AppColors.of(context).text,
            fontWeight: FontWeight.bold,
            fontSize: 14,
          ),
        ),
        SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(color: AppColors.of(context).muted, fontSize: 11),
        ),
      ],
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openTodayHistoryModal() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.of(context).surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final totalCal = _todayMeals.fold<double>(
              0,
              (sum, m) => sum + ((m['calories'] as num?)?.toDouble() ?? 0),
            );

            return Padding(
              padding: EdgeInsets.fromLTRB(24, 24, 24, 32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        "Today's Meal Logs",
                        style: TextStyle(
                          color: AppColors.of(context).text,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '${totalCal.toStringAsFixed(0)} kcal total',
                          style: TextStyle(
                            color: AppColors.secondary,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 16),
                  if (_todayMeals.isEmpty)
                    Padding(
                      padding: EdgeInsets.symmetric(vertical: 32),
                      child: Text(
                        'No meals logged yet today.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.of(context).muted),
                      ),
                    )
                  else
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: MediaQuery.of(ctx).size.height * 0.45,
                      ),
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: _todayMeals.length,
                        itemBuilder: (context, idx) {
                          final meal = _todayMeals[idx];
                          return Container(
                            margin: EdgeInsets.only(bottom: 10),
                            padding: EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.of(context).background,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        meal['food_name_snapshot'] ?? '',
                                        style: TextStyle(
                                          color: AppColors.of(context).text,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 15,
                                        ),
                                      ),
                                      SizedBox(height: 4),
                                      Text(
                                        '${(meal['calories'] as num).toStringAsFixed(0)} kcal • ${(meal['quantity_g'] as num).toStringAsFixed(0)}g • ${meal['meal_type'].toString().toUpperCase()}',
                                        style: TextStyle(
                                          color: AppColors.of(context).muted,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  icon: Icon(
                                    Icons.delete_outline,
                                    color: AppColors.error,
                                    size: 20,
                                  ),
                                  onPressed: () async {
                                    await _nutritionService.deleteMealLog(
                                      meal['id'],
                                    );
                                    await _loadTodayMeals();
                                    setModalState(() {});
                                  },
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.of(context).background,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.all(16.0),
              child: Container(
                padding: EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: AppColors.of(context).surface,
                  borderRadius: BorderRadius.circular(30),
                ),
                child: Row(
                  children: [
                    _toggleButton('AI Coach', _isAiTab, () {
                      setState(() => _isAiTab = true);
                    }),
                    _toggleButton('Manual Form', !_isAiTab, () {
                      setState(() => _isAiTab = false);
                      _loadTodayMeals();
                    }),
                  ],
                ),
              ),
            ),
            Expanded(
              child: IndexedStack(
                index: _isAiTab ? 0 : 1,
                children: [
                  AiCoachView(),
                  Column(
                    children: [
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: 16.0),
                        child: TextField(
                          controller: _searchController,
                          style: TextStyle(color: AppColors.of(context).text),
                          onChanged: _loadFoods,
                          decoration: InputDecoration(
                            hintText: 'Search food (e.g., Rice, Adobo, Egg)...',
                            hintStyle: TextStyle(
                              color: AppColors.of(context).muted,
                            ),
                            prefixIcon: Icon(
                              Icons.search,
                              color: AppColors.of(context).muted,
                            ),
                            filled: true,
                            fillColor: AppColors.of(context).surface,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 16.0,
                          vertical: 4.0,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            TextButton.icon(
                              onPressed: _isLoadingMeals
                                  ? null
                                  : () async {
                                      setState(() => _isLoadingMeals = true);
                                      await _loadTodayMeals();
                                      if (mounted) {
                                        setState(() => _isLoadingMeals = false);
                                        _openTodayHistoryModal();
                                      }
                                    },
                              icon: _isLoadingMeals
                                  ? SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: AppColors.of(context).muted,
                                      ),
                                    )
                                  : Icon(
                                      Icons.history,
                                      color: AppColors.of(context).muted,
                                      size: 18,
                                    ),
                              label: Text(
                                'History (${_todayMeals.length})',
                                style: TextStyle(
                                  color: AppColors.of(context).muted,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            TextButton.icon(
                              onPressed: _openCreateCustomFoodModal,
                              icon: Icon(
                                Icons.add,
                                color: AppColors.secondary,
                                size: 18,
                              ),
                              label: Text(
                                'Create Custom Food',
                                style: TextStyle(
                                  color: AppColors.secondary,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: _isLoading
                            ? Center(child: CircularProgressIndicator())
                            : _foods.isEmpty
                            ? Center(
                                child: Text(
                                  'No foods found matching your search.',
                                  style: TextStyle(
                                    color: AppColors.of(context).muted,
                                  ),
                                ),
                              )
                            : ListView.builder(
                                padding: EdgeInsets.fromLTRB(
                                  16,
                                  0,
                                  16,
                                  96 + MediaQuery.of(context).padding.bottom,
                                ),
                                itemCount: _foods.length,
                                itemBuilder: (context, index) {
                                  final food = _foods[index];
                                  return Card(
                                    color: AppColors.of(context).surface,
                                    margin: EdgeInsets.only(bottom: 10),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: ListTile(
                                      title: Text(
                                        food['food_name'],
                                        style: TextStyle(
                                          color: AppColors.of(context).text,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      subtitle: Text(
                                        '${food['calories_per_100g']} kcal / 100g • P: ${food['protein_per_100g']}g  C: ${food['carbs_per_100g']}g  F: ${food['fats_per_100g']}g',
                                        style: TextStyle(
                                          color: AppColors.of(context).muted,
                                          fontSize: 12,
                                        ),
                                      ),
                                      trailing: IconButton(
                                        icon: Icon(
                                          Icons.add_circle,
                                          color: AppColors.primary,
                                          size: 28,
                                        ),
                                        onPressed: () => _openLogModal(food),
                                      ),
                                    ),
                                  );
                                },
                              ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _toggleButton(String label, bool isSelected, VoidCallback onTap) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(26),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: isSelected
                  ? AppColors.of(context).text
                  : AppColors.of(context).muted,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }
}
