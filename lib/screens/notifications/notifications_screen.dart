import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../app/theme/midnight_scope.dart';
import '../../app/theme/midnight_teal.dart';
import '../../models/notification_model.dart';
import '../../provider/notification_provider.dart';
import '../../provider/order_provider.dart';
import '../../provider/user_provider.dart';
import '../../utils/order_rules.dart';
import '../../utils/payment_wording.dart';

import '../chat/chat_list_screen.dart';
import '../chat/chat_screen.dart';
import '../orders/my_orders_screen.dart';
import '../profile/contact_us_screen.dart';
import '../profile/user_profile_screen.dart';
import 'notification_widgets.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  IconData _iconForType(String type) {
    switch (type) {
      case 'opportunity':
        return Icons.work_outline;
      case 'application':
        return Icons.person_add_alt_1_outlined;
      case 'accepted':
        return Icons.check_circle_outline;
      case 'rejected':
        return Icons.cancel_outlined;
      case 'message':
        return Icons.chat_bubble_outline;
      case 'task_update':
        return Icons.update;
      case 'payment':
        return Icons.info_outline;
      case 'delivered':
        return Icons.local_shipping_outlined;
      case 'released':
        return Icons.info_outline;
      case 'refunded':
        return Icons.replay_outlined;
      default:
        return Icons.notifications_none;
    }
  }

  Color _colorForType(String type) {
    switch (type) {
      case 'accepted':
        return MT.sage;
      case 'rejected':
      case 'refunded':
        return MT.error;
      case 'task_update':
      case 'delivered':
        return MT.champagne;
      default:
        return MT.champagne;
    }
  }

  String _labelForType(String type) {
    switch (type) {
      case 'opportunity':
        return 'Opportunity';
      case 'application':
        return 'Application';
      case 'accepted':
        return 'Accepted';
      case 'rejected':
        return 'Rejected';
      case 'message':
        return 'Message';
      case 'task_update':
        return 'Task update';
      case 'payment':
        return 'Payment status';
      case 'delivered':
        return 'Delivered';
      case 'released':
        return 'Order update';
      case 'refunded':
        return 'Refund status';
      case 'review':
        return 'Review';
      case 'violation':
        return 'Account notice';
      default:
        return 'Notification';
    }
  }

  String _formatTimestamp(DateTime dt) {
    final now = DateTime.now();
    final diff = now.difference(dt);

    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';

    return DateFormat('MMM d').format(dt);
  }

  /// Calendar-day bucket used for grouping.
  String _groupFor(DateTime dt) {
    final now = DateTime.now();
    final today = DateTime.utc(now.year, now.month, now.day);
    final day = DateTime.utc(dt.year, dt.month, dt.day);
    final days = today.difference(day).inDays;

    if (days <= 0) return 'Today';
    if (days == 1) return 'Yesterday';
    if (days < 7) return 'This week';
    return 'Earlier';
  }

  void _handleTap(
    BuildContext context,
    NotificationModel notification,
  ) {
    // Mark as read
    context
        .read<NotificationProvider>()
        .readNotification(notification.id);

    final userProvider = context.read<UserProvider>();
    // allowedMode (not the raw currentMode) applies the seller age rule.
    final isSeller = userProvider.allowedMode == 'Seller';

    switch (notification.type) {
      case 'message':
        final chatId = notification.chatId;

        if (chatId == null || chatId.isEmpty) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ChatListScreen(
                isSeller: isSeller,
              ),
            ),
          );
          return;
        }

        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ChatScreen(
              chatId: chatId,
              otherUserId: notification.senderId ?? '',
              otherUserName:
                  notification.senderName ?? 'User',
            ),
          ),
        );
        break;

      case 'opportunity':
        // New opportunities live in the Find Work feed, which is the screen
        // this one was opened from. (Notifications don't carry a task id
        // yet — see backend notes — so we can't deep-link to the task.)
        Navigator.maybePop(context);
        break;

      case 'application':
      case 'accepted':
      case 'rejected':
      case 'task_update':
      case 'payment':
      case 'delivered':
      case 'released':
      case 'refunded':
        // Someone who can no longer sell must still be able to finish the
        // orders they already have.
        if (!userProvider.canSell &&
            OrderRules.isSellerSideNotification(
                notification.type, notification.title)) {
          _openExistingSellerWork(context, userProvider.uid);
          return;
        }
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => MyOrdersScreen(
              isSeller: isSeller,
            ),
          ),
        );
        break;

      case 'review':
        // Received reviews are listed on the profile.
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => UserProfileScreen(isSeller: isSeller),
          ),
        );
        break;

      case 'violation':
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const ContactUsScreen()),
        );
        break;

      default:
        break;
    }
  }

  /// Shows the seller's existing orders, then puts the shared order lists
  /// back to the buyer side.
  Future<void> _openExistingSellerWork(BuildContext context, String uid) async {
    final orders = context.read<OrderProvider>();
    final navigator = Navigator.of(context);
    orders.subscribeToOrders(uid, isSeller: true);
    await navigator.push(
      MaterialPageRoute(
        builder: (_) => const MyOrdersScreen(isSeller: true),
      ),
    );
    orders.subscribeToOrders(uid, isSeller: false);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<NotificationProvider>();
    final unread = provider.unreadCount;
    final compact = MediaQuery.sizeOf(context).width < 360;

    return Theme(
      data: MTScope.theme,
      child: Scaffold(
        backgroundColor: MT.bg,
        appBar: AppBar(
          backgroundColor: MT.bg,
          surfaceTintColor: Colors.transparent,
          scrolledUnderElevation: 0,
          elevation: 0,
          toolbarHeight: 68,
          titleSpacing: 0,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Notifications',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: MT.font,
                  color: MT.text,
                  fontWeight: FontWeight.w600,
                  fontSize: 20,
                ),
              ),
              if (!provider.isLoading && !provider.hasError)
                Text(
                  unread > 0 ? '$unread unread' : 'All caught up',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: MT.caption.copyWith(
                    color: unread > 0 ? MT.champagne : MT.textSecondary,
                    fontSize: 12,
                  ),
                ),
            ],
          ),
          actions: [
            if (unread > 0)
              compact
                  ? IconButton(
                      tooltip: 'Mark all read',
                      onPressed: () =>
                          context.read<NotificationProvider>().markAllAsRead(),
                      icon: const Icon(
                        Icons.done_all_rounded,
                        color: MT.champagne,
                      ),
                    )
                  : TextButton.icon(
                      onPressed: () =>
                          context.read<NotificationProvider>().markAllAsRead(),
                      icon: const Icon(Icons.done_all_rounded, size: 18),
                      label: const Text('Mark all read'),
                      style: TextButton.styleFrom(
                        foregroundColor: MT.champagne,
                        textStyle: const TextStyle(
                          fontFamily: MT.font,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
            const SizedBox(width: 8),
          ],
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: _buildBody(context, provider),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, NotificationProvider provider) {
    if (provider.isLoading) {
      return const NotificationsSkeleton();
    }

    if (provider.hasError) {
      return NotificationStateView(
        icon: Icons.cloud_off_rounded,
        accent: MT.error,
        title: "Couldn't load notifications",
        subtitle: 'Check your connection and try again.',
        actionLabel: 'Retry',
        onAction: provider.retry,
      );
    }

    if (provider.notifications.isEmpty) {
      return const NotificationStateView(
        icon: Icons.notifications_none_rounded,
        title: 'No notifications yet',
        subtitle:
            "You're all caught up. Updates about your orders, messages and "
            'opportunities will show up here.',
      );
    }

    // Flatten into section headers + cards, preserving provider order.
    final items = <Object>[];
    String? currentGroup;
    for (final n in provider.notifications) {
      final group = _groupFor(n.createdAt);
      if (group != currentGroup) {
        currentGroup = group;
        items.add(group);
      }
      items.add(n);
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];

        if (item is String) {
          return NotificationSectionHeader(label: item);
        }

        final notification = item as NotificationModel;
        final isMessage = notification.type == 'message';

        // Display only: the stored notification is never changed.
        final shown = displayNotificationText(
          type: notification.type,
          title: notification.title,
          message: notification.message,
        );

        String displayMessage;
        if (isMessage) {
          final sender = notification.senderName ?? 'User';
          final count = notification.messageCount;
          displayMessage = count > 1
              ? 'You have $count new messages from $sender'
              : 'You have a new message from $sender';
        } else {
          displayMessage = shown.message;
        }

        return NotificationCard(
          key: ValueKey(notification.id),
          icon: _iconForType(notification.type),
          accent: _colorForType(notification.type),
          categoryLabel: _labelForType(notification.type),
          title: isMessage ? 'New Messages' : shown.title,
          message: displayMessage,
          timestamp: _formatTimestamp(notification.createdAt),
          isUnread: !notification.isRead,
          badgeCount: isMessage ? notification.messageCount : 0,
          onTap: () => _handleTap(context, notification),
        );
      },
    );
  }
}
