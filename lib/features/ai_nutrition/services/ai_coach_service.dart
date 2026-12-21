import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/constants/supabase_constants.dart';

class AiCoachService {
  static String get _apiKey =>
      dotenv.env['GEMINI_API_KEY'] ??
      const String.fromEnvironment('GEMINI_API_KEY');
  final _supabase = Supabase.instance.client;

  Future<String> _callGemini({
    required List<Map<String, dynamic>> parts,
    String? systemInstruction,
    bool jsonMode = false,
  }) async {
    final modelsToTry = [
      'gemini-3.5-flash-lite',
      'gemini-2.5-flash-lite',
      'gemini-3-flash-preview',
    ];

    Object? lastError;

    for (final model in modelsToTry) {
      try {
        final host = ['generativelanguage', 'googleapis', 'com'].join('.');
        final uri = Uri.https(host, '/v1beta/models/$model:generateContent');

        final body = <String, dynamic>{
          'contents': [
            {'parts': parts},
          ],
          if (systemInstruction != null)
            'systemInstruction': {
              'parts': [
                {'text': systemInstruction},
              ],
            },
          if (jsonMode)
            'generationConfig': {'responseMimeType': 'application/json'},
        };

        final response = await http.post(
          uri,
          headers: {
            'Content-Type': 'application/json',
            'x-goog-api-key': _apiKey,
          },
          body: jsonEncode(body),
        );

        if (response.statusCode == 200) {
          final data = jsonDecode(response.body);
          final text =
              data['candidates']?[0]?['content']?['parts']?[0]?['text'];
          if (text != null && text.toString().isNotEmpty) {
            return text.toString();
          }
        } else if (response.statusCode == 503) {
          lastError = Exception('Model $model temporarily overloaded (503)');
          continue;
        } else {
          throw Exception(
            'Gemini API (${response.statusCode}): ${response.body}',
          );
        }
      } catch (e) {
        lastError = e;
        if (!e.toString().contains('503')) rethrow;
      }
    }

    throw lastError ?? Exception('All AI models are temporarily busy.');
  }

  Future<String> getOrCreateConversation() async {
    final userId = _supabase.auth.currentUser!.id;
    final existing = await _supabase
        .from(SupabaseConstants.aiConversations)
        .select('id')
        .eq('user_id', userId)
        .order('created_at', ascending: false)
        .limit(1);

    if (existing.isNotEmpty) {
      return existing.first['id'] as String;
    }

    final created = await _supabase
        .from(SupabaseConstants.aiConversations)
        .insert({'user_id': userId, 'title': 'Fitness & Nutrition Coach'})
        .select('id')
        .single();

    return created['id'] as String;
  }

  // Fetch all past conversations for the current user
  Future<List<Map<String, dynamic>>> fetchConversations() async {
    final userId = _supabase.auth.currentUser!.id;
    final res = await _supabase
        .from(SupabaseConstants.aiConversations)
        .select()
        .eq('user_id', userId)
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(res);
  }

  // Start a brand-new conversation thread
  Future<String> createNewConversation([String title = 'New Chat']) async {
    final userId = _supabase.auth.currentUser!.id;
    final created = await _supabase
        .from(SupabaseConstants.aiConversations)
        .insert({'user_id': userId, 'title': title})
        .select('id')
        .single();
    return created['id'] as String;
  }

  // Auto-rename "New Chat" using the user's first message so history looks clean
  Future<void> updateConversationTitle(
    String conversationId,
    String firstMessage,
  ) async {
    final cleanTitle = firstMessage.length > 32
        ? '${firstMessage.substring(0, 32)}...'
        : firstMessage;
    await _supabase
        .from(SupabaseConstants.aiConversations)
        .update({'title': cleanTitle})
        .eq('id', conversationId);
  }

  Future<List<Map<String, dynamic>>> fetchMessages(
    String conversationId,
  ) async {
    final res = await _supabase
        .from(SupabaseConstants.aiMessages)
        .select()
        .eq('conversation_id', conversationId)
        .order('created_at', ascending: true);
    return List<Map<String, dynamic>>.from(res);
  }

  // Fetch user's fitness goal & today's logged calories/macros
  Future<String> _buildUserContext() async {
    final userId = _supabase.auth.currentUser!.id;
    final now = DateTime.now();
    final startOfDay = DateTime(
      now.year,
      now.month,
      now.day,
    ).toUtc().toIso8601String();

    String goalText = 'No daily calorie goal set yet (do NOT invent a goal).';
    try {
      final goalList = await _supabase
          .from('fitness_goals')
          .select()
          .eq('user_id', userId)
          .limit(1);

      if (goalList.isNotEmpty) {
        goalText = 'User Goal Record: ${goalList.first}';
      }
    } catch (_) {}

    try {
      final mealsRes = await _supabase
          .from('meal_logs')
          .select()
          .eq('user_id', userId)
          .gte('created_at', startOfDay);

      double eatenCal = 0, eatenPro = 0, eatenCarbs = 0, eatenFats = 0;
      final foodNames = <String>[];

      for (final m in mealsRes) {
        eatenCal += (m['calories'] as num?)?.toDouble() ?? 0;
        eatenPro += (m['protein'] as num?)?.toDouble() ?? 0;
        eatenCarbs += (m['carbs'] as num?)?.toDouble() ?? 0;
        eatenFats += (m['fats'] as num?)?.toDouble() ?? 0;
        if (m['food_name_snapshot'] != null) {
          foodNames.add(m['food_name_snapshot'].toString());
        }
      }

      final foodsList = foodNames.isEmpty
          ? 'None logged yet today'
          : foodNames.join(', ');

      return 'LIVE APP DATABASE STATS FOR THIS USER:\n'
          '- $goalText\n'
          '- Meals logged today: $foodsList\n'
          '- Total consumed today: ${eatenCal.toStringAsFixed(0)} kcal '
          '(${eatenPro.toStringAsFixed(0)}g protein, ${eatenCarbs.toStringAsFixed(0)}g carbs, ${eatenFats.toStringAsFixed(0)}g fats).';
    } catch (e) {
      return 'DATABASE QUERY ERROR: $e';
    }
  }

  // Send text message to Gemini with live user nutrition context & auto-titling
  Future<String> sendMessage(String conversationId, String text) async {
    final conv = await _supabase
        .from('ai_conversations')
        .select('title')
        .eq('id', conversationId)
        .single();

    if (conv['title'] == 'New Chat' ||
        conv['title'] == 'Fitness & Nutrition Coach') {
      await updateConversationTitle(conversationId, text);
    }

    await _supabase.from('ai_messages').insert({
      'conversation_id': conversationId,
      'sender': 'user',
      'message_content': text,
    });

    final userContext = await _buildUserContext();

    // Inject the live database stats directly into the prompt so Gemini ALWAYS reads them
    final enrichedPrompt =
        '''
$userContext

User Question: $text
''';

    final reply = await _callGemini(
      parts: [
        {'text': enrichedPrompt},
      ],
      systemInstruction:
          'You are an integrated AI Fitness & Nutrition Coach inside the user\'s tracking app. '
          'You HAVE direct access to their live food log and calorie totals shown under LIVE APP DATABASE STATS FOR THIS USER. '
          'Never say you cannot see their food log—use the exact numbers provided in LIVE APP DATABASE STATS. '
          'Keep answers concise, encouraging, and tailored to Filipino foods and workouts. '
          'Use plain text only—do not use markdown formatting like **bold**, *italics*, or # headings.'
          'Strictly report ONLY the exact numbers in LIVE APP DATABASE STATS—never guess or invent calories or goals. ',
    );

    await _supabase.from('ai_messages').insert({
      'conversation_id': conversationId,
      'sender': 'ai',
      'message_content': reply,
    });

    return reply;
  }

  Future<Map<String, dynamic>> scanMealPhoto({
    required String conversationId,
    required Uint8List imageBytes,
    required String fileName,
  }) async {
    final userId = _supabase.auth.currentUser!.id;
    final storagePath =
        '$userId/${DateTime.now().millisecondsSinceEpoch}_$fileName';

    await _supabase.storage
        .from('meal-scans')
        .uploadBinary(
          storagePath,
          imageBytes,
          fileOptions: const FileOptions(contentType: 'image/jpeg'),
        );

    final userMsg = await _supabase
        .from(SupabaseConstants.aiMessages)
        .insert({
          'conversation_id': conversationId,
          'sender': 'user',
          'message_content': '📷 [Uploaded a meal photo for analysis]',
        })
        .select('id')
        .single();

    final scan = await _supabase
        .from(SupabaseConstants.aiFoodScans)
        .insert({
          'user_id': userId,
          'message_id': userMsg['id'],
          'image_path': storagePath,
          'status': 'pending',
        })
        .select('id')
        .single();

    const prompt = '''
Identify every food item in this photo and estimate its portion and macros.
Return ONLY a JSON array using this exact schema:
[
  {
    "food_name": "Steamed White Rice",
    "quantity_g": 150,
    "calories": 195,
    "protein": 4.0,
    "carbs": 42.3,
    "fats": 0.4,
    "confidence": 0.9
  }
]
''';

    final rawJson = await _callGemini(
      parts: [
        {'text': prompt},
        {
          'inline_data': {
            'mime_type': 'image/jpeg',
            'data': base64Encode(imageBytes),
          },
        },
      ],
      jsonMode: true,
    );

    final List<dynamic> parsedItems = jsonDecode(rawJson);
    final List<Map<String, dynamic>> stagedItems = [];

    for (final item in parsedItems) {
      final inserted = await _supabase
          .from(SupabaseConstants.aiFoodScanItems)
          .insert({
            'scan_id': scan['id'],
            'suggested_food_name': item['food_name'] ?? 'Unknown Food',
            'estimated_quantity_g':
                (item['quantity_g'] as num?)?.toDouble() ?? 100.0,
            'estimated_calories': (item['calories'] as num?)?.toDouble() ?? 0.0,
            'estimated_protein': (item['protein'] as num?)?.toDouble() ?? 0.0,
            'estimated_carbs': (item['carbs'] as num?)?.toDouble() ?? 0.0,
            'estimated_fats': (item['fats'] as num?)?.toDouble() ?? 0.0,
            'confidence': (item['confidence'] as num?)?.toDouble() ?? 0.8,
            'is_confirmed': false,
          })
          .select()
          .single();
      stagedItems.add(inserted);
    }

    final summaryText = stagedItems.isEmpty
        ? "I couldn't clearly detect food items in that photo. Try taking a clearer shot!"
        : "I detected ${stagedItems.map((e) => e['suggested_food_name']).join(', ')}. Review and confirm below to log it!";

    await _supabase.from(SupabaseConstants.aiMessages).insert({
      'conversation_id': conversationId,
      'sender': 'ai',
      'message_content': summaryText,
    });

    return {'scan_id': scan['id'], 'items': stagedItems};
  }

  Future<void> confirmScannedItems({
    required String scanId,
    required List<Map<String, dynamic>> items,
    required String mealType,
  }) async {
    final userId = _supabase.auth.currentUser!.id;

    for (final item in items) {
      final mealLog = await _supabase
          .from(SupabaseConstants.mealLogs)
          .insert({
            'user_id': userId,
            'food_name_snapshot': item['suggested_food_name'],
            'quantity_g': item['estimated_quantity_g'],
            'calories': item['estimated_calories'],
            'protein': item['estimated_protein'],
            'carbs': item['estimated_carbs'],
            'fats': item['estimated_fats'],
            'meal_type': mealType,
          })
          .select('id')
          .single();

      await _supabase
          .from(SupabaseConstants.aiFoodScanItems)
          .update({'is_confirmed': true, 'meal_log_id': mealLog['id']})
          .eq('id', item['id']);
    }

    await _supabase
        .from(SupabaseConstants.aiFoodScans)
        .update({'status': 'reviewed'})
        .eq('id', scanId);
  }
}
