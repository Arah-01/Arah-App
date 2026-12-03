import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import '../../app/theme/midnight_scope.dart';
import '../../app/theme/midnight_teal.dart';
import 'widgets/chat_widgets.dart';

class ChatMessage {
  final String text;
  final bool isMe;
  final DateTime timestamp;

  ChatMessage({required this.text, required this.isMe, required this.timestamp});
}

class ChatbotScreen extends StatefulWidget {
  const ChatbotScreen({super.key});

  @override
  State<ChatbotScreen> createState() => _ChatbotScreenState();
}

class _ChatbotScreenState extends State<ChatbotScreen> {
  final List<ChatMessage> _messages = [];
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  bool _isTyping = false;

  final List<String> _suggestions = [
    "How to post a request?",
    "Is payment secure?",
    "How to contact a seller?",
    "Contact support"
  ];

  @override
  void initState() {
    super.initState();
    _messages.add(
      ChatMessage(
        text: "Hi! I am the Arah AI Assistant. How can I help you today?",
        isMe: false,
        timestamp: DateTime.now(),
      ),
    );
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _handleSend(String text) {
    if (text.trim().isEmpty) return;
    _controller.clear();
    
    setState(() {
      _messages.add(ChatMessage(text: text, isMe: true, timestamp: DateTime.now()));
      _isTyping = true;
    });
    _scrollToBottom();

    // Simulate bot reply
    Timer(const Duration(seconds: 1), () {
      if (!mounted) return;
      final reply = _getBotResponse(text);
      setState(() {
        _isTyping = false;
        _messages.add(ChatMessage(text: reply, isMe: false, timestamp: DateTime.now()));
      });
      _scrollToBottom();
    });
  }

  String _getBotResponse(String query) {
    final clean = query.toLowerCase();
    if (clean.contains("post") || clean.contains("request") || clean.contains("create")) {
      return "To post a task request, go to the Home screen (Discover) and tap the '+' floating action button in the bottom right corner. Fill in the details, budget, and click 'Post Request'.";
    }
    if (clean.contains("payment") || clean.contains("secure") || clean.contains("pay")) {
      return "All payments on Arah are secure. The funds are held safely in escrow and only released to the seller once you approve the completed task. Arah takes a 9% platform commission from the payout, so the seller receives 91% of the order amount.";
    }
    if (clean.contains("contact") || clean.contains("seller") || clean.contains("chat")) {
      return "You can communicate with a seller by tapping 'Chat' on the task or 'Message to Bid' on the workspace screen. This opens a real-time messaging channel.";
    }
    if (clean.contains("support") || clean.contains("help") || clean.contains("email")) {
      return "Our support team is available 24/7. You can reach out directly via email at support@arahapp.com.";
    }
    if (clean.contains("hello") || clean.contains("hi") || clean.contains("hey")) {
      return "Hello! How can I assist you with Arah App today?";
    }
    return "I'm sorry, I didn't quite catch that. You can try tapping one of the suggested questions below or email support@arahapp.com for help!";
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: MTScope.theme,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: MT.overlay,
        child: Scaffold(
          backgroundColor: MT.bg,
          appBar: AppBar(
            automaticallyImplyLeading: false,
            backgroundColor: MT.bg,
            surfaceTintColor: Colors.transparent,
            scrolledUnderElevation: 0,
            elevation: 0,
            leadingWidth: 52,
            titleSpacing: 0,
            leading: IconButton(
              tooltip: 'Back',
              icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
              onPressed: () => Navigator.pop(context),
            ),
            title: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: MT.champagne.withValues(alpha: 0.14),
                  ),
                  child: const Icon(Icons.auto_awesome_rounded,
                      color: MT.champagne, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('Arah Assistant',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: MT.title.copyWith(fontSize: 16.5)),
                      Row(
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: const BoxDecoration(
                                color: MT.sage, shape: BoxShape.circle),
                          ),
                          const SizedBox(width: 5),
                          Text('AI Bot - active',
                              style: MT.caption.copyWith(
                                  fontSize: 12, color: MT.sage)),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            bottom: const PreferredSize(
              preferredSize: Size.fromHeight(1),
              child: Divider(height: 1, thickness: 1, color: MT.border),
            ),
          ),
          body: Column(
            children: [
              Expanded(
                child: ListView.builder(
                  controller: _scrollController,
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
                  itemCount: _messages.length,
                  itemBuilder: (context, index) {
                    final message = _messages[index];
                    final prev = index > 0 ? _messages[index - 1] : null;
                    return Padding(
                      padding: EdgeInsets.only(
                          top: (prev != null && prev.isMe == message.isMe)
                              ? 2
                              : 8),
                      child: _buildMessageBubble(message),
                    );
                  },
                ),
              ),
              if (_isTyping)
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      "Arah Assistant is typing...",
                      style: MT.caption.copyWith(fontStyle: FontStyle.italic),
                    ),
                  ),
                ),
              _buildSuggestionsList(),
              _buildInput(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMessageBubble(ChatMessage msg) {
    return ChatBubbleShell(
      isMe: msg.isMe,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Text(
        msg.text,
        style: MT.body.copyWith(
          color: msg.isMe ? MT.bg : MT.text,
          fontSize: 14.5,
          height: 1.4,
        ),
      ),
    );
  }

  Widget _buildSuggestionsList() {
    return SizedBox(
      height: 52,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        itemCount: _suggestions.length,
        itemBuilder: (context, index) {
          final suggestion = _suggestions[index];
          return Padding(
            padding: const EdgeInsets.only(right: 8.0),
            child: ActionChip(
              label: Text(
                suggestion,
                style: MT.label.copyWith(
                    color: MT.champagne,
                    fontSize: 13,
                    fontWeight: FontWeight.w500),
              ),
              backgroundColor: MT.card,
              side: BorderSide(color: MT.champagne.withValues(alpha: 0.45)),
              shape: const StadiumBorder(),
              onPressed: () => _handleSend(suggestion),
            ),
          );
        },
      ),
    );
  }

  Widget _buildInput() {
    return ChatInputBar(
      controller: _controller,
      hint: 'Ask something...',
      multiline: false,
      onSend: () => _handleSend(_controller.text),
    );
  }
}
