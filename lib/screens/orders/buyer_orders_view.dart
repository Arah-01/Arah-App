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
import '../reviews/rating_flow.dart';
import '../home/home_screen.dart';
import 'order_history_screen.dart';
import 'buyer_order_detail_view.dart';
import 'buyer_orders_widgets.dart';

/// The buyer's "My Orders" list, in the Midnight Teal identity.
///
/// Purely presentational: it reads [OrderProvider] exactly like the previous
/// screen did (same active / completed lists, loading and error flags,
/// retry) and routes to the same chat, details and rating actions.
class BuyerOrdersView extends StatefulWidget {
  const BuyerOrdersView({super.key});

  @override
  State<BuyerOrdersView> createState() => _BuyerOrdersViewState();
}

class _BuyerOrdersViewState extends State<BuyerOrdersView> {
  bool _showActive = true;

  void _selectTab(bool active) {
    if (_showActive == active) return;
    HapticFeedback.selectionClick();
    setState(() => _showActive = active);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<OrderProvider>();
    final active = provider.activeOrders;
    final past = provider.completedOrders;
    final orders = _showActive ? active : past;

    final ready = !provider.isLoading && !provider.hasError;
    final needAction = active
        .where((o) => BuyerOrderStatus.of(o.status).needsAction)
        .length;

    final Widget body;
    if (provider.isLoading) {
      body = const _OrdersSkeleton(key: ValueKey('loading'));
    } else if (provider.hasError) {
      body = _CenteredScroll(
        key: const ValueKey('error'),
        child: ArahStateView(
          icon: const Icon(Icons.cloud_off_rounded, size: 44, color: MT.sage),
          title: "Couldn't load your orders",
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
        key: ValueKey('empty-$_showActive'),
        child: ArahStateView(
          icon: const ArahSymbol(size: 52, color: MT.elevated),
          title: _showActive ? 'No active orders' : 'No past orders yet',
          message: _showActive
              ? 'Assign a seller in chat to create an order.'
              : 'Completed, closed and declined orders will appear here.',
          actions: [
            if (_showActive)
              ArahOutlinedButton(
                label: 'Explore tasks',
                icon: Icons.explore_outlined,
                onPressed: () => Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(builder: (_) => const BuyerHomeScreen()),
                  (route) => false,
                ),
              ),
          ],
        ),
      );
    } else {
      body = ListView.builder(
        key: ValueKey('list-$_showActive'),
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
          isSeller: false,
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
                  child: Row(
                    children: [
                      Expanded(
                        child: Semantics(
                          header: true,
                          child: Text('My Orders',
                              style: MT.display.copyWith(fontSize: 28)),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Order history',
                        icon: const Icon(Icons.history_rounded,
                            color: MT.champagne),
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const OrderHistoryScreen(
                                  isSeller: false)),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                      MT.pageHPadding, 16, MT.pageHPadding, 0),
                  child: _SegmentedTabs(
                    showActive: _showActive,
                    activeCount: ready ? active.length : null,
                    pastCount: ready ? past.length : null,
                    onChanged: _selectTab,
                  ),
                ),
                if (ready && _showActive && needAction > 0)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                        MT.pageHPadding, 14, MT.pageHPadding, 0),
                    child: _AttentionBanner(count: needAction),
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

  Widget _card(BuildContext context, OrderModel order) {
    final canRate = RatingFlow.canRate(order, isSeller: false);
    return BuyerOrderCard(
      key: ValueKey(order.id),
      order: order,
      onOpen: () => _openDetail(context, order),
      onChat: () =>
          openBuyerOrderChat(context, order, context.read<UserProvider>().uid),
      onRate: canRate
          ? () async {
              await RatingFlow.rate(context, order, isSeller: false);
              if (mounted) setState(() {});
            }
          : null,
    );
  }

  void _openDetail(BuildContext context, OrderModel order) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => BuyerOrderDetailView(order: order)),
    );
  }
}

// ── Header pieces ─────────────────────────────────────────────────────────

class _SegmentedTabs extends StatelessWidget {
  final bool showActive;
  final int? activeCount;
  final int? pastCount;
  final ValueChanged<bool> onChanged;

  const _SegmentedTabs({
    required this.showActive,
    required this.activeCount,
    required this.pastCount,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: MT.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: MT.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: _Tab(
              label: 'Active',
              count: activeCount,
              selected: showActive,
              onTap: () => onChanged(true),
            ),
          ),
          Expanded(
            child: _Tab(
              label: 'Past',
              count: pastCount,
              selected: !showActive,
              onTap: () => onChanged(false),
            ),
          ),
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
              fontSize: 14,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              color: selected ? MT.text : MT.textSecondary,
            ),
            child: Text(text),
          ),
        ),
      ),
    );
  }
}

class _AttentionBanner extends StatelessWidget {
  final int count;
  const _AttentionBanner({required this.count});

  @override
  Widget build(BuildContext context) {
    final text = count == 1
        ? '1 order needs your attention'
        : '$count orders need your attention';
    return Semantics(
      liveRegion: true,
      label: text,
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
            const Icon(Icons.notifications_active_outlined,
                size: 18, color: MT.champagne),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                text,
                style: MT.label.copyWith(color: MT.champagne, fontSize: 13),
              ),
            ),
          ],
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
      label: 'Loading your orders',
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
          _bar(5, radius: 3),
          const SizedBox(height: 18),
          _bar(46, radius: 14),
        ],
      ),
    );
  }
}

