import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../app/brand/arah_logo.dart';
import '../../app/theme/midnight_scope.dart';
import '../../app/theme/midnight_teal.dart';
import '../../app/widgets/bottom_nav_bar.dart';
import '../../models/chat_room_model.dart';
import '../../provider/user_provider.dart';
import '../../services/firestore_service.dart';
import '../../utils/payment_wording.dart';
import 'chat_screen.dart';
import 'chatbot_screen.dart';
import 'widgets/chat_widgets.dart';

class ChatListScreen extends StatefulWidget {
  final bool isSeller;
  const ChatListScreen({super.key, this.isSeller = false});

  @override
  State<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends State<ChatListScreen> {
  final FirestoreService _firestoreService = FirestoreService();

  // The rooms stream is created once per user (not on every rebuild), so a
  // rebuild never flashes the loading state again. Same query as before.
  Stream<List<ChatRoom>>? _roomsStream;
  String _roomsStreamUid = '';

  Stream<List<ChatRoom>> _roomsFor(String uid) {
    if (_roomsStream == null || _roomsStreamUid != uid) {
      _roomsStreamUid = uid;
      _roomsStream = _firestoreService.fetchChatRooms(uid);
    }
    return _roomsStream!;
  }

  void _openAssistant() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ChatbotScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final userProvider = context.watch<UserProvider>();
    final uid = userProvider.uid;

    return Theme(
      data: MTScope.theme,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: MT.overlay,
        child: Scaffold(
          backgroundColor: MT.bg,
          bottomNavigationBar: ArahBottomNavBar(
            currentIndex: 2,
            isSeller: widget.isSeller,
            midnight: true,
          ),
          body: SafeArea(
            bottom: false,
            child: StreamBuilder<List<ChatRoom>>(
              stream: _roomsFor(uid),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return _page(const ChatListSkeleton());
                }

                if (snapshot.hasError) {
                  return _page(
                    const ChatStateView(
                      icon: Icon(Icons.cloud_off_rounded,
                          size: 44, color: MT.sage),
                      title: 'Failed to load chats',
                      message: 'Check your connection and try again.',
                    ),
                  );
                }

                final chats = snapshot.data ?? [];
                final unreadTotal = chats.fold<int>(
                    0, (sum, c) => sum + (c.unreadCounts[uid] ?? 0));

                if (chats.isEmpty) {
                  return _page(
                    ListView(
                      children: [
                        ChatAssistantTile(onTap: _openAssistant),
                        const SizedBox(height: 24),
                        const ChatStateViewInline(
                          icon: ArahSymbol(size: 52, color: MT.elevated),
                          title: 'No conversations yet',
                          message:
                              'Start a chat by tapping "Message to Bid"\nor "Contact Seller" on a task.',
                        ),
                      ],
                    ),
                    unreadTotal: 0,
                  );
                }

                return _page(
                  ListView.builder(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.only(bottom: 16),
                    itemCount: chats.length + 1,
                    itemBuilder: (context, index) {
                      if (index == 0) {
                        return ChatAssistantTile(onTap: _openAssistant);
                      }

                      final chat = chats[index - 1];
                      final otherUid = chat.participants.firstWhere(
                        (p) => p != uid,
                        orElse: () => '',
                      );

                      return FutureBuilder<Map<String, String>>(
                        future: _firestoreService.getUserBasicInfo(otherUid),
                        builder: (context, infoSnap) {
                          final name = infoSnap.data?['name'] ?? '...';
                          final photoUrl = infoSnap.data?['photoUrl'] ?? '';
                          final unread = chat.unreadCounts[uid] ?? 0;

                          return _buildChatTile(
                            context: context,
                            chat: chat,
                            otherUid: otherUid,
                            name: name,
                            photoUrl: photoUrl,
                            unread: unread,
                            currentUid: uid,
                            loadingName: infoSnap.data == null,
                          );
                        },
                      );
                    },
                  ),
                  unreadTotal: unreadTotal,
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _page(Widget body, {int? unreadTotal}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ChatListHeader(unreadTotal: unreadTotal),
        Expanded(child: body),
      ],
    );
  }

  Widget _buildChatTile({
    required BuildContext context,
    required ChatRoom chat,
    required String otherUid,
    required String name,
    required String photoUrl,
    required int unread,
    required String currentUid,
    required bool loadingName,
  }) {
    final timeString = _formatTime(chat.lastMessageTimestamp);

    String preview = chat.lastMessage;

    if (chat.lastMessageSenderId == currentUid) {
      preview = "You: ${chat.lastMessage}";
    }

    // Reflect the block state in the list too (UserProvider is refreshed
    // whenever the user blocks/unblocks, and this screen watches it).
    if (context.read<UserProvider>().isUserBlocked(otherUid)) {
      preview = 'You blocked this user';
    }

    // Current user is the buyer when this screen is not seller mode.
    final hasBuyerContext = !widget.isSeller;

    return ChatListTile(
      name: name,
      photoUrl: photoUrl,
      preview: displayChatText(preview),
      time: timeString,
      unread: unread,
      loadingName: loadingName,
      onTap: () async {
        // Mark this chat as read first.
        try {
          await FirestoreService().markMessagesAsRead(
            chat.id,
            currentUid,
          );
        } catch (e) {
          debugPrint(
            'Failed to mark chat messages as read: $e',
          );
        }

        if (!context.mounted) return;

        // Then open the actual selected chat.
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ChatScreen(
              chatId: chat.id,
              otherUserId: otherUid,
              otherUserName: name,
              otherUserPhotoUrl: photoUrl,
              isBuyer: hasBuyerContext,
            ),
          ),
        );
      },
    );
  }

  String _formatTime(DateTime dt) {
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inDays == 0) {
      return DateFormat('HH:mm').format(dt);
    } else if (diff.inDays == 1) {
      return 'Yesterday';
    } else if (diff.inDays < 7) {
      return DateFormat('EEE').format(dt);
    } else {
      return DateFormat('dd/MM').format(dt);
    }
  }
}
