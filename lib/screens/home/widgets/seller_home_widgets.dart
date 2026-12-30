import 'package:flutter/material.dart';

import '../../../app/theme/midnight_teal.dart';
import '../../../app/widgets/brand/arah_motion.dart';
import '../../../app/widgets/smart_match_icon.dart';
import '../../../models/user_model.dart';
import '../../../provider/user_search_controller.dart';
import 'buyer_home_widgets.dart'
    show BuyerAvatar, buyerGreeting, buyerHPad;

/// Seller Home building blocks. They are private to the Seller feed (nothing
/// else imports this file) and reuse the Buyer Home primitives without
/// changing them, so both homes share one Midnight Teal look.

// ─────────────────────────────────────────────────────────────────────────
// Header
// ─────────────────────────────────────────────────────────────────────────

class SellerHomeHeader extends StatelessWidget {
  final String firstName;
  final Widget avatar;
  final int unreadCount;
  final VoidCallback onSmartMatches;
  final VoidCallback onNotifications;

  /// Only passed for users whose role is "Both".
  final Widget? modeToggle;

  const SellerHomeHeader({
    super.key,
    required this.firstName,
    required this.avatar,
    required this.unreadCount,
    required this.onSmartMatches,
    required this.onNotifications,
    this.modeToggle,
  });

  @override
  Widget build(BuildContext context) {
    final hPad = buyerHPad(context);
    final hasName = firstName.isNotEmpty;
    return Padding(
      padding: EdgeInsets.fromLTRB(hPad, 12, hPad - 10, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              avatar,
              const SizedBox(width: 12),
              Expanded(
                child: hasName
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            buyerGreeting(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: MT.caption.copyWith(fontSize: 13),
                          ),
                          Text(
                            firstName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: MT.title.copyWith(fontSize: 17),
                          ),
                        ],
                      )
                    : Text(
                        'Welcome back',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: MT.title.copyWith(fontSize: 17),
                      ),
              ),
              IconButton(
                tooltip: 'Smart Matches',
                onPressed: onSmartMatches,
                icon: const SmartMatchIcon(
                  size: 24,
                  color: MT.text,
                  badgeColor: MT.champagne,
                  badgeIconColor: MT.bg,
                ),
              ),
              IconButton(
                tooltip: unreadCount > 0
                    ? 'Notifications, $unreadCount unread'
                    : 'Notifications',
                onPressed: onNotifications,
                icon: Badge(
                  isLabelVisible: unreadCount > 0,
                  label: Text(unreadCount > 9 ? '9+' : '$unreadCount'),
                  backgroundColor: MT.champagne,
                  textColor: MT.bg,
                  child: const Icon(Icons.notifications_none_rounded,
                      size: 26, color: MT.text),
                ),
              ),
            ],
          ),
          if (modeToggle != null) ...[
            const SizedBox(height: 14),
            modeToggle!,
          ],
          const SizedBox(height: 22),
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: Semantics(
              header: true,
              child: Text(
                'Find your next task',
                style: MT.display.copyWith(fontSize: 30),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: Text(
              'Browse open requests and message buyers to bid.',
              style: MT.body.copyWith(fontSize: 14),
            ),
          ),
          const SizedBox(height: 18),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// People search results (display only — same behaviour as before)
// ─────────────────────────────────────────────────────────────────────────

class SellerPeopleResults extends StatelessWidget {
  final UserSearchController controller;
  final void Function(UserModel user) onUserTap;

  const SellerPeopleResults({
    super.key,
    required this.controller,
    required this.onUserTap,
  });

  @override
  Widget build(BuildContext context) {
    final hPad = buyerHPad(context);
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        Widget? panel;
        if (controller.isActive) {
          final Widget body;
          if (controller.error != null) {
            body = _note(
                Icons.error_outline_rounded, controller.error!, MT.error);
          } else if (controller.isSearching && controller.users.isEmpty) {
            body = const Padding(
              padding: EdgeInsets.symmetric(vertical: 18),
              child: Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            );
          } else if (controller.hasNoResults) {
            body = _note(Icons.person_search_outlined,
                'No people found for "${controller.query}"', MT.textSecondary);
          } else {
            body = Column(
              children: [
                for (final u in controller.users)
                  ArahPressable(
                    onTap: () => onUserTap(u),
                    borderRadius: BorderRadius.circular(MT.radiusField),
                    semanticLabel: 'Open ${u.name} profile',
                    child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    child: Row(
                      children: [
                        BuyerAvatar(
                            file: null,
                            url: u.photoUrl,
                            name: u.name,
                            size: 40),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(u.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: MT.label.copyWith(fontSize: 14.5)),
                              Text(u.role,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: MT.caption),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right_rounded,
                            size: 20, color: MT.textSecondary),
                      ],
                    ),
                  ),
                  ),
              ],
            );
          }
          panel = Padding(
            padding: EdgeInsets.fromLTRB(hPad, 0, hPad, 12),
            child: Container(
              decoration: BoxDecoration(
                color: MT.card,
                borderRadius: BorderRadius.circular(MT.radiusCard),
                border: Border.all(color: MT.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
                    child: Text('People',
                        style: MT.label.copyWith(color: MT.textSecondary)),
                  ),
                  body,
                  const SizedBox(height: 6),
                ],
              ),
            ),
          );
        }
        return AnimatedSize(
          duration: arahDuration(context, 200),
          curve: Curves.easeOut,
          alignment: Alignment.topCenter,
          child: panel ?? const SizedBox(width: double.infinity),
        );
      },
    );
  }

  Widget _note(IconData icon, String text, Color color) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        child: Row(
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(width: 10),
            Expanded(
              child: Text(text, style: MT.caption.copyWith(color: color)),
            ),
          ],
        ),
      );
}

// ─────────────────────────────────────────────────────────────────────────
// Feed header
// ─────────────────────────────────────────────────────────────────────────

class SellerFeedHeader extends StatelessWidget {
  /// Null while loading or after an error (no count is better than a wrong one).
  final int? count;
  final bool refreshing;
  final bool showClear;
  final VoidCallback onClear;

  const SellerFeedHeader({
    super.key,
    required this.count,
    required this.refreshing,
    required this.showClear,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final hPad = buyerHPad(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(hPad, 20, hPad - 8, 4),
      child: Row(
        children: [
          Semantics(header: true, child: Text('Open tasks', style: MT.title)),
          const SizedBox(width: 10),
          if (count != null)
            Expanded(
              child: Text(
                '$count available',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: MT.caption,
              ),
            )
          else
            const Spacer(),
          if (refreshing)
            const Padding(
              padding: EdgeInsets.only(right: 8),
              child: SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: MT.champagne),
              ),
            ),
          if (showClear)
            TextButton(onPressed: onClear, child: const Text('Clear')),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// Card action
// ─────────────────────────────────────────────────────────────────────────

/// "Message to Bid" — the Seller's one action on a task card.
class SellerBidButton extends StatelessWidget {
  final bool loading;
  final VoidCallback onPressed;

  const SellerBidButton({
    super.key,
    required this.loading,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Message to bid',
      excludeSemantics: true,
      child: Material(
        color: MT.elevated,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: MT.champagne.withValues(alpha: 0.35)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: SizedBox(
            height: 46,
            width: double.infinity,
            child: Center(
              child: loading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 2.2, color: MT.champagne),
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.chat_bubble_outline_rounded,
                            size: 18, color: MT.champagne),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            'Message to Bid',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: MT.label.copyWith(
                                fontSize: 14, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}