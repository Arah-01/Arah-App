import 'package:flutter/material.dart';

import '../../provider/order_provider.dart';
import 'buyer_order_detail_view.dart';
import 'seller_order_detail_view.dart';

/// Entry point for a single order's details. Each role has its own screen:
/// [BuyerOrderDetailView] and [SellerOrderDetailView].
class OrderDetailScreen extends StatelessWidget {
  final OrderModel order;
  final bool isSeller;

  const OrderDetailScreen({
    super.key,
    required this.order,
    required this.isSeller,
  });

  @override
  Widget build(BuildContext context) {
    return isSeller
        ? SellerOrderDetailView(order: order)
        : BuyerOrderDetailView(order: order);
  }
}
