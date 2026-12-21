import 'package:flutter/material.dart';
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
        const Duration(seconds: 10),
      );
      final msgs = await _aiService
          .fetchMessages(convId)
          .timeout(const Duration(seconds: 10));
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
            backgroundColor: Colors.redAccent,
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
            backgroundColor: Colors.redAccent,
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
            backgroundColor: Colors.redAccent,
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
      backgroundColor: const Color(0xFF1E1E30),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'AI Meal Scan Suggestions',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Confirm detected items to save them into your daily meal logs.',
                    style: TextStyle(color: Colors.white60, fontSize: 13),
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    initialValue: mealType,
                    dropdownColor: const Color(0xFF141422),
                    style: const TextStyle(color: Colors.white),
                    decoration: const InputDecoration(
                      labelText: 'Meal Type',
                      labelStyle: TextStyle(color: Colors.white70),
                      border: OutlineInputBorder(),
                    ),
                    items: const [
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
                  const SizedBox(height: 16),
                  ...items.map(
                    (item) => Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF141422),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              '${item['suggested_food_name']} (${item['estimated_quantity_g']}g)',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          Text(
                            '${(item['estimated_calories'] as num).toStringAsFixed(0)} kcal',
                            style: const TextStyle(
                              color: Color(0xFF7B61FF),
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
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
                          const SnackBar(
                            content: Text(
                              'Meal confirmed and added to your daily log!',
                            ),
                            backgroundColor: Colors.green,
                          ),
                        );
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF6C63FF),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(30),
                      ),
                    ),
                    child: const Text(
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
        backgroundColor: const Color(0xFF1E1E30),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (ctx) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Past Conversations',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _startNewChat();
                      },
                      icon: const Icon(
                        Icons.add,
                        color: Color(0xFF7B61FF),
                        size: 18,
                      ),
                      label: const Text(
                        'New Chat',
                        style: TextStyle(
                          color: Color(0xFF7B61FF),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (conversations.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Text(
                      'No past chats yet.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white54),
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
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 8,
                          ),
                          leading: Icon(
                            Icons.chat_bubble_outline,
                            color: isCurrent
                                ? const Color(0xFF7B61FF)
                                : Colors.white54,
                          ),
                          title: Text(
                            conv['title'] ?? 'Chat',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: isCurrent
                                  ? const Color(0xFF7B61FF)
                                  : Colors.white,
                              fontWeight: isCurrent
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                            ),
                          ),
                          trailing: isCurrent
                              ? const Text(
                                  'Active',
                                  style: TextStyle(
                                    color: Colors.white38,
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
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  Widget _promptChip(String label) {
    return ActionChip(
      backgroundColor: const Color(0xFF1E1E30),
      side: const BorderSide(color: Color(0xFF6C63FF)),
      label: Text(
        label,
        style: const TextStyle(color: Colors.white, fontSize: 12),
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
      return const Center(child: CircularProgressIndicator());
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextButton.icon(
                onPressed: _openChatHistoryModal,
                icon: const Icon(
                  Icons.history,
                  color: Colors.white70,
                  size: 18,
                ),
                label: const Text(
                  'Past Chats',
                  style: TextStyle(
                    color: Colors.white70,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: _startNewChat,
                icon: const Icon(
                  Icons.add_comment_outlined,
                  color: Color(0xFF7B61FF),
                  size: 18,
                ),
                label: const Text(
                  'New Chat',
                  style: TextStyle(
                    color: Color(0xFF7B61FF),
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
                  padding: const EdgeInsets.all(24.0),
                  child: Column(
                    children: [
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1E1E30),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Column(
                          children: [
                            Icon(
                              Icons.auto_awesome,
                              color: Color(0xFF7B61FF),
                              size: 36,
                            ),
                            SizedBox(height: 12),
                            Text(
                              'Your Personal AI Fitness & Nutrition Coach',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            SizedBox(height: 8),
                            Text(
                              '• Ask for meal ideas or workout advice\n'
                              '• Tap the camera icon below to scan a meal photo and auto-log its calories & macros',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 13,
                                height: 1.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      const Text(
                        'Try asking:',
                        style: TextStyle(color: Colors.white54, fontSize: 13),
                      ),
                      const SizedBox(height: 10),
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
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  itemCount: _messages.length,
                  itemBuilder: (context, index) {
                    final msg = _messages[index];
                    final isUser = msg['sender'] == 'user';
                    return Align(
                      alignment: isUser
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        constraints: BoxConstraints(
                          maxWidth: MediaQuery.of(context).size.width * 0.78,
                        ),
                        decoration: BoxDecoration(
                          color: isUser
                              ? const Color(0xFF6C63FF)
                              : const Color(0xFF1E1E30),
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
                              const SizedBox(height: 8),
                            ],
                            Text(
                              msg['message_content'] ?? '',
                              style: const TextStyle(
                                color: Colors.white,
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
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 6),
            child: Text(
              'AI Coach is thinking...',
              style: TextStyle(color: Colors.white54, fontSize: 12),
            ),
          ),
        Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
          color: const Color(0xFF141422),
          child: Row(
            children: [
              PopupMenuButton<ImageSource>(
                icon: const Icon(Icons.photo_camera, color: Color(0xFF7B61FF)),
                tooltip: 'Scan Meal Photo',
                color: const Color(0xFF1E1E30),
                onSelected: (source) => _handlePickImage(source),
                itemBuilder: (context) => const [
                  PopupMenuItem(
                    value: ImageSource.camera,
                    child: Row(
                      children: [
                        Icon(Icons.camera_alt, color: Colors.white70, size: 20),
                        SizedBox(width: 10),
                        Text(
                          'Take Photo',
                          style: TextStyle(color: Colors.white),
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
                          color: Colors.white70,
                          size: 20,
                        ),
                        SizedBox(width: 10),
                        Text(
                          'Choose from Gallery',
                          style: TextStyle(color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              Expanded(
                child: TextField(
                  controller: _msgController,
                  style: const TextStyle(color: Colors.white),
                  onSubmitted: (_) => _handleSendText(),
                  decoration: InputDecoration(
                    hintText: 'Ask AI Coach...',
                    hintStyle: const TextStyle(color: Colors.white38),
                    filled: true,
                    fillColor: const Color(0xFF1E1E30),
                    contentPadding: const EdgeInsets.symmetric(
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
              const SizedBox(width: 8),
              CircleAvatar(
                backgroundColor: const Color(0xFF6C63FF),
                child: IconButton(
                  icon: const Icon(Icons.send, color: Colors.white, size: 18),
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
