import 'package:flutter/material.dart';

import '../../app/theme/midnight_teal.dart';
import '../../app/widgets/brand/arah_motion.dart';
import '../../provider/order_provider.dart';
import '../chat/chat_screen.dart';
import 'buyer_orders_widgets.dart'
    show BuyerActionButton, BuyerActionStyle, BuyerAvatar;

/// Presentation-only building blocks for the Seller Orders experience
/// ("My Work" list + order details). Generic controls (action button,
/// avatar) are shared with Buyer Orders so the two feel like one product;
/// everything seller-specific lives here.

/// The seller-facing journey of an order, in order.
const List<String> kSellerOrderSteps = [
  'Request',
  'Payment',
  'In progress',
  'Delivered',
  'Released',
];

/// Name of the buyer as the seller should see it.
String sellerOrderBuyerName(OrderModel o) =>
    o.buyerName.isNotEmpty ? o.buyerName : o.clientName;

/// Opens the order chat with the buyer (same routing rules the Orders
/// screens have always used).
void openSellerOrderChat(
    BuildContext context, OrderModel order, String currentUid) {
  final sorted = [currentUid, order.buyerId]..sort();
  final chatId =
      order.chatId.isNotEmpty ? order.chatId : '${sorted[0]}_${sorted[1]}';
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => ChatScreen(
        chatId: chatId,
        otherUserId: order.buyerId,
        otherUserName: sellerOrderBuyerName(order),
        taskId: order.taskId,
        taskTitle: order.title,
        taskPrice: order.price,
        isBuyer: false,
      ),
    ),
  );
}

/// How one order status looks and reads to a seller.
///
/// Colour language (shared with Buyer Orders): champagne = "your move",
/// sage = waiting on someone else / done, coral = didn't go through. Every
/// status also has its own icon and label.
class SellerOrderStatus {
  final String label;
  final IconData icon;
  final Color color;

  /// 1..5 position in [kSellerOrderSteps]; 0 when the status has none.
  final int step;

  /// The seller has something to do on this order.
  final bool needsAction;
  final bool isProblem;

  /// One short line for list cards.
  final String hint;

  /// Heading + body for the "what happens now" panel on the details page.
  final String noticeTitle;
  final String notice;

  const SellerOrderStatus._({
    required this.label,
    required this.icon,
    required this.color,
    required this.step,
    this.needsAction = false,
    this.isProblem = false,
    this.hint = '',
    this.noticeTitle = '',
    this.notice = '',
  });

  bool get isComplete => step == kSellerOrderSteps.length;

  factory SellerOrderStatus.of(String status) {
    switch (status) {
      case OrderStatus.pendingApproval:
        return const SellerOrderStatus._(
          label: 'New Request',
          icon: Icons.mark_email_unread_outlined,
          color: MT.champagne,
          step: 1,
          needsAction: true,
          hint: 'Review this request and accept or decline it.',
          noticeTitle: 'Awaiting request approval',
          notice: 'The buyer needs to accept your request before payment '
              'can be made.',
        );
      case OrderStatus.awaitingPayment:
        return const SellerOrderStatus._(
          label: 'Awaiting Payment',
          icon: Icons.hourglass_top_rounded,
          color: MT.sage,
          step: 2,
          hint: 'Accepted. Work starts once the buyer funds escrow.',
          noticeTitle: 'Waiting for payment',
          notice: 'The buyer has accepted — waiting for them to fund escrow '
              'before you start work.',
        );
      case OrderStatus.inEscrow:
        return const SellerOrderStatus._(
          label: 'In Progress',
          icon: Icons.lock_outline_rounded,
          color: MT.champagne,
          step: 3,
          needsAction: true,
          hint: 'Payment is secured. Deliver the work when it is ready.',
          noticeTitle: 'Funds held in escrow',
          notice: 'Payment is securely held and will only be released to you '
              'once the buyer approves the delivered work.',
        );
      case OrderStatus.delivered:
        return const SellerOrderStatus._(
          label: 'Delivered',
          icon: Icons.local_shipping_outlined,
          color: MT.sage,
          step: 4,
          hint: 'Waiting for the buyer to approve. Funds stay in escrow '
              'until then.',
          noticeTitle: 'Delivered — awaiting approval',
          notice: 'The buyer has been notified. Funds stay in escrow until '
              'they approve.',
        );
      case OrderStatus.completed:
        return const SellerOrderStatus._(
          label: 'Released',
          icon: Icons.check_circle_outline_rounded,
          color: MT.sage,
          step: 5,
          hint: 'Payment released. This order is complete.',
          noticeTitle: 'Payment released',
          notice: 'This order is complete and funds have been released.',
        );
      case OrderStatus.refunded:
        return const SellerOrderStatus._(
          label: 'Refunded',
          icon: Icons.replay_rounded,
          color: MT.error,
          step: 0,
          isProblem: true,
          hint: 'The buyer was refunded.',
          noticeTitle: 'Order refunded',
          notice: 'Escrowed funds were returned to the buyer.',
        );
      case OrderStatus.rejected:
        return const SellerOrderStatus._(
          label: 'Rejected',
          icon: Icons.cancel_outlined,
          color: MT.error,
          step: 0,
          isProblem: true,
          hint: 'This request was declined before any payment.',
          noticeTitle: 'Request rejected',
          notice: 'This request was declined before any payment was made.',
        );
      default:
        return SellerOrderStatus._(
          label: status,
          icon: Icons.info_outline_rounded,
          color: MT.textSecondary,
          step: 0,
          noticeTitle: status,
        );
    }
  }
}

/// Which seller tab an order belongs to. Derived only from its status.
enum SellerOrderGroup { requests, active, past }

SellerOrderGroup sellerGroupOf(String status) {
  switch (status) {
    case OrderStatus.pendingApproval:
    case OrderStatus.awaitingPayment:
      return SellerOrderGroup.requests;
    case OrderStatus.inEscrow:
    case OrderStatus.delivered:
      return SellerOrderGroup.active;
    default:
      return SellerOrderGroup.past;
  }
}

class SellerStatusBadge extends StatelessWidget {
  final SellerOrderStatus status;
  const SellerStatusBadge({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Status: ${status.label}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: status.color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: status.color.withValues(alpha: 0.35)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(status.icon, size: 14, color: status.color),
            const SizedBox(width: 5),
            Text(
              status.label,
              style: MT.label.copyWith(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: status.color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Compact five-segment progress bar with a "Step n of 5" caption.
class SellerProgressTrack extends StatelessWidget {
  final SellerOrderStatus status;
  const SellerProgressTrack({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    final total = kSellerOrderSteps.length;
    final step = status.step;
    final caption = status.isComplete
        ? 'All steps complete'
        : 'Step $step of $total · ${kSellerOrderSteps[step - 1]}';
    return Semantics(
      label: 'Progress: $caption',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              for (var i = 0; i < total; i++) ...[
                if (i > 0) const SizedBox(width: 5),
                Expanded(
                  child: AnimatedContainer(
                    duration: arahDuration(context, 250),
                    height: 5,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(3),
                      color: i < step - 1 || status.isComplete
                          ? MT.sage
                          : (i == step - 1 ? status.color : MT.border),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          Text(caption, style: MT.caption.copyWith(fontSize: 12)),
        ],
      ),
    );
  }
}

/// One order in the My Work list: status, price, title, buyer, what the
/// seller earns, progress, and the seller's next action.
class SellerOrderCard extends StatelessWidget {
  final OrderModel order;
  final VoidCallback onOpen;
  final VoidCallback onChat;

  /// Non-null only when the seller can still rate this (completed) order.
  final VoidCallback? onRate;

  /// Accept / decline a new request (only used while pending approval).
  final VoidCallback onAccept;
  final VoidCallback onDecline;

  /// An accept / decline call for this order is in flight.
  final bool busy;

  const SellerOrderCard({
    super.key,
    required this.order,
    required this.onOpen,
    required this.onChat,
    required this.onAccept,
    required this.onDecline,
    this.onRate,
    this.busy = false,
  });

  @override
  Widget build(BuildContext context) {
    final status = SellerOrderStatus.of(order.status);
    final buyer = sellerOrderBuyerName(order);

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: MT.card,
          borderRadius: BorderRadius.circular(MT.radiusCard),
          border: Border.all(
            color: status.needsAction
                ? MT.champagne.withValues(alpha: 0.45)
                : MT.border,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              button: true,
              excludeSemantics: true,
              label: '${order.title}, ${status.label}, ${order.price}, '
                  'buyer $buyer. Opens order details.',
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: onOpen,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                    child: _info(status, buyer),
                  ),
                ),
              ),
            ),
            const Divider(height: 1, thickness: 1, color: MT.border),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              child: _actions(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _info(SellerOrderStatus status, String buyer) {
    final showEarnings = !status.isProblem;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            SellerStatusBadge(status: status),
            const Spacer(),
            Text(
              order.price,
              style: MT.title.copyWith(color: MT.champagne, fontSize: 18),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          order.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: MT.title.copyWith(fontSize: 17),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            BuyerAvatar(name: buyer, size: 30),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Buyer', style: MT.caption.copyWith(fontSize: 11)),
                  Text(
                    buyer,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: MT.label,
                  ),
                ],
              ),
            ),
          ],
        ),
        if (showEarnings) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: MT.elevated.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(
                  status.isComplete
                      ? Icons.check_circle_outline_rounded
                      : Icons.savings_outlined,
                  size: 17,
                  color: MT.sage,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    status.isComplete
                        ? 'Released ${formatCurrency(order.sellerNetAmount)}'
                        : 'You receive ${formatCurrency(order.sellerNetAmount)}'
                            ' after 9% commission',
                    style: MT.label.copyWith(fontSize: 12.5),
                  ),
                ),
              ],
            ),
          ),
        ],
        if (status.step > 0) ...[
          const SizedBox(height: 16),
          SellerProgressTrack(status: status),
        ],
        if (status.hint.isNotEmpty && !status.isComplete) ...[
          const SizedBox(height: 12),
          Text(
            status.hint,
            style: MT.caption.copyWith(
              fontSize: 12.5,
              color: status.needsAction ? MT.champagne : MT.textSecondary,
            ),
          ),
        ],
      ],
    );
  }

  Widget _actions() {
    switch (order.status) {
      case OrderStatus.completed:
        return Row(
          children: [
            Expanded(
              child: BuyerActionButton(
                label: 'Chat',
                icon: Icons.chat_bubble_outline_rounded,
                onPressed: onChat,
              ),
            ),
            if (onRate != null) ...[
              const SizedBox(width: 10),
              Expanded(
                child: BuyerActionButton(
                  label: 'Rate',
                  icon: Icons.star_outline_rounded,
                  style: BuyerActionStyle.primary,
                  onPressed: onRate,
                ),
              ),
            ],
          ],
        );
      case OrderStatus.refunded:
      case OrderStatus.rejected:
        return BuyerActionButton(
          label: 'View details',
          icon: Icons.receipt_long_outlined,
          onPressed: onOpen,
        );
      case OrderStatus.pendingApproval:
        return Row(
          children: [
            Expanded(
              child: BuyerActionButton(
                label: 'Decline',
                icon: Icons.close_rounded,
                style: BuyerActionStyle.danger,
                onPressed: busy ? null : onDecline,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: BuyerActionButton(
                label: 'Accept',
                icon: Icons.check_rounded,
                style: BuyerActionStyle.primary,
                loading: busy,
                onPressed: busy ? null : onAccept,
              ),
            ),
          ],
        );
      case OrderStatus.awaitingPayment:
        return BuyerActionButton(
          label: 'Waiting for payment',
          icon: Icons.hourglass_top_rounded,
          style: BuyerActionStyle.tonal,
          onPressed: onOpen,
        );
      case OrderStatus.inEscrow:
        return Row(
          children: [
            Expanded(
              child: BuyerActionButton(
                label: 'Chat',
                icon: Icons.chat_bubble_outline_rounded,
                onPressed: onChat,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: BuyerActionButton(
                label: 'Mark delivered',
                icon: Icons.local_shipping_outlined,
                style: BuyerActionStyle.primary,
                onPressed: onOpen,
              ),
            ),
          ],
        );
      case OrderStatus.delivered:
        return BuyerActionButton(
          label: 'Awaiting buyer approval',
          icon: Icons.hourglass_top_rounded,
          style: BuyerActionStyle.tonal,
          onPressed: onOpen,
        );
      default:
        return BuyerActionButton(
          label: 'View details',
          icon: Icons.chevron_right_rounded,
          onPressed: onOpen,
        );
    }
  }
}
