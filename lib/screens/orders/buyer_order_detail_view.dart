import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../app/theme/midnight_teal.dart';
import '../../app/widgets/brand/arah_ui.dart';
import '../../provider/order_provider.dart';
import '../../provider/user_provider.dart';
import '../../utils/order_rules.dart';
import '../../utils/payment_rules.dart';
import '../../utils/seller_rules.dart';
import '../disputes/raise_dispute_screen.dart';
import '../reviews/rating_flow.dart';
import 'buyer_orders_widgets.dart';
import 'checkout_preview_screen.dart';
import 'order_phase_widgets.dart';
import 'submitted_work_view.dart';

/// Buyer's view of a single order: where it stands, what happens next,
/// the full journey, the payment breakdown and the actions available now.
///
/// Presentation only; no status logic lives here. Pay, refund and release are
/// turned off by the switches in payment_rules.dart.
class BuyerOrderDetailView extends StatefulWidget {
  final OrderModel order;
  const BuyerOrderDetailView({super.key, required this.order});

  @override
  State<BuyerOrderDetailView> createState() => _BuyerOrderDetailViewState();
}

enum _Busy { none, pay, release, refund, accept, reject }

class _BuyerOrderDetailViewState extends State<BuyerOrderDetailView> {
  _Busy _busy = _Busy.none;

  bool get _isBusy => _busy != _Busy.none;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<OrderProvider>();
    final currentUid = context.watch<UserProvider>().uid;

    // Keep the screen live: use the freshest copy from the provider lists.
    final order = [
      ...provider.activeOrders,
      ...provider.completedOrders,
    ].firstWhere((o) => o.id == widget.order.id, orElse: () => widget.order);

    final status = BuyerOrderStatus.of(order.status);
    final seller = buyerOrderSellerName(order);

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
                  _HeroCard(order: order, status: status, seller: seller),
                  const SizedBox(height: 14),
                  _NoticeCard(status: status),
                  const SizedBox(height: 14),
                  if (RatingFlow.canRate(order, isSeller: false)) ...[
                    RatingReminderCard(order: order, isSeller: false),
                    const SizedBox(height: 14),
                  ],
                  if (!order.isRejected && !order.isRefunded) ...[
                    OrderDeadlineCard(order: order),
                    const SizedBox(height: 14),
                  ],
                  if (order.isAwaitingPayment) ...[
                    OrderLinkCard(
                      icon: Icons.receipt_long_outlined,
                      title: 'Checkout preview',
                      subtitle: 'Breakdown and payment status. Pay is off.',
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) =>
                                CheckoutPreviewScreen(order: order)),
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  if (order.isDelivered || order.isCompleted) ...[
                    OrderLinkCard(
                      icon: Icons.folder_open_outlined,
                      title: 'Submitted work',
                      subtitle: 'Delivery date and files',
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => SubmittedWorkView(order: order)),
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  _JourneyCard(order: order, status: status),
                  const SizedBox(height: 14),
                  _BreakdownCard(order: order),
                  if (order.fundsHeld) ...[
                    const SizedBox(height: 14),
                    const DisputeStatusCard(),
                    const SizedBox(height: 14),
                    OrderLinkCard(
                      icon: Icons.flag_outlined,
                      title: 'Raise a dispute',
                      subtitle: 'Preview only. Disputes are not filed yet.',
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => RaiseDisputeScreen(order: order)),
                      ),
                    ),
                  ],
                  if (order.isRefunded) ...[
                    const SizedBox(height: 14),
                    _RefundCard(order: order),
                  ],
                ],
              ),
            ),
            ArahStickyActionBar(
              child: _actions(context, order, currentUid, seller),
            ),
          ],
        ),
      ),
    );
  }

  // ── Actions ─────────────────────────────────────────────────────────────

  Widget _actions(
      BuildContext context, OrderModel o, String currentUid, String seller) {
    final chat = BuyerActionButton(
      label: 'Chat',
      icon: Icons.chat_bubble_outline_rounded,
      onPressed:
          _isBusy ? null : () => openBuyerOrderChat(context, o, currentUid),
    );
    final Widget refund = kRefundAvailable
        ? BuyerActionButton(
            label: 'Request refund',
            icon: Icons.replay_rounded,
            style: BuyerActionStyle.danger,
            loading: _busy == _Busy.refund,
            onPressed: _isBusy ? null : () => _showRefundDialog(o),
          )
        : const PreviewNotice(message: kRefundUnavailableMessage);

    if (o.isPendingApproval) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: BuyerActionButton(
                  label: 'Reject',
                  icon: Icons.close_rounded,
                  style: BuyerActionStyle.danger,
                  loading: _busy == _Busy.reject,
                  onPressed: _isBusy ? null : () => _confirmReject(o),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: BuyerActionButton(
                  label: 'Accept',
                  icon: Icons.check_rounded,
                  style: BuyerActionStyle.primary,
                  loading: _busy == _Busy.accept,
                  onPressed: _isBusy ? null : () => _accept(o),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          chat,
        ],
      );
    }

    if (o.isAwaitingPayment) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (kPaymentAvailable)
            BuyerActionButton(
              label: 'Pay ${formatCurrency(o.amountValue)}',
              icon: Icons.lock_outline_rounded,
              style: BuyerActionStyle.primary,
              loading: _busy == _Busy.pay,
              onPressed: _isBusy ? null : () => _showPaymentSheet(o),
            )
          else
            const PreviewNotice(message: kPaymentUnavailableMessage),
          const SizedBox(height: 10),
          BuyerActionButton(
            label: 'Chat with $seller',
            icon: Icons.chat_bubble_outline_rounded,
            onPressed:
                _isBusy ? null : () => openBuyerOrderChat(context, o, currentUid),
          ),
        ],
      );
    }

    if (o.isInEscrow) {
      return _chatAndRefund(chat, refund);
    }

    if (o.isDelivered) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (kPayoutAvailable)
            BuyerActionButton(
              label: 'Approve & release payment',
              icon: Icons.check_circle_outline_rounded,
              style: BuyerActionStyle.primary,
              loading: _busy == _Busy.release,
              onPressed: _isBusy ? null : () => _confirmRelease(o),
            )
          else
            const PreviewNotice(message: kPayoutUnavailableMessage),
          const SizedBox(height: 10),
          _chatAndRefund(chat, refund),
        ],
      );
    }

    return BuyerActionButton(
      label: 'Chat with $seller',
      icon: Icons.chat_bubble_outline_rounded,
      onPressed: () => openBuyerOrderChat(context, o, currentUid),
    );
  }

  /// Side by side when both are buttons; stacked under the notice otherwise.
  Widget _chatAndRefund(Widget chat, Widget refund) {
    if (kRefundAvailable) {
      return Row(
        children: [
          Expanded(child: chat),
          const SizedBox(width: 10),
          Expanded(child: refund),
        ],
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [refund, const SizedBox(height: 10), chat],
    );
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _accept(OrderModel o) => _decide(
        _Busy.accept,
        () => context.read<OrderProvider>().acceptOrder(o.id),
        'Application accepted. Payment is not verified yet.',
      );

  Future<void> _confirmReject(OrderModel o) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reject this application?'),
        content: Text(
          'The application for "${o.title}" will be rejected. This can\'t '
          'be undone.',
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
            child: const Text('Reject'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;

    await _decide(
      _Busy.reject,
      () => context.read<OrderProvider>().rejectOrder(o.id),
      'Application rejected.',
    );
  }

  Future<void> _decide(
      _Busy busy, Future<void> Function() action, String success) async {
    setState(() => _busy = busy);
    try {
      await action();
      _toast(success);
    } on OrderActionException catch (e) {
      _toast(e.message);
    } on SellerRestrictionException catch (e) {
      _toast(e.message);
    } catch (_) {
      _toast('Something went wrong. Check your connection and try again.');
    } finally {
      if (mounted) setState(() => _busy = _Busy.none);
    }
  }

  Future<void> _showPaymentSheet(OrderModel o) async {
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            MT.pageHPadding,
            4,
            MT.pageHPadding,
            20 + MediaQuery.of(ctx).viewInsets.bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.lock_outline_rounded,
                      color: MT.champagne, size: 22),
                  const SizedBox(width: 10),
                  Text('Payment', style: MT.title.copyWith(fontSize: 20)),
                ],
              ),
              const SizedBox(height: 18),
              _row('Order amount', formatCurrency(o.amountValue)),
              const SizedBox(height: 8),
              _row('Platform commission (9%)',
                  formatCurrency(o.commissionAmount)),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Divider(height: 1, color: MT.border),
              ),
              _row('Order total', formatCurrency(o.amountValue), bold: true),
              const SizedBox(height: 12),
              Text(
                "Payment can't be verified in the app yet. No amount is "
                'confirmed as received or held.',
                style: MT.caption,
              ),
              const SizedBox(height: 22),
              ArahPrimaryButton(
                label: 'Pay ${formatCurrency(o.amountValue)}',
                icon: Icons.lock_outline_rounded,
                onPressed: () => Navigator.pop(ctx, true),
              ),
              const SizedBox(height: 4),
              Center(
                child: TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Cancel'),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _busy = _Busy.pay);
    try {
      await context.read<OrderProvider>().payOrder(o.id);
      _toast('Payment request sent. Payment is not verified.');
    } catch (_) {
      _toast("Payment couldn't be completed. Please try again.");
    } finally {
      if (mounted) setState(() => _busy = _Busy.none);
    }
  }

  Future<void> _confirmRelease(OrderModel o) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Approve & release payment?'),
        content: Text(
          'This approves the work and requests a payout of '
          '${formatCurrency(o.sellerNetAmount)} (after the 9% platform '
          "commission). The app can't verify the payout.",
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
            child: const Text('Release payment'),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;
    setState(() => _busy = _Busy.release);
    try {
      await context.read<OrderProvider>().releaseOrder(o.id, o.taskId);
      _toast('Approval sent. Payout is not verified.');
    } catch (_) {
      _toast('Something went wrong. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = _Busy.none);
    }
  }

  Future<void> _showRefundDialog(OrderModel o) async {
    // null = cancelled, otherwise the (possibly empty) reason.
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => _RefundDialog(amount: formatCurrency(o.amountValue)),
    );

    if (reason == null || !mounted) return;
    setState(() => _busy = _Busy.refund);
    try {
      await context
          .read<OrderProvider>()
          .requestRefund(o.id, o.taskId, reason: reason);
      _toast('Refund request sent. The refund is not verified.');
    } catch (_) {
      _toast('Something went wrong. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = _Busy.none);
    }
  }
}

class _RefundDialog extends StatefulWidget {
  final String amount;
  const _RefundDialog({required this.amount});

  @override
  State<_RefundDialog> createState() => _RefundDialogState();
}

class _RefundDialogState extends State<_RefundDialog> {
  final TextEditingController _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Request a refund'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Request a refund of ${widget.amount} and reopen this task. '
              "The app can't verify that money is returned.",
              style: MT.body.copyWith(fontSize: 14),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _reason,
              maxLines: 2,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(hintText: 'Reason (optional)'),
            ),
          ],
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _reason.text.trim()),
          style: FilledButton.styleFrom(
            backgroundColor: MT.error,
            foregroundColor: MT.bg,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          child: const Text('Request refund'),
        ),
      ],
    );
  }
}

// ── Shared row helper ───────────────────────────────────────────────────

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
  final BuyerOrderStatus status;
  final String seller;
  const _HeroCard(
      {required this.order, required this.status, required this.seller});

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
                BuyerStatusBadge(status: status),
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
              BuyerAvatar(name: seller, size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Seller', style: MT.caption.copyWith(fontSize: 11.5)),
                    Text(seller,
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
  final BuyerOrderStatus status;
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

enum _StepState { done, current, upcoming, failed }

class _JourneyStep {
  final String label;
  final _StepState state;
  final String? note;
  const _JourneyStep(this.label, this.state, [this.note]);
}

class _JourneyCard extends StatelessWidget {
  final OrderModel order;
  final BuyerOrderStatus status;
  const _JourneyCard({required this.order, required this.status});

  String? _fmt(DateTime? d) =>
      d == null ? null : DateFormat('d MMM, h:mm a').format(d);

  List<_JourneyStep> _steps() {
    if (order.isRejected) {
      return const [
        _JourneyStep('Requested', _StepState.done),
        _JourneyStep('Declined', _StepState.failed),
      ];
    }
    if (order.isRefunded) {
      return [
        const _JourneyStep('Requested', _StepState.done),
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
      switch (i) {
        case 0:
          return s == _StepState.current ? 'Waiting for your approval' : null;
        case 1:
          return s == _StepState.current
              ? 'Payment is not verified'
              : null;
        case 2:
          return s == _StepState.current
              ? 'Payment is not verified'
              : null;
        case 3:
          return s == _StepState.current
              ? 'Waiting for your review'
              : _fmt(order.deliveredAt);
        case 4:
          return _fmt(order.releasedAt);
      }
      return null;
    }

    return [
      for (var i = 0; i < kBuyerOrderSteps.length; i++)
        _JourneyStep(kBuyerOrderSteps[i], stateAt(i), noteAt(i, stateAt(i))),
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

    final Color accent =
        failed ? MT.error : (current ? MT.champagne : MT.sage);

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
                        fontWeight:
                            current ? FontWeight.w600 : FontWeight.w500,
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

class _BreakdownCard extends StatelessWidget {
  final OrderModel order;
  const _BreakdownCard({required this.order});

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
              const Icon(Icons.receipt_long_outlined,
                  size: 18, color: MT.champagne),
              const SizedBox(width: 8),
              Semantics(
                header: true,
                child:
                    Text('Price breakdown', style: MT.title.copyWith(fontSize: 16)),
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
          _row('Seller share (estimate)', formatCurrency(order.sellerNetAmount),
              bold: true),
          if (pending) ...[
            const SizedBox(height: 12),
            Text(
              'Estimate after the 9% platform commission. Payment and payout '
              'are not verified.',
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
                      style: MT.label
                          .copyWith(fontSize: 12.5, color: MT.sage),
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
                  style: MT.label.copyWith(
                      color: MT.error, fontWeight: FontWeight.w600),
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
