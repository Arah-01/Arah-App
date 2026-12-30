import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../app/theme/midnight_teal.dart';
import '../../app/widgets/brand/arah_ui.dart';
import '../../app/widgets/local_attachment_picker.dart';
import '../../provider/order_provider.dart';
import 'order_phase_widgets.dart';

/// Seller prepares a work submission for an order that is in progress.
///
/// UI ONLY. Nothing is uploaded, saved or sent, and the order status is not
/// changed. Delivery itself is turned off for now (see delivery_rules.dart).
class SubmitWorkScreen extends StatefulWidget {
  final OrderModel order;
  const SubmitWorkScreen({super.key, required this.order});

  @override
  State<SubmitWorkScreen> createState() => _SubmitWorkScreenState();
}

class _SubmitWorkScreenState extends State<SubmitWorkScreen> {
  final _notes = TextEditingController();
  List<PlatformFile> _files = [];
  String? _error;
  bool _done = false;

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _review() async {
    FocusScope.of(context).unfocus();
    if (_files.isEmpty && _notes.text.trim().isEmpty) {
      setState(() => _error = 'Add a note or at least one file.');
      return;
    }
    setState(() => _error = null);

    final count = _files.length;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm submission?'),
        content: Text(
          '$count ${count == 1 ? 'file' : 'files'} selected. Sending work '
          "isn't available yet, so the buyer won't receive anything and the "
          "order status won't change.",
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
    if (confirmed == true && mounted) setState(() => _done = true);
  }

  @override
  Widget build(BuildContext context) {
    final order = watchLiveOrder(context, widget.order);

    return Scaffold(
      backgroundColor: MT.bg,
      appBar: orderPhaseAppBar('Submit work'),
      body: SafeArea(child: _done ? _success() : _form(order)),
    );
  }

  Widget _success() {
    return Center(
      child: SingleChildScrollView(
        child: ArahStateView(
          icon:
              const Icon(Icons.task_alt_rounded, size: 56, color: MT.champagne),
          title: 'Preview complete',
          message: 'Nothing was sent or saved. The buyer has not received '
              'these files, and your order status is unchanged.',
          actions: [
            ArahPrimaryButton(
              label: 'Back to order',
              onPressed: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
  }

  Widget _form(OrderModel order) {
    final open = order.isInEscrow;
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
                MT.pageHPadding, 8, MT.pageHPadding, 24),
            children: [
              Text(order.title, style: MT.title),
              const SizedBox(height: 14),
              PreviewNotice(
                message: open
                    ? "Preview only. Sending work isn't connected yet, so "
                        'nothing here is uploaded or sent to the buyer.'
                    : 'This order is no longer in progress, so work cannot '
                        'be submitted.',
              ),
              const SizedBox(height: 20),
              ArahTextField(
                controller: _notes,
                label: 'Notes for the buyer',
                hint: 'What you made and anything to check',
                minLines: 4,
                maxLines: 8,
                maxLength: 1000,
                keyboardType: TextInputType.multiline,
                textCapitalization: TextCapitalization.sentences,
              ),
              const SizedBox(height: 16),
              LocalAttachmentPicker(
                label: 'Work files',
                files: _files,
                onChanged: (f) => setState(() {
                  _files = f;
                  _error = null;
                }),
              ),
              if (_error != null) ...[
                const SizedBox(height: 14),
                ArahErrorBanner(message: _error!),
              ],
            ],
          ),
        ),
        ArahStickyActionBar(
          child: ArahPrimaryButton(
            label: 'Review submission',
            onPressed: open ? _review : null,
          ),
        ),
      ],
    );
  }
}
