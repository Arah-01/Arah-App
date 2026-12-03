import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme/midnight_teal.dart';
import '../../app/widgets/brand/arah_motion.dart';
import '../../provider/order_provider.dart';
import '../chat/chat_screen.dart';

/// Presentation-only building blocks for the Buyer Orders experience
/// (My Orders list + Order Details). Nothing here reads or writes order
/// data: every widget receives an [OrderModel] / callbacks from its screen.

/// The buyer-facing order journey, in order.
const List<String> kBuyerOrderSteps = [
  'Requested',
  'Payment',
  'Escrow',
  'Delivered',
  'Released',
];

/// Name of the seller as the buyer should see it.
String buyerOrderSellerName(OrderModel o) =>
    o.sellerName.isNotEmpty ? o.sellerName : o.clientName;

/// Opens the order chat with the seller (same routing rules the Orders
/// screens have always used).
void openBuyerOrderChat(
    BuildContext context, OrderModel order, String currentUid) {
  final sorted = [currentUid, order.sellerId]..sort();
  final chatId =
      order.chatId.isNotEmpty ? order.chatId : '${sorted[0]}_${sorted[1]}';
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => ChatScreen(
        chatId: chatId,
        otherUserId: order.sellerId,
        otherUserName: buyerOrderSellerName(order),
        taskId: order.taskId,
        taskTitle: order.title,
        taskPrice: order.price,
        isBuyer: true,
      ),
    ),
  );
}

/// How one order status looks and reads to a buyer.
///
/// Colour language: champagne = "your move", sage = on track / done,
/// coral = didn't go through. Every status also has its own icon + label,
/// so colour is never the only signal.
class BuyerOrderStatus {
  final String label;
  final IconData icon;
  final Color color;

  /// 1..5 position in [kBuyerOrderSteps]; 0 when the status has no
  /// position on the journey (refunded / rejected / unknown).
  final int step;

  /// The buyer has something to do next.
  final bool needsAction;

  /// Ended without a completed order (refunded / rejected).
  final bool isProblem;

  /// One short line for list cards.
  final String hint;

  /// Heading + body for the "what happens now" panel on the details page.
  final String noticeTitle;
  final String notice;

  const BuyerOrderStatus._({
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

  bool get isComplete => step == kBuyerOrderSteps.length;

  factory BuyerOrderStatus.of(String status) {
    switch (status) {
      case OrderStatus.pendingApproval:
        return const BuyerOrderStatus._(
          label: 'Pending Approval',
          icon: Icons.hourglass_top_rounded,
          color: MT.champagne,
          step: 1,
          needsAction: true,
          hint: 'Your approval is needed before work can begin.',
          noticeTitle: 'Awaiting request approval',
          notice: 'Your approval is needed before payment can be made.',
        );
      case OrderStatus.awaitingPayment:
        return const BuyerOrderStatus._(
          label: 'Awaiting Payment',
          icon: Icons.account_balance_wallet_outlined,
          color: MT.champagne,
          step: 2,
          needsAction: true,
          hint: 'Fund escrow so the seller can start. '
              'Money is released only when you approve.',
          noticeTitle: 'Waiting for payment',
          notice: 'Fund escrow to confirm this order. '
              'The seller will start once payment is held.',
        );
      case OrderStatus.inEscrow:
        return const BuyerOrderStatus._(
          label: 'In Escrow',
          icon: Icons.lock_outline_rounded,
          color: MT.sage,
          step: 3,
          hint: 'Your payment is held safely while the seller works.',
          noticeTitle: 'Funds held in escrow',
          notice: 'Payment is securely held and will only be released to the '
              'seller once you approve the delivered work.',
        );
      case OrderStatus.delivered:
        return const BuyerOrderStatus._(
          label: 'Delivered',
          icon: Icons.local_shipping_outlined,
          color: MT.champagne,
          step: 4,
          needsAction: true,
          hint: 'The seller delivered. Review the work, then release payment.',
          noticeTitle: 'Delivered — awaiting your approval',
          notice: 'Review the delivered work, then approve to release '
              'payment to the seller.',
        );
      case OrderStatus.completed:
        return const BuyerOrderStatus._(
          label: 'Released',
          icon: Icons.check_circle_outline_rounded,
          color: MT.sage,
          step: 5,
          hint: 'Payment released. This order is complete.',
          noticeTitle: 'Payment released',
          notice: 'This order is complete and funds have been released.',
        );
      case OrderStatus.refunded:
        return const BuyerOrderStatus._(
          label: 'Refunded',
          icon: Icons.replay_rounded,
          color: MT.error,
          step: 0,
          isProblem: true,
          hint: 'Your funds were returned.',
          noticeTitle: 'Order refunded',
          notice: 'Escrowed funds were returned to you.',
        );
      case OrderStatus.rejected:
        return const BuyerOrderStatus._(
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
        return BuyerOrderStatus._(
          label: status,
          icon: Icons.info_outline_rounded,
          color: MT.textSecondary,
          step: 0,
          noticeTitle: status,
        );
    }
  }
}

/// Small pill showing an order's status (icon + label + tint).
class BuyerStatusBadge extends StatelessWidget {
  final BuyerOrderStatus status;
  const BuyerStatusBadge({super.key, required this.status});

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
class BuyerProgressTrack extends StatelessWidget {
  final BuyerOrderStatus status;
  const BuyerProgressTrack({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    final total = kBuyerOrderSteps.length;
    final step = status.step;
    final caption = status.isComplete
        ? 'All steps complete'
        : 'Step $step of $total · ${kBuyerOrderSteps[step - 1]}';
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

/// Round initial avatar for the seller.
class BuyerAvatar extends StatelessWidget {
  final String name;
  final double size;
  const BuyerAvatar({super.key, required this.name, this.size = 32});

  @override
  Widget build(BuildContext context) {
    final initial = name.isNotEmpty ? name[0].toUpperCase() : '?';
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: MT.elevated,
        border: Border.all(color: MT.champagne.withValues(alpha: 0.4)),
      ),
      child: Text(
        initial,
        style: MT.label.copyWith(
          fontSize: size * 0.42,
          fontWeight: FontWeight.w600,
          color: MT.champagne,
        ),
      ),
    );
  }
}

enum BuyerActionStyle { primary, tonal, outlined, danger }

/// Compact action button used inside order cards and the details action bar.
/// [loading] keeps the button visible but inert and shows a spinner, so an
/// in-flight action is acknowledged without a blocking dialog.
class BuyerActionButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final BuyerActionStyle style;
  final bool loading;

  const BuyerActionButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.style = BuyerActionStyle.outlined,
    this.loading = false,
  });

  @override
  Widget build(BuildContext context) {
    final Color fg;
    switch (style) {
      case BuyerActionStyle.primary:
        fg = MT.bg;
        break;
      case BuyerActionStyle.tonal:
        fg = MT.text;
        break;
      case BuyerActionStyle.outlined:
        fg = MT.sage;
        break;
      case BuyerActionStyle.danger:
        fg = MT.error;
        break;
    }

    final VoidCallback? tap = loading
        ? () {}
        : (onPressed == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onPressed!();
              });

    final content = loading
        ? SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2.2, color: fg),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[Icon(icon, size: 18), const SizedBox(width: 7)],
              Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
            ],
          );

    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));
    final textStyle = MT.button.copyWith(fontSize: 14);

    final Widget button;
    if (style == BuyerActionStyle.primary || style == BuyerActionStyle.tonal) {
      final bg = style == BuyerActionStyle.primary ? MT.champagne : MT.elevated;
      button = FilledButton(
        onPressed: tap,
        style: FilledButton.styleFrom(
          backgroundColor: bg,
          foregroundColor: fg,
          disabledBackgroundColor: bg.withValues(alpha: 0.4),
          disabledForegroundColor: fg.withValues(alpha: 0.55),
          minimumSize: const Size.fromHeight(46),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          elevation: 0,
          shape: shape,
          textStyle: textStyle,
        ),
        child: content,
      );
    } else {
      final side = style == BuyerActionStyle.danger
          ? MT.error.withValues(alpha: 0.55)
          : MT.border;
      button = OutlinedButton(
        onPressed: tap,
        style: OutlinedButton.styleFrom(
          foregroundColor: fg,
          disabledForegroundColor: fg.withValues(alpha: 0.45),
          side: BorderSide(color: side, width: 1.3),
          minimumSize: const Size.fromHeight(46),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          shape: shape,
          textStyle: textStyle,
        ),
        child: content,
      );
    }

    return SizedBox(width: double.infinity, height: 46, child: button);
  }
}

/// One order in the My Orders list: status, price, title, seller, progress
/// and the buyer's next action.
class BuyerOrderCard extends StatelessWidget {
  final OrderModel order;
  final VoidCallback onOpen;
  final VoidCallback onChat;

  /// Non-null only when the buyer can still rate this (completed) order.
  final VoidCallback? onRate;

  const BuyerOrderCard({
    super.key,
    required this.order,
    required this.onOpen,
    required this.onChat,
    this.onRate,
  });

  @override
  Widget build(BuildContext context) {
    final status = BuyerOrderStatus.of(order.status);
    final seller = buyerOrderSellerName(order);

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
                  'seller $seller. Opens order details.',
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: onOpen,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                    child: _info(status, seller),
                  ),
                ),
              ),
            ),
            const Divider(height: 1, thickness: 1, color: MT.border),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              child: _actions(status),
            ),
          ],
        ),
      ),
    );
  }

  Widget _info(BuyerOrderStatus status, String seller) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            BuyerStatusBadge(status: status),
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
            BuyerAvatar(name: seller, size: 30),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Seller', style: MT.caption.copyWith(fontSize: 11)),
                  Text(
                    seller,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: MT.label,
                  ),
                ],
              ),
            ),
          ],
        ),
        if (status.step > 0) ...[
          const SizedBox(height: 16),
          BuyerProgressTrack(status: status),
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

  Widget _actions(BuyerOrderStatus status) {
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
        return BuyerActionButton(
          label: 'View request',
          icon: Icons.hourglass_top_rounded,
          style: BuyerActionStyle.tonal,
          onPressed: onOpen,
        );
      case OrderStatus.awaitingPayment:
        return BuyerActionButton(
          label: 'Pay ${order.price} to fund escrow',
          icon: Icons.lock_outline_rounded,
          style: BuyerActionStyle.primary,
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
                label: 'View details',
                icon: Icons.lock_outline_rounded,
                style: BuyerActionStyle.tonal,
                onPressed: onOpen,
              ),
            ),
          ],
        );
      case OrderStatus.delivered:
        return BuyerActionButton(
          label: 'Review & release payment',
          icon: Icons.check_circle_outline_rounded,
          style: BuyerActionStyle.primary,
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
