import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../app/brand/arah_logo.dart';
import '../../app/theme/midnight_teal.dart';
import '../../app/widgets/bottom_nav_bar.dart';
import '../../app/widgets/brand/arah_motion.dart';
import '../../app/widgets/brand/arah_ui.dart';
import '../../provider/order_provider.dart';
import '../../provider/user_provider.dart';
import 'seller_order_detail_view.dart';
import 'seller_orders_widgets.dart';

/// The seller's "My Work" list, in the Midnight Teal identity.
///
/// Purely presentational. It reads [OrderProvider] like the previous screen
/// did (same active / completed lists, loading and error flags, retry) and
/// calls the same accept / reject / rating methods. The Requests / Active
/// split is only a grouping of the active list by each order's status.
class SellerOrdersView extends StatefulWidget {
  const SellerOrdersView({super.key});

  @override
  State<SellerOrdersView> createState() => _SellerOrdersViewState();
}

class _SellerOrdersViewState extends State<SellerOrdersView> {
  /// null until the seller picks a tab; then we open on Requests if there
  /// are any, otherwise on Active.
  SellerOrderGroup? _picked;

  /// Orders with an accept / decline call in flight.
  final Set<String> _busyIds = {};

  void _selectTab(SellerOrderGroup g) {
    if (_picked == g) return;
    HapticFeedback.selectionClick();
    setState(() => _picked = g);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<OrderProvider>();
    final active = provider.activeOrders;
    final past = provider.completedOrders;

    final requests = active
        .where((o) => sellerGroupOf(o.status) == SellerOrderGroup.requests)
        .toList();
    final working = active
        .where((o) => sellerGroupOf(o.status) == SellerOrderGroup.active)
        .toList();

    final group = _picked ??
        (requests.isNotEmpty
            ? SellerOrderGroup.requests
            : SellerOrderGroup.active);
    final List<OrderModel> orders;
    switch (group) {
      case SellerOrderGroup.requests:
        orders = requests;
        break;
      case SellerOrderGroup.active:
        orders = working;
        break;
      case SellerOrderGroup.past:
        orders = past;
        break;
    }

    final ready = !provider.isLoading && !provider.hasError;

    final Widget body;
    if (provider.isLoading) {
      body = const _OrdersSkeleton(key: ValueKey('loading'));
    } else if (provider.hasError) {
      body = _CenteredScroll(
        key: const ValueKey('error'),
        child: ArahStateView(
          icon: const Icon(Icons.cloud_off_rounded, size: 44, color: MT.sage),
          title: "Couldn't load your work",
          message: 'Check your connection and try again.',
          actions: [
            ArahPrimaryButton(
              label: 'Try again',
              icon: Icons.refresh_rounded,
              onPressed: provider.retry,
            ),
          ],
        ),
      );
    } else if (orders.isEmpty) {
      body = _CenteredScroll(
        key: ValueKey('empty-${group.name}'),
        child: ArahStateView(
          icon: const ArahSymbol(size: 52, color: MT.elevated),
          title: _emptyTitle(group),
          message: _emptyMessage(group),
        ),
      );
    } else {
      body = ListView.builder(
        key: ValueKey('list-${group.name}'),
        padding: const EdgeInsets.fromLTRB(
            MT.pageHPadding, 16, MT.pageHPadding, 24),
        itemCount: orders.length,
        itemBuilder: (context, index) => _card(context, orders[index]),
      );
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: MT.overlay,
      child: Scaffold(
        backgroundColor: MT.bg,
        bottomNavigationBar: const ArahBottomNavBar(
          currentIndex: 1,
          isSeller: true,
          midnight: true,
        ),
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(0, -1.1),
              radius: 1.0,
              colors: [MT.bgGlow, MT.bg],
            ),
          ),
          child: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                      MT.pageHPadding, 20, MT.pageHPadding, 0),
                  child: Semantics(
                    header: true,
                    child: Text('My Work',
                        style: MT.display.copyWith(fontSize: 28)),
                  ),
                ),
                if (ready)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                        MT.pageHPadding, 16, MT.pageHPadding, 0),
                    child: _Overview(active: active, past: past),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                      MT.pageHPadding, 16, MT.pageHPadding, 0),
                  child: _SegmentedTabs(
                    selected: group,
                    requestsCount: ready ? requests.length : null,
                    activeCount: ready ? working.length : null,
                    pastCount: ready ? past.length : null,
                    onChanged: _selectTab,
                  ),
                ),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: arahDuration(context, 180),
                    child: body,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _emptyTitle(SellerOrderGroup g) {
    switch (g) {
      case SellerOrderGroup.requests:
        return 'No new requests';
      case SellerOrderGroup.active:
        return 'No active work';
      case SellerOrderGroup.past:
        return 'No past orders yet';
    }
  }

  String _emptyMessage(SellerOrderGroup g) {
    switch (g) {
      case SellerOrderGroup.requests:
        return 'Requests and orders waiting for payment will appear here.';
      case SellerOrderGroup.active:
        return 'Tasks assigned to you will appear here once the buyer has '
            'paid.';
      case SellerOrderGroup.past:
        return 'Released, refunded and declined orders will appear here.';
    }
  }

  Widget _card(BuildContext context, OrderModel order) {
    final canRate = order.status == OrderStatus.completed && !order.ratedBySeller;
    return SellerOrderCard(
      key: ValueKey(order.id),
      order: order,
      busy: _busyIds.contains(order.id),
      onOpen: () => _openDetail(context, order),
      onChat: () =>
          openSellerOrderChat(context, order, context.read<UserProvider>().uid),
      onRate: canRate ? () => _rate(context, order) : null,
      onAccept: () => _accept(order),
      onDecline: () => _decline(order),
    );
  }

  void _openDetail(BuildContext context, OrderModel order) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => SellerOrderDetailView(order: order)),
    );
  }

  Future<void> _accept(OrderModel order) async {
    final provider = context.read<OrderProvider>();
    setState(() => _busyIds.add(order.id));
    try {
      await provider.acceptOrder(order.id);
    } finally {
      if (mounted) setState(() => _busyIds.remove(order.id));
    }
  }

  Future<void> _decline(OrderModel order) async {
    final provider = context.read<OrderProvider>();
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Decline this request?'),
        content: Text(
          '"${order.title}" will be marked as rejected. This can\'t be '
          'undone.',
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: MT.error,
              foregroundColor: MT.bg,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('Decline'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;

    setState(() => _busyIds.add(order.id));
    try {
      await provider.rejectOrder(order.id);
    } finally {
      if (mounted) setState(() => _busyIds.remove(order.id));
    }
  }

  Future<void> _rate(BuildContext context, OrderModel order) async {
    final currentUid = context.read<UserProvider>().uid;
    final provider = context.read<OrderProvider>();
    final result = await showDialog<_RatingResult>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _RatingDialog(buyerName: sellerOrderBuyerName(order)),
    );
    if (result == null) return;

    try {
      await provider.saveRating(
        orderId: order.id,
        ratedUserId: order.buyerId,
        raterId: currentUid,
        rating: result.rating,
        isBuyerRating: false,
        reviewText: result.review,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(this.context).showSnackBar(
        const SnackBar(content: Text('Thanks — your rating was submitted.')),
      );
    } catch (_) {
      // Rating is optional; a failure here must not interrupt the seller.
    }
  }
}

// ── Overview ──────────────────────────────────────────────────────────────

/// Earnings at a glance plus what needs doing. Every figure is computed from
/// the orders the provider already loaded.
class _Overview extends StatelessWidget {
  final List<OrderModel> active;
  final List<OrderModel> past;
  const _Overview({required this.active, required this.past});

  @override
  Widget build(BuildContext context) {
    final held = active
        .where((o) => o.isInEscrow || o.isDelivered)
        .toList();
    final released = past.where((o) => o.isCompleted).toList();
    final heldTotal = held.fold<double>(0, (s, o) => s + o.sellerNetAmount);
    final releasedTotal =
        released.fold<double>(0, (s, o) => s + o.sellerNetAmount);

    final newRequests = active.where((o) => o.isPendingApproval).length;
    final toDeliver = active.where((o) => o.isInEscrow).length;

    final todo = <String>[
      if (newRequests > 0)
        newRequests == 1 ? '1 new request' : '$newRequests new requests',
      if (toDeliver > 0) '$toDeliver ready to deliver',
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          decoration: BoxDecoration(
            color: MT.card,
            borderRadius: BorderRadius.circular(MT.radiusCard),
            border: Border.all(color: MT.border),
          ),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _Metric(
                    label: 'In escrow',
                    value: formatCurrency(heldTotal),
                    caption: held.length == 1 ? '1 order' : '${held.length} orders',
                    icon: Icons.lock_outline_rounded,
                    accent: MT.champagne,
                  ),
                ),
                const VerticalDivider(width: 28, thickness: 1, color: MT.border),
                Expanded(
                  child: _Metric(
                    label: 'Released',
                    value: formatCurrency(releasedTotal),
                    caption: released.length == 1
                        ? '1 order'
                        : '${released.length} orders',
                    icon: Icons.check_circle_outline_rounded,
                    accent: MT.sage,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (todo.isNotEmpty) ...[
          const SizedBox(height: 10),
          Semantics(
            liveRegion: true,
            label: 'To do: ${todo.join(', ')}',
            excludeSemantics: true,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                color: MT.champagne.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: MT.champagne.withValues(alpha: 0.30)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.bolt_rounded,
                      size: 18, color: MT.champagne),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      todo.join(' · '),
                      style: MT.label
                          .copyWith(color: MT.champagne, fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _Metric extends StatelessWidget {
  final String label;
  final String value;
  final String caption;
  final IconData icon;
  final Color accent;
  const _Metric({
    required this.label,
    required this.value,
    required this.caption,
    required this.icon,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$label: $value, $caption',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: accent),
              const SizedBox(width: 6),
              Text(label, style: MT.caption),
            ],
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: MT.title.copyWith(fontSize: 22, color: MT.text),
            ),
          ),
          const SizedBox(height: 2),
          Text(caption, style: MT.caption.copyWith(fontSize: 11.5)),
        ],
      ),
    );
  }
}

// ── Tabs ──────────────────────────────────────────────────────────────────

class _SegmentedTabs extends StatelessWidget {
  final SellerOrderGroup selected;
  final int? requestsCount;
  final int? activeCount;
  final int? pastCount;
  final ValueChanged<SellerOrderGroup> onChanged;

  const _SegmentedTabs({
    required this.selected,
    required this.requestsCount,
    required this.activeCount,
    required this.pastCount,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    Widget tab(String label, int? count, SellerOrderGroup g) => Expanded(
          child: _Tab(
            label: label,
            count: count,
            selected: selected == g,
            onTap: () => onChanged(g),
          ),
        );
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: MT.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: MT.border),
      ),
      child: Row(
        children: [
          tab('Requests', requestsCount, SellerOrderGroup.requests),
          tab('Active', activeCount, SellerOrderGroup.active),
          tab('Past', pastCount, SellerOrderGroup.past),
        ],
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  final String label;
  final int? count;
  final bool selected;
  final VoidCallback onTap;

  const _Tab({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final text = count == null ? label : '$label · $count';
    return Semantics(
      button: true,
      selected: selected,
      label: text,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: arahDuration(context, 180),
          curve: Curves.easeOut,
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 4),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? MT.elevated : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected
                  ? MT.champagne.withValues(alpha: 0.4)
                  : Colors.transparent,
            ),
          ),
          child: AnimatedDefaultTextStyle(
            duration: arahDuration(context, 180),
            style: MT.label.copyWith(
              fontSize: 13.5,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              color: selected ? MT.text : MT.textSecondary,
            ),
            child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ),
      ),
    );
  }
}

/// Centers a state view but keeps it scrollable on short screens.
class _CenteredScroll extends StatelessWidget {
  final Widget child;
  const _CenteredScroll({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: Center(child: child),
        ),
      ),
    );
  }
}

// ── Loading ───────────────────────────────────────────────────────────────

/// Placeholder cards with a calm pulse while orders load. Pulse is skipped
/// when the OS asks for reduced motion.
class _OrdersSkeleton extends StatefulWidget {
  const _OrdersSkeleton({super.key});

  @override
  State<_OrdersSkeleton> createState() => _OrdersSkeletonState();
}

class _OrdersSkeletonState extends State<_OrdersSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1100));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (arahReduceMotion(context)) {
      _c.stop();
      _c.value = 1;
    } else if (!_c.isAnimating) {
      _c.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Loading your work',
      child: ExcludeSemantics(
        child: FadeTransition(
          opacity: Tween(begin: 0.5, end: 1.0)
              .animate(CurvedAnimation(parent: _c, curve: Curves.easeInOut)),
          child: ListView(
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(
                MT.pageHPadding, 16, MT.pageHPadding, 24),
            children: const [
              _SkeletonCard(),
              _SkeletonCard(),
              _SkeletonCard(),
            ],
          ),
        ),
      ),
    );
  }
}

class _SkeletonCard extends StatelessWidget {
  const _SkeletonCard();

  Widget _bar(double height, {double? width, double radius = 8}) => Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: MT.elevated.withValues(alpha: 0.7),
          borderRadius: BorderRadius.circular(radius),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: MT.card,
        borderRadius: BorderRadius.circular(MT.radiusCard),
        border: Border.all(color: MT.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _bar(26, width: 110, radius: 20),
              const Spacer(),
              _bar(18, width: 60),
            ],
          ),
          const SizedBox(height: 16),
          _bar(16),
          const SizedBox(height: 8),
          _bar(16, width: 160),
          const SizedBox(height: 16),
          Row(
            children: [
              _bar(30, width: 30, radius: 15),
              const SizedBox(width: 10),
              _bar(14, width: 100),
            ],
          ),
          const SizedBox(height: 18),
          _bar(40, radius: 12),
          const SizedBox(height: 18),
          _bar(46, radius: 14),
        ],
      ),
    );
  }
}

// ── Rating ────────────────────────────────────────────────────────────────

class _RatingResult {
  final double rating;
  final String review;
  const _RatingResult(this.rating, this.review);
}

class _RatingDialog extends StatefulWidget {
  final String buyerName;
  const _RatingDialog({required this.buyerName});

  @override
  State<_RatingDialog> createState() => _RatingDialogState();
}

class _RatingDialogState extends State<_RatingDialog> {
  final TextEditingController _review = TextEditingController();
  int _rating = 0;

  static const _labels = ['', 'Poor', 'Fair', 'Good', 'Great', 'Excellent'];

  @override
  void dispose() {
    _review.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      contentPadding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
      title: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: MT.champagne.withValues(alpha: 0.14),
            ),
            child: const Icon(Icons.star_rounded, color: MT.champagne, size: 30),
          ),
          const SizedBox(height: 14),
          const Text('Rate your experience', textAlign: TextAlign.center),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'How was your experience working with ${widget.buyerName}?',
              textAlign: TextAlign.center,
              style: MT.body.copyWith(fontSize: 14),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 1; i <= 5; i++)
                  IconButton(
                    tooltip: '$i star${i == 1 ? '' : 's'}',
                    padding: EdgeInsets.zero,
                    constraints:
                        const BoxConstraints.tightFor(width: 42, height: 46),
                    iconSize: 32,
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      setState(() => _rating = i);
                    },
                    icon: Icon(
                      _rating >= i
                          ? Icons.star_rounded
                          : Icons.star_outline_rounded,
                      color: _rating >= i ? MT.champagne : MT.textSecondary,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              _rating == 0 ? 'Tap a star to rate' : _labels[_rating],
              style: MT.label.copyWith(
                color: _rating == 0 ? MT.textSecondary : MT.champagne,
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _review,
              maxLines: 3,
              textCapitalization: TextCapitalization.sentences,
              decoration:
                  const InputDecoration(hintText: 'Write a review (optional)'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Skip'),
        ),
        FilledButton(
          onPressed: _rating == 0
              ? null
              : () => Navigator.pop(
                    context,
                    _RatingResult(_rating.toDouble(), _review.text.trim()),
                  ),
          style: FilledButton.styleFrom(
            backgroundColor: MT.champagne,
            foregroundColor: MT.bg,
            disabledBackgroundColor: MT.champagne.withValues(alpha: 0.3),
            disabledForegroundColor: MT.bg.withValues(alpha: 0.6),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          child: const Text('Submit rating'),
        ),
      ],
    );
  }
}
