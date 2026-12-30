import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../app/theme/midnight_teal.dart';
import '../../app/widgets/brand/arah_motion.dart';
import '../../app/widgets/brand/arah_task_card.dart';
import '../../provider/home_provider.dart';
import '../../provider/order_provider.dart';

/// Shared pieces for the work submission, submitted work and dispute screens.

/// The freshest copy of [order] from the provider lists.
OrderModel watchLiveOrder(BuildContext context, OrderModel order) {
  final provider = context.watch<OrderProvider>();
  return [...provider.activeOrders, ...provider.completedOrders]
      .firstWhere((o) => o.id == order.id, orElse: () => order);
}

AppBar orderPhaseAppBar(String title) => AppBar(
      backgroundColor: MT.bg,
      foregroundColor: MT.text,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      elevation: 0,
      centerTitle: false,
      systemOverlayStyle: MT.overlay,
      title: Text(title, style: MT.title),
    );

/// States plainly that a screen is not connected to the server yet.
class PreviewNotice extends StatelessWidget {
  final String message;
  const PreviewNotice({super.key, required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: MT.champagne.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(MT.radiusField),
        border: Border.all(color: MT.champagne.withValues(alpha: 0.40)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline_rounded, size: 20, color: MT.champagne),
          const SizedBox(width: 10),
          Expanded(
            child: Text(message,
                style: MT.caption.copyWith(fontSize: 13, color: MT.text)),
          ),
        ],
      ),
    );
  }
}

/// Tappable card on the order details pages that opens one of the screens.
class OrderLinkCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const OrderLinkCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ArahPressable(
      onTap: onTap,
      color: MT.card,
      side: const BorderSide(color: MT.border),
      borderRadius: BorderRadius.circular(MT.radiusCard),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(icon, color: MT.champagne, size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: MT.title.copyWith(fontSize: 15)),
                  const SizedBox(height: 2),
                  Text(subtitle, style: MT.caption),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: MT.textSecondary),
          ],
        ),
      ),
    );
  }
}

/// Plain, non-interactive card for a fact about an order.
class OrderInfoCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  const OrderInfoCard({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: MT.card,
        borderRadius: BorderRadius.circular(MT.radiusCard),
        border: Border.all(color: MT.border),
      ),
      child: Row(
        children: [
          Icon(icon, color: MT.textSecondary, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: MT.label),
                const SizedBox(height: 2),
                Text(message, style: MT.caption),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Task deadline, only when the app has already loaded that task.
class OrderDeadlineCard extends StatelessWidget {
  final OrderModel order;
  const OrderDeadlineCard({super.key, required this.order});

  @override
  Widget build(BuildContext context) {
    final deadline = context.watch<HomeProvider>().deadlineFor(order.taskId);
    final String message;
    if (deadline == null) {
      message = "Unavailable. This task's details aren't loaded.";
    } else {
      final date = DateFormat('d MMM yyyy').format(deadline);
      // "Passed" or "due soon" only matters while work is outstanding.
      message = order.isAwaitingPayment ||
              order.isInEscrow ||
              order.isPendingApproval
          ? '$date · ${ArahTaskCard.deadlineLabel(deadline).label}'
          : date;
    }
    return OrderInfoCard(
      icon: Icons.event_outlined,
      title: 'Deadline',
      message: message,
    );
  }
}

class DisputeStatusCard extends StatelessWidget {
  const DisputeStatusCard({super.key});

  @override
  Widget build(BuildContext context) => const OrderInfoCard(
        icon: Icons.flag_outlined,
        title: 'Dispute status unavailable',
        message: "The app can't retrieve dispute records. This doesn't mean "
            'that none exists.',
      );
}
