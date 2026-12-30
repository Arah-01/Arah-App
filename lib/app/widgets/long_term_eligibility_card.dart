import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../provider/user_provider.dart';
import '../../utils/seller_rules.dart';
import '../theme/midnight_teal.dart';

/// Long-term requirements for the signed-in short-term seller. The stored
/// counters are not updated by the app's rating flow, so no count is shown.
class LongTermEligibilityCard extends StatelessWidget {
  const LongTermEligibilityCard({super.key});

  static const _requirements = [
    '9 completed short-term tasks',
    '9 different buyers',
    '9 positive reviews',
    'Trust Score of at least 70',
  ];

  @override
  Widget build(BuildContext context) {
    final user = context.watch<UserProvider>();
    if (!SellerRules.isSellingRole(user.role) ||
        user.sellerCategory.toLowerCase().contains('long')) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Long-term eligibility', style: MT.label),
          const SizedBox(height: 4),
          Text(
            user.isLongtermEligible ? 'Recorded as eligible' : 'Progress unavailable',
            style: MT.body.copyWith(color: MT.champagne),
          ),
          const SizedBox(height: 4),
          for (final item in _requirements) Text('• $item', style: MT.caption),
        ],
      ),
    );
  }
}
