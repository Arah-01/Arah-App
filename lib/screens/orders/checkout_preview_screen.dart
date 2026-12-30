import 'package:flutter/material.dart';

import '../../app/theme/midnight_teal.dart';
import '../../app/widgets/brand/arah_ui.dart';
import '../../provider/order_provider.dart';
import '../../utils/payment_rules.dart';
import 'buyer_orders_widgets.dart' show buyerOrderSellerName;
import 'order_phase_widgets.dart';

/// Read-only checkout preview. Pay is always disabled here and no payment
/// method is called.
class CheckoutPreviewScreen extends StatelessWidget {
  final OrderModel order;
  const CheckoutPreviewScreen({super.key, required this.order});

  @override
  Widget build(BuildContext context) {
    final o = watchLiveOrder(context, order);
    Widget row(String label, String value) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              Expanded(child: Text(label, style: MT.body)),
              const SizedBox(width: 12),
              Text(value, style: MT.label),
            ],
          ),
        );

    return Scaffold(
      backgroundColor: MT.bg,
      appBar: orderPhaseAppBar('Checkout preview'),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                    MT.pageHPadding, 8, MT.pageHPadding, 24),
                children: [
                  Text(o.title, style: MT.title),
                  Text('Seller: ${buyerOrderSellerName(o)}', style: MT.caption),
                  const SizedBox(height: 16),
                  row('Order total', formatCurrency(o.amountValue)),
                  const Divider(color: MT.border),
                  row('Platform commission (9%, from the total)',
                      formatCurrency(o.commissionAmount)),
                  row('Seller share (estimate)',
                      formatCurrency(o.sellerNetAmount)),
                  const SizedBox(height: 16),
                  OrderDeadlineCard(order: o),
                  const SizedBox(height: 14),
                  const OrderInfoCard(
                    icon: Icons.info_outline_rounded,
                    title: 'Payment status: unavailable',
                    message: 'The app has no payment confirmation for this '
                        'order.',
                  ),
                  const SizedBox(height: 14),
                  const PreviewNotice(message: kPaymentUnavailableMessage),
                ],
              ),
            ),
            ArahStickyActionBar(
              child: ArahPrimaryButton(
                label: 'Pay ${formatCurrency(o.amountValue)}',
                icon: Icons.lock_outline_rounded,
                onPressed: null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
