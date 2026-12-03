import 'package:flutter/material.dart';

import '../../app/theme/midnight_teal.dart';

/// Presentation-only building blocks for the Notifications screen.
/// Nothing here touches providers, models or navigation.

/// Section header such as "Today" / "Yesterday".
class NotificationSectionHeader extends StatelessWidget {
  const NotificationSectionHeader({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 14, 4, 10),
      child: Row(
        children: [
          Flexible(
            child: Text(
              label.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: MT.font,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                letterSpacing: 1.2,
                color: MT.champagne,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Container(
              height: 1,
              color: MT.border,
            ),
          ),
        ],
      ),
    );
  }
}

/// A single notification card.
class NotificationCard extends StatelessWidget {
  const NotificationCard({
    super.key,
    required this.icon,
    required this.accent,
    required this.categoryLabel,
    required this.title,
    required this.message,
    required this.timestamp,
    required this.isUnread,
    required this.onTap,
    this.badgeCount = 0,
  });

  final IconData icon;
  final Color accent;
  final String categoryLabel;
  final String title;
  final String message;
  final String timestamp;
  final bool isUnread;
  final VoidCallback onTap;

  /// Shown as a "N new" pill when greater than 1 (grouped messages).
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.all(Radius.circular(MT.radiusCard));

    return Semantics(
      button: true,
      label: '${isUnread ? 'Unread. ' : ''}$categoryLabel. $title. '
          '$message. $timestamp',
      excludeSemantics: true,
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          color: isUnread ? MT.elevated : MT.card,
          borderRadius: radius,
          border: Border.all(
            color: isUnread ? MT.champagne.withOpacity(0.35) : MT.border,
          ),
          boxShadow: isUnread
              ? [
                  BoxShadow(
                    color: MT.champagne.withOpacity(0.06),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              splashColor: MT.champagne.withOpacity(0.08),
              highlightColor: MT.champagne.withOpacity(0.04),
              child: Stack(
                children: [
                  if (isUnread)
                    const Positioned(
                      left: 0,
                      top: 0,
                      bottom: 0,
                      width: 3,
                      child: ColoredBox(color: MT.champagne),
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _TypeIcon(icon: icon, accent: accent),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _CardText(
                            categoryLabel: categoryLabel,
                            title: title,
                            message: message,
                            timestamp: timestamp,
                            isUnread: isUnread,
                            badgeCount: badgeCount,
                          ),
                        ),
                      ],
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

class _TypeIcon extends StatelessWidget {
  const _TypeIcon({required this.icon, required this.accent});

  final IconData icon;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: accent.withOpacity(0.14),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.withOpacity(0.28)),
      ),
      child: Icon(icon, color: accent, size: 22),
    );
  }
}

class _CardText extends StatelessWidget {
  const _CardText({
    required this.categoryLabel,
    required this.title,
    required this.message,
    required this.timestamp,
    required this.isUnread,
    required this.badgeCount,
  });

  final String categoryLabel;
  final String title;
  final String message;
  final String timestamp;
  final bool isUnread;
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Flexible(
              child: Text(
                categoryLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: MT.font,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  letterSpacing: 0.3,
                  color: isUnread ? MT.champagne : MT.sage,
                ),
              ),
            ),
            const SizedBox(width: 6),
            const Text(
              '\u00B7',
              style: TextStyle(color: MT.textSecondary, fontSize: 12),
            ),
            const SizedBox(width: 6),
            Text(
              timestamp,
              maxLines: 1,
              softWrap: false,
              style: MT.caption.copyWith(fontSize: 11.5),
            ),
            const Spacer(),
            if (isUnread)
              Container(
                width: 9,
                height: 9,
                margin: const EdgeInsets.only(left: 8),
                decoration: BoxDecoration(
                  color: MT.champagne,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: MT.champagne.withOpacity(0.5),
                      blurRadius: 6,
                    ),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: MT.font,
            fontSize: 14.5,
            height: 1.3,
            fontWeight: isUnread ? FontWeight.w600 : FontWeight.w500,
            color: isUnread ? MT.text : MT.text.withOpacity(0.85),
          ),
        ),
        if (message.isNotEmpty) ...[
          const SizedBox(height: 3),
          Text(
            message,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: MT.caption.copyWith(
              fontSize: 13,
              height: 1.45,
              color: isUnread
                  ? MT.textSecondary
                  : MT.textSecondary.withOpacity(0.8),
            ),
          ),
        ],
        if (badgeCount > 1) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(
              color: MT.champagne.withOpacity(0.14),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: MT.champagne.withOpacity(0.3)),
            ),
            child: Text(
              '$badgeCount new messages',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: MT.font,
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: MT.champagne,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Pulsing placeholder cards shown while notifications load.
class NotificationsSkeleton extends StatefulWidget {
  const NotificationsSkeleton({super.key});

  @override
  State<NotificationsSkeleton> createState() => _NotificationsSkeletonState();
}

class _NotificationsSkeletonState extends State<NotificationsSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Loading notifications',
      child: ExcludeSemantics(
        child: ListView(
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            const NotificationSectionHeader(label: ' '),
            for (var i = 0; i < 6; i++) _SkeletonCard(animation: _controller),
          ],
        ),
      ),
    );
  }
}

class _SkeletonCard extends StatelessWidget {
  const _SkeletonCard({required this.animation});

  final Animation<double> animation;

  Widget _bar(double? width, double height) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: MT.elevated,
        borderRadius: BorderRadius.circular(6),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween<double>(begin: 0.45, end: 1).animate(
        CurvedAnimation(parent: animation, curve: Curves.easeInOut),
      ),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: MT.card,
          borderRadius: BorderRadius.circular(MT.radiusCard),
          border: Border.all(color: MT.border),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: MT.elevated,
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _bar(90, 10),
                  const SizedBox(height: 10),
                  _bar(double.infinity, 13),
                  const SizedBox(height: 8),
                  _bar(160, 11),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Shared layout for the empty and error states.
class NotificationStateView extends StatelessWidget {
  const NotificationStateView({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.accent = MT.champagne,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color accent;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: constraints.maxHeight - 48 < 0
                  ? 0
                  : constraints.maxHeight - 48,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 360),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 112,
                      height: 112,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: accent.withOpacity(0.06),
                        border: Border.all(color: accent.withOpacity(0.18)),
                      ),
                      alignment: Alignment.center,
                      child: Container(
                        width: 76,
                        height: 76,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: MT.card,
                          border: Border.all(color: accent.withOpacity(0.4)),
                        ),
                        child: Icon(icon, size: 34, color: accent),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: MT.title,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      subtitle,
                      textAlign: TextAlign.center,
                      style: MT.body.copyWith(fontSize: 14),
                    ),
                    if (actionLabel != null && onAction != null) ...[
                      const SizedBox(height: 24),
                      OutlinedButton.icon(
                        onPressed: onAction,
                        icon: const Icon(Icons.refresh_rounded, size: 18),
                        label: Text(actionLabel!),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: MT.champagne,
                          side: BorderSide(
                            color: MT.champagne.withOpacity(0.6),
                          ),
                          minimumSize: const Size(140, 46),
                          padding: const EdgeInsets.symmetric(horizontal: 22),
                          shape: RoundedRectangleBorder(
                            borderRadius:
                                BorderRadius.circular(MT.radiusButton),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
