import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

import 'package:image_picker/image_picker.dart';

import '../services/ai_coach_service.dart';

class AiCoachView extends StatefulWidget {
  const AiCoachView({super.key});

  @override
  State<AiCoachView> createState() => _AiCoachViewState();
}

class _AiCoachViewState extends State<AiCoachView> {
  final _aiService = AiCoachService();
  final _msgController = TextEditingController();
  final _picker = ImagePicker();

  String? _conversationId;
  List<Map<String, dynamic>> _messages = [];
  bool _isLoading = true;
  bool _isSending = false;
  bool _isLoadingHistory = false;

  @override
  void initState() {
    super.initState();
    _initChat();
  }

  Future<void> _initChat() async {
    try {
      final convId = await _aiService.getOrCreateConversation().timeout(
        Duration(seconds: 10),
      );
      final msgs = await _aiService
          .fetchMessages(convId)
          .timeout(Duration(seconds: 10));
      if (mounted) {
        setState(() {
          _conversationId = convId;
          _messages = msgs;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not load chat: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  Future<void> _handleSendText() async {
    final text = _msgController.text.trim();
    if (text.isEmpty || _conversationId == null || _isSending) return;

    _msgController.clear();
    setState(() {
      _messages.add({'sender': 'user', 'message_content': text});
      _isSending = true;
    });

    try {
      final reply = await _aiService.sendMessage(_conversationId!, text);
      if (mounted) {
        setState(() {
          _messages.add({'sender': 'ai', 'message_content': reply});
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('AI Error: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  Future<void> _handlePickImage(ImageSource source) async {
    if (_conversationId == null || _isSending) return;
    final picked = await _picker.pickImage(source: source, imageQuality: 75);
    if (picked == null) return;

    final bytes = await picked.readAsBytes();
    setState(() {
      _messages.add({
        'sender': 'user',
        'message_content': '📷 Analyzing meal photo...',
        'image_bytes': bytes,
      });
      _isSending = true;
    });

    try {
      final result = await _aiService.scanMealPhoto(
        conversationId: _conversationId!,
        imageBytes: bytes,
        fileName: picked.name,
      );

      final updatedMsgs = await _aiService.fetchMessages(_conversationId!);
      // Re-attach the image bytes to the latest user photo message so the picture stays visible
      final lastUserIdx = updatedMsgs.lastIndexWhere(
        (m) => m['sender'] == 'user',
      );
      if (lastUserIdx != -1) {
        updatedMsgs[lastUserIdx]['image_bytes'] = bytes;
      }

      if (mounted) setState(() => _messages = updatedMsgs);

      final items = List<Map<String, dynamic>>.from(result['items'] ?? []);
      if (items.isNotEmpty && mounted) {
        _showScanConfirmModal(result['scan_id'], items);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Scan Error: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  void _showScanConfirmModal(String scanId, List<Map<String, dynamic>> items) {
    String mealType = 'lunch';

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
              padding: EdgeInsets.all(24.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'AI Meal Scan Suggestions',
                    style: TextStyle(
                      color: AppColors.of(context).text,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(height: 6),
                  Text(
                    'Confirm detected items to save them into your daily meal logs.',
                    style: TextStyle(
                      color: AppColors.of(context).muted,
                      fontSize: 13,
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
                  ...items.map(
                    (item) => Container(
                      margin: EdgeInsets.only(bottom: 8),
                      padding: EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.of(context).background,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              '${item['suggested_food_name']} (${item['estimated_quantity_g']}g)',
                              style: TextStyle(
                                color: AppColors.of(context).text,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          Text(
                            '${(item['estimated_calories'] as num).toStringAsFixed(0)} kcal',
                            style: TextStyle(
                              color: AppColors.secondary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () async {
                      await _aiService.confirmScannedItems(
                        scanId: scanId,
                        items: items,
                        mealType: mealType,
                      );
                      if (ctx.mounted) Navigator.pop(ctx);
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Meal confirmed and added to your daily log!',
                            ),
                            backgroundColor: AppColors.success,
                          ),
                        );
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
                    child: Text(
                      'Confirm & Log Meal',
                      style: TextStyle(fontWeight: FontWeight.bold),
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

  Future<void> _startNewChat() async {
    setState(() => _isLoading = true);
    try {
      final newId = await _aiService.createNewConversation();
      if (mounted) {
        setState(() {
          _conversationId = newId;
          _messages = [];
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _openChatHistoryModal() async {
    if (_isLoadingHistory) return;
    setState(() => _isLoadingHistory = true);

    try {
      final conversations = await _aiService.fetchConversations();
      if (!mounted) return;
      setState(() => _isLoadingHistory = false);

      showModalBottomSheet(
        context: context,
        backgroundColor: AppColors.of(context).surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (ctx) {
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
                      'Past Conversations',
                      style: TextStyle(
                        color: AppColors.of(context).text,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _startNewChat();
                      },
                      icon: Icon(
                        Icons.add,
                        color: AppColors.secondary,
                        size: 18,
                      ),
                      label: Text(
                        'New Chat',
                        style: TextStyle(
                          color: AppColors.secondary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 12),
                if (conversations.isEmpty)
                  Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Text(
                      'No past chats yet.',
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
                      itemCount: conversations.length,
                      itemBuilder: (context, index) {
                        final conv = conversations[index];
                        final isCurrent = conv['id'] == _conversationId;
                        return ListTile(
                          contentPadding: EdgeInsets.symmetric(horizontal: 8),
                          leading: Icon(
                            Icons.chat_bubble_outline,
                            color: isCurrent
                                ? AppColors.secondary
                                : AppColors.of(context).muted,
                          ),
                          title: Text(
                            conv['title'] ?? 'Chat',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: isCurrent
                                  ? AppColors.secondary
                                  : AppColors.of(context).text,
                              fontWeight: isCurrent
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                            ),
                          ),
                          trailing: isCurrent
                              ? Text(
                                  'Active',
                                  style: TextStyle(
                                    color: AppColors.of(context).muted,
                                    fontSize: 12,
                                  ),
                                )
                              : null,
                          onTap: () async {
                            Navigator.pop(ctx);
                            setState(() => _isLoading = true);
                            final msgs = await _aiService.fetchMessages(
                              conv['id'],
                            );
                            if (mounted) {
                              setState(() {
                                _conversationId = conv['id'];
                                _messages = msgs;
                                _isLoading = false;
                              });
                            }
                          },
                        );
                      },
                    ),
                  ),
              ],
            ),
          );
        },
      );
    } catch (e) {
      if (mounted) {
        setState(() => _isLoadingHistory = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading chats: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  Widget _promptChip(String label) {
    return ActionChip(
      backgroundColor: AppColors.of(context).surface,
      side: BorderSide(color: AppColors.primary),
      label: Text(
        label,
        style: TextStyle(color: AppColors.of(context).text, fontSize: 12),
      ),
      onPressed: () {
        _msgController.text = label;
        _handleSendText();
      },
    );
  }

  @override
  void dispose() {
    _msgController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Center(child: CircularProgressIndicator());
    }

    return Column(
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 16.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextButton.icon(
                onPressed: _openChatHistoryModal,
                icon: Icon(
                  Icons.history,
                  color: AppColors.of(context).muted,
                  size: 18,
                ),
                label: Text(
                  'Past Chats',
                  style: TextStyle(
                    color: AppColors.of(context).muted,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: _startNewChat,
                icon: Icon(
                  Icons.add_comment_outlined,
                  color: AppColors.secondary,
                  size: 18,
                ),
                label: Text(
                  'New Chat',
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
          child: _messages.isEmpty
              ? SingleChildScrollView(
                  padding: EdgeInsets.all(24.0),
                  child: Column(
                    children: [
                      SizedBox(height: 16),
                      Container(
                        padding: EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.of(context).surface,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Column(
                          children: [
                            Icon(
                              Icons.auto_awesome,
                              color: AppColors.secondary,
                              size: 36,
                            ),
                            SizedBox(height: 12),
                            Text(
                              'Your Personal AI Fitness & Nutrition Coach',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: AppColors.of(context).text,
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            SizedBox(height: 8),
                            Text(
                              '• Ask for meal ideas or workout advice\n'
                              '• Tap the camera icon below to scan a meal photo and auto-log its calories & macros',
                              style: TextStyle(
                                color: AppColors.of(context).muted,
                                fontSize: 13,
                                height: 1.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(height: 20),
                      Text(
                        'Try asking:',
                        style: TextStyle(
                          color: AppColors.of(context).muted,
                          fontSize: 13,
                        ),
                      ),
                      SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        alignment: WrapAlignment.center,
                        children: [
                          _promptChip('High-protein Filipino breakfast ideas'),
                          _promptChip(
                            'How much rice should I eat to lose weight?',
                          ),
                          _promptChip('15-minute beginner home workout'),
                        ],
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  itemCount: _messages.length,
                  itemBuilder: (context, index) {
                    final msg = _messages[index];
                    final isUser = msg['sender'] == 'user';
                    return Align(
                      alignment: isUser
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: Container(
                        margin: EdgeInsets.only(bottom: 10),
                        padding: EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        constraints: BoxConstraints(
                          maxWidth: MediaQuery.of(context).size.width * 0.78,
                        ),
                        decoration: BoxDecoration(
                          color: isUser
                              ? AppColors.primary
                              : AppColors.of(context).surface,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (msg['image_bytes'] != null) ...[
                              ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: Image.memory(
                                  msg['image_bytes'],
                                  width: 200,
                                  height: 160,
                                  fit: BoxFit.cover,
                                ),
                              ),
                              SizedBox(height: 8),
                            ],
                            Text(
                              msg['message_content'] ?? '',
                              style: TextStyle(
                                color: AppColors.of(context).text,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
        if (_isSending)
          Padding(
            padding: EdgeInsets.symmetric(vertical: 6),
            child: Text(
              'AI Coach is thinking...',
              style: TextStyle(
                color: AppColors.of(context).muted,
                fontSize: 12,
              ),
            ),
          ),
        Container(
          padding: EdgeInsets.fromLTRB(
            12,
            8,
            12,
            16 + 96 + MediaQuery.of(context).padding.bottom,
          ),
          color: AppColors.of(context).background,
          child: Row(
            children: [
              PopupMenuButton<ImageSource>(
                icon: Icon(Icons.photo_camera, color: AppColors.secondary),
                tooltip: 'Scan Meal Photo',
                color: AppColors.of(context).surface,
                onSelected: (source) => _handlePickImage(source),
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: ImageSource.camera,
                    child: Row(
                      children: [
                        Icon(
                          Icons.camera_alt,
                          color: AppColors.of(context).muted,
                          size: 20,
                        ),
                        SizedBox(width: 10),
                        Text(
                          'Take Photo',
                          style: TextStyle(color: AppColors.of(context).text),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: ImageSource.gallery,
                    child: Row(
                      children: [
                        Icon(
                          Icons.photo_library,
                          color: AppColors.of(context).muted,
                          size: 20,
                        ),
                        SizedBox(width: 10),
                        Text(
                          'Choose from Gallery',
                          style: TextStyle(color: AppColors.of(context).text),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              Expanded(
                child: TextField(
                  controller: _msgController,
                  style: TextStyle(color: AppColors.of(context).text),
                  onSubmitted: (_) => _handleSendText(),
                  decoration: InputDecoration(
                    hintText: 'Ask AI Coach...',
                    hintStyle: TextStyle(color: AppColors.of(context).muted),
                    filled: true,
                    fillColor: AppColors.of(context).surface,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              SizedBox(width: 8),
              CircleAvatar(
                backgroundColor: AppColors.primary,
                child: IconButton(
                  icon: const Icon(
                    Icons.send,
                    color: AppColors.onPrimary,
                    size: 18,
                  ),
                  onPressed: _handleSendText,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
