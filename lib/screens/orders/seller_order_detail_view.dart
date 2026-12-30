import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../app/theme/midnight_teal.dart';
import '../../app/widgets/brand/arah_ui.dart';
import '../../provider/order_provider.dart';
import '../../provider/user_provider.dart';
import '../../utils/delivery_rules.dart';
import '../../utils/payment_rules.dart';
import '../reviews/rating_flow.dart';
import 'buyer_orders_widgets.dart'
    show BuyerActionButton, BuyerActionStyle, BuyerAvatar;
import 'order_phase_widgets.dart';
import 'seller_orders_widgets.dart';
import 'submit_work_screen.dart';

/// Seller's view of a single order: what to do next, what they earn, the
/// journey so far and the actions available now.
///
/// Presentation only; no status logic lives here. "Mark as delivered" is
/// turned off by [kDeliveryAvailable].
class SellerOrderDetailView extends StatefulWidget {
  final OrderModel order;
  const SellerOrderDetailView({super.key, required this.order});

  @override
  State<SellerOrderDetailView> createState() => _SellerOrderDetailViewState();
}

class _SellerOrderDetailViewState extends State<SellerOrderDetailView> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<OrderProvider>();
    final currentUid = context.watch<UserProvider>().uid;

    // Keep the screen live: use the freshest copy from the provider lists.
    final order = [
      ...provider.activeOrders,
      ...provider.completedOrders,
    ].firstWhere((o) => o.id == widget.order.id, orElse: () => widget.order);

    final status = SellerOrderStatus.of(order.status);
    final buyer = sellerOrderBuyerName(order);

    return Scaffold(
      backgroundColor: MT.bg,
      appBar: AppBar(
        backgroundColor: MT.bg,
        foregroundColor: MT.text,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        elevation: 0,
        centerTitle: false,
        systemOverlayStyle: MT.overlay,
        title: const Text('Order details', style: MT.title),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                    MT.pageHPadding, 8, MT.pageHPadding, 24),
                children: [
                  _HeroCard(order: order, status: status, buyer: buyer),
                  const SizedBox(height: 14),
                  _NoticeCard(status: status),
                  const SizedBox(height: 14),
                  if (RatingFlow.canRate(order, isSeller: true)) ...[
                    RatingReminderCard(order: order, isSeller: true),
                    const SizedBox(height: 14),
                  ],
                  if (!order.isRejected && !order.isRefunded) ...[
                    OrderDeadlineCard(order: order),
                    const SizedBox(height: 14),
                  ],
                  if (order.fundsHeld) ...[
                    const DisputeStatusCard(),
                    const SizedBox(height: 14),
                  ],
                  if (order.isInEscrow) ...[
                    OrderLinkCard(
                      icon: Icons.upload_file_outlined,
                      title: 'Submit work',
                      subtitle: 'Preview only. Files are not sent yet.',
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => SubmitWorkScreen(order: order)),
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  _EarningsCard(order: order),
                  const SizedBox(height: 14),
                  _JourneyCard(order: order, status: status),
                  if (order.isRefunded) ...[
                    const SizedBox(height: 14),
                    _RefundCard(order: order),
                  ],
                ],
              ),
            ),
            ArahStickyActionBar(
              child: _actions(context, order, currentUid, buyer),
            ),
          ],
        ),
      ),
    );
  }

  // ── Actions ─────────────────────────────────────────────────────────────

  Widget _actions(
      BuildContext context, OrderModel o, String currentUid, String buyer) {
    final chat = BuyerActionButton(
      label: 'Chat with $buyer',
      icon: Icons.chat_bubble_outline_rounded,
      onPressed:
          _busy ? null : () => openSellerOrderChat(context, o, currentUid),
    );

    // Waiting states are shown as a quiet, non-interactive status button
    // (same as before); the buyer's move is next.
    String? waiting;
    if (o.isPendingApproval) waiting = 'Waiting for buyer approval';
    if (o.isAwaitingPayment) waiting = 'Payment temporarily unavailable';
    if (o.isDelivered) {
      waiting = kPayoutAvailable
          ? 'Waiting for buyer approval'
          : 'Approval temporarily unavailable';
    }

    if (o.isInEscrow) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (kDeliveryAvailable)
            BuyerActionButton(
              label: 'Mark as delivered',
              icon: Icons.local_shipping_outlined,
              style: BuyerActionStyle.primary,
              loading: _busy,
              onPressed: _busy ? null : () => _confirmMarkDelivered(o),
            )
          else
            const PreviewNotice(
              message: 'Work submission is temporarily unavailable until '
                  "secure upload is ready, so this order can't be marked as "
                  'delivered yet.',
            ),
          const SizedBox(height: 10),
          chat,
        ],
      );
    }

    if (waiting != null) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          BuyerActionButton(
            label: waiting,
            icon: Icons.hourglass_top_rounded,
            style: BuyerActionStyle.tonal,
            onPressed: null,
          ),
          const SizedBox(height: 10),
          chat,
        ],
      );
    }

    return chat;
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _confirmMarkDelivered(OrderModel o) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Mark as delivered?'),
        content: const Text(
          'The buyer will be notified to review your work. Payment is not '
          'verified.',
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
              backgroundColor: MT.champagne,
              foregroundColor: MT.bg,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('Mark delivered'),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await context.read<OrderProvider>().markDelivered(o.id);
      _toast('Marked as delivered. Waiting for buyer approval.');
    } catch (_) {
      _toast('Something went wrong. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}

// ── Shared helpers ──────────────────────────────────────────────────────

Widget _row(String label, String value, {bool bold = false}) {
  return Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        child: Text(
          label,
          style: bold
              ? MT.label.copyWith(fontSize: 15, fontWeight: FontWeight.w600)
              : MT.body.copyWith(fontSize: 14),
        ),
      ),
      const SizedBox(width: 12),
      Text(
        value,
        style: bold
            ? MT.title.copyWith(fontSize: 17, color: MT.champagne)
            : MT.label.copyWith(fontSize: 14),
      ),
    ],
  );
}

BoxDecoration _cardDecoration({Color? border}) => BoxDecoration(
      color: MT.card,
      borderRadius: BorderRadius.circular(MT.radiusCard),
      border: Border.all(color: border ?? MT.border),
    );

// ── Sections ────────────────────────────────────────────────────────────

class _HeroCard extends StatelessWidget {
  final OrderModel order;
  final SellerOrderStatus status;
  final String buyer;
  const _HeroCard(
      {required this.order, required this.status, required this.buyer});

  @override
  Widget build(BuildContext context) {
    final ref = order.id.length >= 6
        ? 'Order #${order.id.substring(0, 6).toUpperCase()}'
        : null;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: _cardDecoration(
        border: status.needsAction ? MT.champagne.withValues(alpha: 0.45) : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Full width so spaceBetween applies; the order number drops to
          // its own line when both don't fit side by side.
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                SellerStatusBadge(status: status),
                if (ref != null) Text(ref, style: MT.caption),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(order.title, style: MT.title.copyWith(fontSize: 20)),
          const SizedBox(height: 8),
          Text(
            order.price,
            style: MT.display.copyWith(fontSize: 30, color: MT.champagne),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Divider(height: 1, color: MT.border),
          ),
          Row(
            children: [
              BuyerAvatar(name: buyer, size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Buyer', style: MT.caption.copyWith(fontSize: 11.5)),
                    Text(buyer,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: MT.label.copyWith(fontSize: 15)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _NoticeCard extends StatelessWidget {
  final SellerOrderStatus status;
  const _NoticeCard({required this.status});

  @override
  Widget build(BuildContext context) {
    final c = status.color;
    return Semantics(
      container: true,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: c.withValues(alpha: 0.09),
          borderRadius: BorderRadius.circular(MT.radiusCard),
          border: Border.all(color: c.withValues(alpha: 0.30)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(status.icon, color: c, size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(status.noticeTitle,
                      style: MT.label.copyWith(
                          fontSize: 14.5, fontWeight: FontWeight.w600, color: c)),
                  if (status.notice.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(status.notice, style: MT.caption.copyWith(fontSize: 13)),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EarningsCard extends StatelessWidget {
  final OrderModel order;
  const _EarningsCard({required this.order});

  @override
  Widget build(BuildContext context) {
    final released = order.isCompleted;
    final pending = !order.isCompleted && !order.isRefunded;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.savings_outlined, size: 18, color: MT.champagne),
              const SizedBox(width: 8),
              Semantics(
                header: true,
                child: Text('Price breakdown',
                    style: MT.title.copyWith(fontSize: 16)),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _row('Order amount', formatCurrency(order.amountValue)),
          const SizedBox(height: 8),
          _row('Platform commission (9%)',
              '- ${formatCurrency(order.commissionAmount)}'),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Divider(height: 1, color: MT.border),
          ),
          _row('Your share (estimate)', formatCurrency(order.sellerNetAmount), bold: true),
          if (pending) ...[
            const SizedBox(height: 12),
            const Text(
              kPayoutAvailable
                  ? 'Estimate only. Payment and payout are not verified.'
                  : kPayoutUnavailableMessage,
              style: MT.caption,
            ),
          ],
          if (released) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: MT.sage.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(Icons.check_circle_rounded,
                      size: 18, color: MT.sage),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Marked completed'
                      '${order.releasedAt != null ? ' on ${DateFormat('d MMM, h:mm a').format(order.releasedAt!)}' : ''}. '
                      'Payout not verified.',
                      style:
                          MT.label.copyWith(fontSize: 12.5, color: MT.sage),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

enum _StepState { done, current, upcoming, failed }

class _JourneyStep {
  final String label;
  final _StepState state;
  final String? note;
  const _JourneyStep(this.label, this.state, [this.note]);
}

class _JourneyCard extends StatelessWidget {
  final OrderModel order;
  final SellerOrderStatus status;
  const _JourneyCard({required this.order, required this.status});

  String? _fmt(DateTime? d) =>
      d == null ? null : DateFormat('d MMM, h:mm a').format(d);

  List<_JourneyStep> _steps() {
    if (order.isRejected) {
      return const [
        _JourneyStep('Request', _StepState.done),
        _JourneyStep('Declined', _StepState.failed),
      ];
    }
    if (order.isRefunded) {
      return [
        const _JourneyStep('Request', _StepState.done),
        const _JourneyStep(
            'Closed', _StepState.failed, 'Refund not verified'),
      ];
    }

    final step = status.step;
    _StepState stateAt(int i) {
      if (status.isComplete || i < step - 1) return _StepState.done;
      return i == step - 1 ? _StepState.current : _StepState.upcoming;
    }

    String? noteAt(int i, _StepState s) {
      final current = s == _StepState.current;
      switch (i) {
        case 0:
          return current ? 'Waiting for a response' : null;
        case 1:
          return current ? 'Payment is not verified' : null;
        case 2:
          if (!current) return null;
          return kDeliveryAvailable
              ? 'Payment is not verified'
              : 'Payment not verified. Delivery is temporarily unavailable';
        case 3:
          if (!current) return _fmt(order.deliveredAt);
          return kPayoutAvailable
              ? 'Waiting for the buyer to approve'
              : 'Approval is temporarily unavailable';
        case 4:
          return _fmt(order.releasedAt);
      }
      return null;
    }

    return [
      for (var i = 0; i < kSellerOrderSteps.length; i++)
        _JourneyStep(kSellerOrderSteps[i], stateAt(i), noteAt(i, stateAt(i))),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final steps = _steps();
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text('Progress', style: MT.title.copyWith(fontSize: 16)),
          ),
          const SizedBox(height: 16),
          for (var i = 0; i < steps.length; i++)
            _TimelineRow(step: steps[i], isLast: i == steps.length - 1),
        ],
      ),
    );
  }
}

class _TimelineRow extends StatelessWidget {
  final _JourneyStep step;
  final bool isLast;
  const _TimelineRow({required this.step, required this.isLast});

  @override
  Widget build(BuildContext context) {
    final done = step.state == _StepState.done;
    final current = step.state == _StepState.current;
    final failed = step.state == _StepState.failed;
    final Color accent = failed ? MT.error : (current ? MT.champagne : MT.sage);

    final Widget node;
    if (done || failed) {
      node = Container(
        width: 22,
        height: 22,
        decoration: BoxDecoration(shape: BoxShape.circle, color: accent),
        child: Icon(failed ? Icons.close_rounded : Icons.check_rounded,
            size: 14, color: MT.bg),
      );
    } else {
      node = Container(
        width: 22,
        height: 22,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: current ? MT.champagne : MT.border,
            width: 2,
          ),
        ),
        child: current
            ? Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                    shape: BoxShape.circle, color: MT.champagne),
              )
            : null,
      );
    }

    final stateWord = failed
        ? 'not completed'
        : (done ? 'done' : (current ? 'current step' : 'upcoming'));

    return Semantics(
      container: true,
      label: '${step.label}, $stateWord'
          '${step.note != null ? ', ${step.note}' : ''}',
      excludeSemantics: true,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 22,
              child: Column(
                children: [
                  node,
                  if (!isLast)
                    Expanded(
                      child: Container(
                        width: 2,
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        color: done ? MT.sage.withValues(alpha: 0.6) : MT.border,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(bottom: isLast ? 14 : 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      step.label,
                      style: MT.label.copyWith(
                        fontSize: 14.5,
                        fontWeight: current ? FontWeight.w600 : FontWeight.w500,
                        color: step.state == _StepState.upcoming
                            ? MT.textSecondary
                            : (failed ? MT.error : MT.text),
                      ),
                    ),
                    if (step.note != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        step.note!,
                        style: MT.caption.copyWith(
                          fontSize: 12.5,
                          color: current ? MT.champagne : MT.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RefundCard extends StatelessWidget {
  final OrderModel order;
  const _RefundCard({required this.order});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: MT.errorBg,
        borderRadius: BorderRadius.circular(MT.radiusCard),
        border: Border.all(color: MT.error.withValues(alpha: 0.30)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.replay_circle_filled_outlined, color: MT.error),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Recorded as refunded. Refund not verified.',
                  style: MT.label
                      .copyWith(color: MT.error, fontWeight: FontWeight.w600),
                ),
                if (order.refundReason.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(order.refundReason,
                      style: MT.caption.copyWith(fontSize: 13)),
                ],
                if (order.refundedAt != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    DateFormat('d MMM yyyy, h:mm a').format(order.refundedAt!),
                    style: MT.caption.copyWith(fontSize: 11.5),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
