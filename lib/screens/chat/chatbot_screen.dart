import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import '../../app/theme/midnight_scope.dart';
import '../../app/theme/midnight_teal.dart';
import 'widgets/chat_widgets.dart';
import 'package:flutter/gestures.dart';
import 'package:url_launcher/url_launcher.dart';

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
    "How do payments work?",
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



String _getBotResponse(String message) {
  final text = message.toLowerCase().trim();

  bool hasAny(List<String> phrases) {
    return phrases.any((phrase) => text.contains(phrase));
  }

  // Greetings
  if (RegExp(r'^(hi|hello|hey|good morning|good evening)[!. ]*$')
      .hasMatch(text)) {
    return 'Hello! 👋 How can I help you with ARAH today?';
  }

  // Posting a request
  if (hasAny([
    'post a request', 'post request', 'create a request',
    'make a request', 'submit a request', 'publish a request',
    'how to post', 'how can i post', 'how do i post',
    'request on arah',
  ])) {
    return '''
To post a request on ARAH:

1. Log in to your Buyer account.
2. Open the Requests section.
3. Tap the button to create a new request.
4. Enter the request details and required information.
5. Submit your request.

Once published, sellers can view your request and respond to it.
''';
  }

  // Payment questions
  if (hasAny([
    'payment', 'secure payment', 'is it safe to pay',
    'is it safe', 'how to pay', 'how do i pay',
    'how can i pay', 'pay on arah', 'payment method',
    'refund', 'transaction',
  ])) {
    return '''
Payments are not available or verified in ARAH yet.

The app can't confirm that money was received, held, released or refunded.

For help with a payment question, please contact our support team.
''';
  }

  // Create Account
  if (hasAny([
    'create an account', 'sign up', 'register', 'registration',
  ])) {
    return '''
To create an ARAH account:

1. Open the ARAH application.
2. Select the Sign Up or Register option.
3. Enter the required information.
4. Follow the registration steps shown in the app.

If you face any registration issues, contact our support team.
''';
  }

  // Edit Profile
  if (hasAny([
    'edit profile', 'update profile', 'change my profile',
  ])) {
    return '''
To update your profile on ARAH:

1. Open the Profile section.
2. Select Edit Profile.
3. Update the information you want to change.
4. Save your changes.

Keeping your profile updated helps other users understand your skills and experience.
''';
  }

  // Add Skills
  if (hasAny([
    'add skills', 'update skills', 'edit skills',
  ])) {
    return '''
To update your skills:

1. Open your Profile.
2. Go to Edit Profile.
3. Find the Skills section.
4. Add or update your relevant skills.
5. Save your changes.
''';
  }

  // Find Sellers
  if (hasAny([
    'find sellers', 'search for sellers', 'browse sellers',
  ])) {
    return '''
To find Sellers on ARAH:

1. Explore the available seller profiles.
2. Review their skills and experience.
3. Check their profile details before choosing.

You can also explore Smart Matching when available.
''';
  }

  // Choose the Right Seller
  if (hasAny([
    'choose a seller', 'select a seller', 'right seller',
  ])) {
    return '''
When choosing a Seller on ARAH, consider:

1. Relevant skills.
2. Previous experience.
3. Completed work.
4. Trust Score.
5. Available feedback.

Choose a Seller whose experience matches your task requirements.
''';
  }

  // Track Orders
  if (hasAny([
    'track my order', 'order status', 'check my orders',
  ])) {
    return '''
To check your orders:

1. Open the Orders section.
2. Select the relevant order.
3. Review its available details and current status.

If you notice an issue, contact our support team.
''';
  }

  // Browse Tasks
  if (hasAny([
    'browse tasks', 'find tasks', 'available tasks',
  ])) {
    return '''
As a Seller on ARAH, you can explore available tasks.

1. Open the relevant tasks section.
2. Browse the available opportunities.
3. Open a task to review its requirements.
4. Choose tasks that match your skills and experience.
''';
  }

  // Apply for a Task
  if (hasAny([
    'apply for a task', 'apply to a task',
    'how do i apply', 'how can i apply',
  ])) {
    return '''
To apply for a task on ARAH:

1. Log in to your Seller account.
2. Browse available tasks.
3. Open a task that matches your skills.
4. Review its requirements.
5. Use the available application option if eligible.
''';
  }

  // Manage Active Tasks
  if (hasAny([
    'manage my tasks', 'active tasks', 'ongoing tasks',
  ])) {
    return '''
To manage your tasks:

1. Open the relevant Tasks or Orders section.
2. Select the task you want to review.
3. Check its details and status.
4. Use the available options to manage your work.

Contact support if you encounter an issue.
''';
  }

  // Long-Term Seller
  if (hasAny([
    'long-term seller', 'long term seller',
  ])) {
    return '''
ARAH provides opportunities for sellers interested in longer-term working relationships.

Eligibility depends on ARAH's requirements.

Please check the information available in the app or contact support for the latest details.
''';
  }

  // Trust Score
  if (hasAny(['trust score'])) {
    return '''
Trust Score is part of ARAH's trust and credibility system.

You can check the Trust Score displayed in the relevant Profile section.

For details about how it is calculated, please refer to ARAH's official information or contact support.
''';
  }

  // Feedback
  if (hasAny(['feedback', 'my reviews', 'leave a review'])) {
    return '''
Feedback helps users understand other members' experiences on ARAH.

You can check the Feedback section on the relevant profile to view available feedback.
''';
  }

  // Contacting or messaging a seller
  if (hasAny([
    'contact a seller', 'contact seller',
    'message a seller', 'message seller',
    'chat with seller', 'chat a seller',
    'talk to a seller', 'talk with a seller',
    'send a message to seller',
    'how do i reach a seller', 'how can i reach a seller',
    'find a seller', 'seller contact',
  ])) {
    return '''
To contact a seller on ARAH:

1. Open the seller's profile or the relevant request.
2. Look for the Chat or Message option.
3. Tap it to open the conversation.
4. Send your message to discuss the task.

You can use the chat to communicate with the seller.
''';
  }

  // Contact a Buyer
  if (hasAny([
    'contact a buyer', 'message a buyer', 'chat with buyer',
  ])) {
    return '''
To contact a Buyer on ARAH:

1. Open the Buyer's profile or relevant task.
2. Look for the Chat or Message option.
3. Open the conversation.
4. Send your message.
''';
  }

  // Contact support
  if (hasAny([
    'contact support', 'contact the team',
    'talk to support', 'reach support',
    'customer service', 'customer support',
    'support team', 'report a problem',
    'report an issue', 'technical issue',
    'need human help', 'speak to someone',
  ])) {
    return '''
Need help with ARAH? You can reach our team through:

📧 Email: insidearah@gmail.com

💼 LinkedIn:
https://www.linkedin.com/company/arah-official/home/?viewAsMember=true

📸 Instagram:
https://instagram.com/_arahco

Feel free to contact us through any of these channels!
''';
  }

  // General support fallback
  if (hasAny(['help', 'problem', 'issue', 'something wrong'])) {
    return '''
I'll do my best to help!

You can ask me about posting requests, contacting sellers, payments, profiles, tasks, or Trust Score.

If you need direct assistance from the ARAH team, type "Contact support".
''';
  }

  // Default response
  return '''
I'm here to help you understand how ARAH works.

You can ask me about posting requests, contacting sellers, payments, creating an account, updating your profile, tasks, Trust Score, or getting support.
''';
}

@override
void dispose() {
  _controller.dispose();
  _scrollController.dispose();
  super.dispose();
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
  final style = MT.body.copyWith(
    color: msg.isMe ? MT.bg : MT.text,
    fontSize: 14.5,
    height: 1.4,
  );

  return ChatBubbleShell(
    isMe: msg.isMe,
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    child: msg.isMe
        ? Text(msg.text, style: style)
        : Text.rich(
            TextSpan(
              style: style,
              children: _buildMessageSpans(msg.text, style),
            ),
          ),
  );
}

List<InlineSpan> _buildMessageSpans(String text, TextStyle style) {
  final pattern = RegExp(
    r'https?://[^\s]+|[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}',
    caseSensitive: false,
  );

  final spans = <InlineSpan>[];
  int lastIndex = 0;

  for (final match in pattern.allMatches(text)) {
    if (match.start > lastIndex) {
      spans.add(TextSpan(
        text: text.substring(lastIndex, match.start),
      ));
    }

    final link = match.group(0)!;

    spans.add(
      WidgetSpan(
        alignment: PlaceholderAlignment.baseline,
        baseline: TextBaseline.alphabetic,
        child: InkWell(
          onTap: () => _openAssistantLink(link),
          child: Text(
            link,
            style: style.copyWith(
              color: MT.champagne,
              decoration: TextDecoration.underline,
              decorationColor: MT.champagne,
            ),
          ),
        ),
      ),
    );

    lastIndex = match.end;
  }

  if (lastIndex < text.length) {
    spans.add(TextSpan(text: text.substring(lastIndex)));
  }

  return spans;
}

Future<void> _openAssistantLink(String value) async {
  final Uri uri = value.contains('@') && !value.startsWith('http')
      ? Uri(scheme: 'mailto', path: value)
      : Uri.parse(value);

  try {
    final opened = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );

    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open this link.')),
      );
    }
  } catch (_) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Could not open this link.')),
    );
  }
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
