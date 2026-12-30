import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../app/theme/midnight_teal.dart';
import '../../app/widgets/brand/arah_ui.dart';
import '../../provider/order_provider.dart';
import 'buyer_orders_widgets.dart';
import 'order_detail_screen.dart';
import 'order_phase_widgets.dart';
import 'seller_orders_widgets.dart';

/// Every order the orders screen has already loaded. This is a record of
/// orders, not of payments.
class OrderHistoryScreen extends StatelessWidget {
  final bool isSeller;
  const OrderHistoryScreen({super.key, required this.isSeller});

  static String _recorded(OrderModel o) {
    String on(String label, DateTime? d) =>
        d == null ? label : '$label ${DateFormat('d MMM yyyy').format(d)}';
    if (o.isRefunded) return on('Recorded as refunded', o.refundedAt);
    if (o.isCompleted) return on('Marked completed', o.releasedAt);
    if (o.isDelivered) return on('Marked delivered', o.deliveredAt);
    return 'No completion date';
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<OrderProvider>();
    final orders = [...provider.activeOrders, ...provider.completedOrders];

    final Widget body;
    if (provider.isLoading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (provider.hasError) {
      body = const ArahStateView(
        icon: Icon(Icons.cloud_off_rounded, size: 44, color: MT.sage),
        title: "Couldn't load your orders",
        message: 'Go back and try again.',
      );
    } else if (orders.isEmpty) {
      body = const ArahStateView(
        icon: Icon(Icons.history_rounded, size: 44, color: MT.sage),
        title: 'No orders yet',
        message: 'Your orders will be listed here.',
      );
    } else {
      body = ListView.separated(
        padding: const EdgeInsets.fromLTRB(
            MT.pageHPadding, 8, MT.pageHPadding, 24),
        itemCount: orders.length + 1,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, i) => i == 0
            ? PreviewNotice(
                message: isSeller
                    ? 'Order records only. Payouts are unavailable and '
                        'unverified; shares are estimates, not money paid.'
                    : 'Order records only. No payment or refund is verified.',
              )
            : _tile(context, orders[i - 1]),
      );
    }

    return Scaffold(
      backgroundColor: MT.bg,
      appBar: orderPhaseAppBar('Order history'),
      body: SafeArea(child: body),
    );
  }

  Widget _tile(BuildContext context, OrderModel o) {
    final closed = o.isRejected || o.isRefunded;
    final lines = [
      isSeller
          ? 'Buyer: ${sellerOrderBuyerName(o)}'
          : 'Seller: ${buyerOrderSellerName(o)}',
      'Order amount: ${formatCurrency(o.amountValue)}',
      _recorded(o),
      if (isSeller && !closed) ...[
        'Estimated share (not a payout): ${formatCurrency(o.sellerNetAmount)}',
        'Payout status: unavailable',
      ],
    ];
    return OrderLinkCard(
      icon: Icons.receipt_long_outlined,
      title: o.title,
      subtitle: [
        isSeller
            ? SellerOrderStatus.of(o.status).label
            : BuyerOrderStatus.of(o.status).label,
        ...lines,
      ].join('\n'),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => OrderDetailScreen(order: o, isSeller: isSeller)),
      ),
    );
  }
}
