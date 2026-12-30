import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../app/theme/midnight_teal.dart';
import '../../provider/order_provider.dart';
import '../../provider/user_provider.dart';
import '../orders/order_phase_widgets.dart';

/// The one rating flow for both roles. It calls the existing
/// [OrderProvider.saveRating] and reports success only when that completes.
class RatingFlow {
  RatingFlow._();

  // Orders being sent or already sent, so one can't be rated twice while the
  // order stream catches up.
  static final Set<String> _locked = {};

  static String _key(OrderModel o, bool isSeller) => '${o.id}/$isSeller';

  static bool canRate(OrderModel order, {required bool isSeller}) =>
      order.isCompleted &&
      !(isSeller ? order.ratedBySeller : order.ratedByBuyer) &&
      (isSeller ? order.buyerId : order.sellerId).isNotEmpty &&
      !_locked.contains(_key(order, isSeller));

  static Future<void> rate(BuildContext context, OrderModel order,
      {required bool isSeller}) async {
    if (!canRate(order, isSeller: isSeller)) return;
    final provider = context.read<OrderProvider>();
    final raterId = context.read<UserProvider>().uid;
    final messenger = ScaffoldMessenger.of(context);
    final name = isSeller ? order.buyerName : order.sellerName;

    final result = await showDialog<_RatingResult>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _RatingDialog(
          name: name.isNotEmpty ? name : (isSeller ? 'the buyer' : 'the seller')),
    );
    if (result == null) return;

    Future<void> send() async {
      if (!_locked.add(_key(order, isSeller))) return;
      void show(SnackBar bar) => messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(bar);
      show(const SnackBar(content: Text('Sending your rating…')));
      try {
        await provider.saveRating(
          orderId: order.id,
          ratedUserId: isSeller ? order.buyerId : order.sellerId,
          raterId: raterId,
          rating: result.rating,
          isBuyerRating: !isSeller,
          reviewText: result.review,
        );
        show(const SnackBar(content: Text('Thanks — your rating was submitted.')));
      } catch (_) {
        _locked.remove(_key(order, isSeller));
        show(SnackBar(
          content: const Text("Your rating wasn't submitted."),
          action: SnackBarAction(label: 'Retry', onPressed: send),
        ));
      }
    }

    await send();
  }
}

/// Reminder on a completed order that the user hasn't rated. Nothing is
/// scheduled; it appears whenever the order is opened.
class RatingReminderCard extends StatefulWidget {
  final OrderModel order;
  final bool isSeller;
  const RatingReminderCard(
      {super.key, required this.order, required this.isSeller});

  @override
  State<RatingReminderCard> createState() => _RatingReminderCardState();
}

class _RatingReminderCardState extends State<RatingReminderCard> {
  @override
  Widget build(BuildContext context) {
    if (!RatingFlow.canRate(widget.order, isSeller: widget.isSeller)) {
      return const SizedBox.shrink();
    }
    return OrderLinkCard(
      icon: Icons.star_outline_rounded,
      title: "You haven't rated this order",
      subtitle: widget.isSeller ? 'Rate the buyer' : 'Rate the seller',
      onTap: () async {
        await RatingFlow.rate(context, widget.order, isSeller: widget.isSeller);
        if (mounted) setState(() {});
      },
    );
  }
}

class _RatingResult {
  final double rating;
  final String review;
  const _RatingResult(this.rating, this.review);
}

class _RatingDialog extends StatefulWidget {
  final String name;
  const _RatingDialog({required this.name});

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
              'How was working with ${widget.name}?',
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
