import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../app/theme/midnight_teal.dart';
import '../../models/chat_attachment.dart';
import '../../provider/order_provider.dart';
import '../chat/attachment_message.dart' show attachmentIcon;
import '../disputes/raise_dispute_screen.dart';
import 'order_phase_widgets.dart';

/// Display data for one delivered file. It deliberately has no URL: preview
/// and download need a private, authorised link from the server.
class SubmittedFile {
  final String name;
  final int sizeBytes;
  const SubmittedFile({required this.name, required this.sizeBytes});
}

/// Shown only in debug builds, on request, to check the file list layout.
const _sampleFiles = [
  SubmittedFile(name: 'sample-report.pdf', sizeBytes: 1843200),
  SubmittedFile(name: 'sample-mockup.png', sizeBytes: 734000),
];

/// Buyer's view of the work submitted for an order.
///
/// UI ONLY. [files] and [notes] are empty until a backend supplies them. The
/// date shown is the order's existing `deliveredAt`.
class SubmittedWorkView extends StatefulWidget {
  final OrderModel order;
  final List<SubmittedFile> files;
  final String notes;

  const SubmittedWorkView({
    super.key,
    required this.order,
    this.files = const [],
    this.notes = '',
  });

  @override
  State<SubmittedWorkView> createState() => _SubmittedWorkViewState();
}

class _SubmittedWorkViewState extends State<SubmittedWorkView> {
  bool _showSample = false;

  void _preview(SubmittedFile file) {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(_iconFor(file), size: 56, color: MT.sage),
              const SizedBox(height: 12),
              Text(file.name, style: MT.title, textAlign: TextAlign.center),
              const SizedBox(height: 8),
              const Text("Preview isn't available yet.", style: MT.body),
            ],
          ),
        ),
      ),
    );
  }

  void _download() {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(
          content: Text("Download isn't available yet. No file was saved.")));
  }

  IconData _iconFor(SubmittedFile f) => attachmentIcon(
      AttachmentRules.kindOfExtension(AttachmentRules.extensionOf(f.name)));

  @override
  Widget build(BuildContext context) {
    final order = watchLiveOrder(context, widget.order);
    final date = order.deliveredAt;
    final files = _showSample ? _sampleFiles : widget.files;

    return Scaffold(
      backgroundColor: MT.bg,
      appBar: orderPhaseAppBar('Submitted work'),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
              MT.pageHPadding, 8, MT.pageHPadding, 24),
          children: [
            Text(order.title, style: MT.title),
            const SizedBox(height: 4),
            Text(
              date == null
                  ? 'Submission date not available'
                  : 'Marked delivered on '
                      '${DateFormat('d MMM yyyy, h:mm a').format(date)}',
              style: MT.caption,
            ),
            if (order.isDelivered) ...[
              const SizedBox(height: 18),
              const _ReviewCountdownPlaceholder(),
            ],
            if (widget.notes.isNotEmpty) ...[
              const SizedBox(height: 18),
              const Text("Seller's notes", style: MT.label),
              const SizedBox(height: 6),
              Text(widget.notes, style: MT.body),
            ],
            const SizedBox(height: 22),
            Text('Files', style: MT.title.copyWith(fontSize: 16)),
            const SizedBox(height: 10),
            if (_showSample) ...[
              const PreviewNotice(
                  message: 'Sample files for layout testing. These are not '
                      'from the seller.'),
              const SizedBox(height: 10),
            ],
            if (files.isEmpty) ...[
              const PreviewNotice(
                  message: "Delivered files can't be shown in the app yet. "
                      'This does not mean the seller sent nothing.'),
              if (kDebugMode)
                TextButton(
                  onPressed: () => setState(() => _showSample = true),
                  child: const Text('Show sample files (debug only)'),
                ),
            ],
            for (final file in files)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(_iconFor(file), color: MT.sage),
                title: Text(file.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: MT.label),
                subtitle: Text(AttachmentRules.formatBytes(file.sizeBytes),
                    style: MT.caption),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Preview ${file.name}',
                      icon: const Icon(Icons.visibility_outlined),
                      onPressed: () => _preview(file),
                    ),
                    IconButton(
                      tooltip: 'Download ${file.name}',
                      icon: const Icon(Icons.download_rounded),
                      onPressed: _download,
                    ),
                  ],
                ),
              ),
            if (order.fundsHeld) ...[
              const SizedBox(height: 22),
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
          ],
        ),
      ),
    );
  }
}

/// Static placeholder. No timer runs; the deadline must come from the server
/// so that the device clock can't change it.
class _ReviewCountdownPlaceholder extends StatelessWidget {
  const _ReviewCountdownPlaceholder();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: MT.card,
        borderRadius: BorderRadius.circular(MT.radiusCard),
        border: Border.all(color: MT.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('48-hour review window', style: MT.label),
          const SizedBox(height: 8),
          Text('--h --m remaining',
              style: MT.display.copyWith(color: MT.textSecondary)),
          const SizedBox(height: 8),
          const Text(
            "The countdown isn't active yet. This screen does not start a "
            'timer or release payment.',
            style: MT.caption,
          ),
        ],
      ),
    );
  }
}
