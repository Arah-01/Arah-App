import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../app/theme/midnight_teal.dart';
import '../../app/widgets/brand/arah_ui.dart';
import '../../app/widgets/local_attachment_picker.dart';
import '../../provider/order_provider.dart';
import '../orders/order_phase_widgets.dart';
import '../profile/contact_us_screen.dart';

/// UI labels only; these are not agreed backend values.
const _reasons = [
  'Not delivered',
  'Incomplete',
  "Doesn't match brief",
  'Quality issue',
  'Other',
];

const _minDescription = 20;

/// Buyer drafts a dispute for an order whose payment is held.
///
/// UI ONLY. Nothing is filed, uploaded or saved, no status changes and no
/// money is frozen, released or refunded.
class RaiseDisputeScreen extends StatefulWidget {
  final OrderModel order;
  const RaiseDisputeScreen({super.key, required this.order});

  @override
  State<RaiseDisputeScreen> createState() => _RaiseDisputeScreenState();
}

class _RaiseDisputeScreenState extends State<RaiseDisputeScreen> {
  final _formKey = GlobalKey<FormState>();
  final _description = TextEditingController();
  List<PlatformFile> _evidence = [];
  String? _reason;
  bool _reasonMissing = false;
  bool _previewed = false;

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  Future<void> _review() async {
    FocusScope.of(context).unfocus();
    final valid = _formKey.currentState!.validate();
    setState(() => _reasonMissing = _reason == null);
    if (!valid) arahScrollToFirstError(_formKey.currentContext!);
    if (!valid || _reason == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm this dispute?'),
        content: Text(
          'Reason: $_reason. Filing disputes is not available yet, so this '
          "won't be sent and nothing about this order will change.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Finish preview'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) setState(() => _previewed = true);
  }

  void _contactSupport() => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const ContactUsScreen()),
      );

  @override
  Widget build(BuildContext context) {
    final order = watchLiveOrder(context, widget.order);
    final open = order.fundsHeld;

    return Scaffold(
      backgroundColor: MT.bg,
      appBar: orderPhaseAppBar('Raise a dispute'),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                    MT.pageHPadding, 8, MT.pageHPadding, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(order.title, style: MT.title),
                    const SizedBox(height: 14),
                    PreviewNotice(
                      message: open
                          ? "Preview only. Disputes can't be filed from the "
                              'app yet. If you need help now, contact support.'
                          : "A dispute can't be raised for this order in its "
                              'current state.',
                    ),
                    TextButton(
                      onPressed: _contactSupport,
                      child: const Text('Contact support'),
                    ),
                    const SizedBox(height: 8),
                    const _StatusPlaceholder(),
                    const SizedBox(height: 20),
                    if (!_previewed) _form(),
                  ],
                ),
              ),
            ),
            ArahStickyActionBar(
              child: _previewed
                  ? ArahPrimaryButton(
                      label: 'Back to order',
                      onPressed: () => Navigator.pop(context),
                    )
                  : ArahPrimaryButton(
                      label: 'Review dispute',
                      onPressed: open ? _review : null,
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _form() {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Reason', style: MT.label),
          const SizedBox(height: 10),
          Wrap(
            runSpacing: 8,
            children: [
              for (final reason in _reasons)
                ArahChoicePill(
                  label: reason,
                  selected: _reason == reason,
                  onTap: () => setState(() {
                    _reason = reason;
                    _reasonMissing = false;
                  }),
                ),
            ],
          ),
          if (_reasonMissing) ...[
            const SizedBox(height: 8),
            Text('Choose a reason.',
                style: MT.caption.copyWith(color: MT.error)),
          ],
          const SizedBox(height: 20),
          ArahTextField(
            controller: _description,
            label: 'What happened?',
            hint: 'What was agreed and what went wrong',
            minLines: 5,
            maxLines: 10,
            maxLength: 2000,
            keyboardType: TextInputType.multiline,
            textCapitalization: TextCapitalization.sentences,
            validator: (v) => (v ?? '').trim().length < _minDescription
                ? 'Write at least $_minDescription characters.'
                : null,
          ),
          const SizedBox(height: 16),
          LocalAttachmentPicker(
            label: 'Evidence (optional)',
            files: _evidence,
            onChanged: (f) => setState(() => _evidence = f),
          ),
        ],
      ),
    );
  }
}

/// Where the server's dispute status will appear.
class _StatusPlaceholder extends StatelessWidget {
  const _StatusPlaceholder();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: MT.card,
        borderRadius: BorderRadius.circular(MT.radiusCard),
        border: Border.all(color: MT.border),
      ),
      child: const Row(
        children: [
          Icon(Icons.flag_outlined, color: MT.textSecondary),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Dispute status: not filed', style: MT.label),
                SizedBox(height: 2),
                Text('Nothing has been sent to ARAH or the seller.',
                    style: MT.caption),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
