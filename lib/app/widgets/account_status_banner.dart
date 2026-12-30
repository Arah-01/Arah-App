import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../provider/user_provider.dart';
import '../../screens/profile/contact_us_screen.dart';
import '../../utils/account_wording.dart';
import '../theme/midnight_teal.dart';

/// Shown only when the loaded account is recorded as suspended. Display only:
/// it blocks nothing and changes nothing.
class AccountStatusBanner extends StatelessWidget {
  const AccountStatusBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<UserProvider>();
    if (!user.isSuspended) return const SizedBox.shrink();
    final until = user.suspendedUntil;

    return Container(
      margin: const EdgeInsets.fromLTRB(
          MT.pageHPadding, 12, MT.pageHPadding, 4),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: MT.errorBg,
        borderRadius: BorderRadius.circular(MT.radiusCard),
        border: Border.all(color: MT.error.withValues(alpha: 0.30)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Account recorded as suspended',
              style: MT.label.copyWith(color: MT.error)),
          const SizedBox(height: 4),
          Text(
            '${suspensionReasonText(user.suspensionReason)}'
            '${until == null ? '' : ' Until ${DateFormat('d MMM yyyy').format(until)}.'}',
            style: MT.caption,
          ),
          TextButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ContactUsScreen()),
            ),
            child: const Text('Contact support'),
          ),
        ],
      ),
    );
  }
}
