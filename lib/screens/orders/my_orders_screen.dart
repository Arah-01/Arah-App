import 'package:flutter/material.dart';

import 'buyer_orders_view.dart';
import 'seller_orders_view.dart';

/// Entry point for the Orders tab. Buyers and sellers share this route (it
/// is opened from the bottom nav, profile, home and notifications), but each
/// role has its own screen: [BuyerOrdersView] ("My Orders") and
/// [SellerOrdersView] ("My Work").
class MyOrdersScreen extends StatelessWidget {
  final bool isSeller;
  const MyOrdersScreen({super.key, this.isSeller = false});

  @override
  Widget build(BuildContext context) {
    return isSeller ? const SellerOrdersView() : const BuyerOrdersView();
  }
}
