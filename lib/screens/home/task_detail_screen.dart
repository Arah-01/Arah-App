import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../app/theme/midnight_teal.dart';
import '../../app/widgets/brand/arah_ui.dart';
import '../../models/task_model.dart';
import '../../provider/user_provider.dart';
import '../../services/firestore_service.dart';
import '../chat/chat_screen.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:open_file/open_file.dart';

class TaskDetailScreen extends StatelessWidget {
  final TaskModel task;
  final bool isSeller; // true = shown in seller workspace

  const TaskDetailScreen({
    super.key,
    required this.task,
    this.isSeller = false,
  });

  String _statusLabel(String status) {
    if (status.isEmpty) return 'Unknown';
    final words = status.replaceAll('_', ' ').split(' ');
    return words
        .where((w) => w.isNotEmpty)
        .map((w) => w[0].toUpperCase() + w.substring(1))
        .join(' ');
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'open':
        return MT.sage;
      case 'in_progress':
        return MT.champagne;
      default:
        return MT.textSecondary;
    }
  }

  String _attachmentName(String urlOrPath) {
    var fileName = urlOrPath.split(RegExp(r'[/\\]')).last;
    if (fileName.contains('?')) {
      fileName = fileName.split('?').first;
    }
    try {
      fileName = Uri.decodeFull(fileName);
    } catch (_) {}
    return fileName;
  }

  @override
  Widget build(BuildContext context) {
    final userProvider = context.read<UserProvider>();
    final currentUid = userProvider.uid;
    final isOwnTask = task.buyerId == currentUid;
    final alreadyOrdered = task.orderTakers.contains(currentUid);
    final statusColor = _statusColor(task.status);

    return Scaffold(
      backgroundColor: MT.bg,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: MT.bg,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        elevation: 0,
        foregroundColor: MT.text,
        title: const Text(
          'Task Details',
          style: TextStyle(
            fontFamily: MT.font,
            fontWeight: FontWeight.w600,
            fontSize: 18,
            color: MT.text,
          ),
        ),
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _HeroCard(
                    category: task.category,
                    subCategory: task.subCategory,
                    title: task.title,
                    price: task.price,
                    budgetType: task.budgetType,
                    statusLabel: _statusLabel(task.status),
                    statusColor: statusColor,
                    isBeginnerFriendly: task.isBeginnerFriendly,
                  ),
                  const SizedBox(height: 20),

                  // Key facts: deadline / posted
                  _FactsRow(
                    deadline: task.deadline == null
                        ? null
                        : DateFormat('MMM d, y').format(task.deadline!),
                    posted: task.postedTime.isNotEmpty ? task.postedTime : null,
                  ),

                  _sectionTitle('Description', Icons.notes_rounded),
                  _SurfaceCard(
                    child: Text(
                      task.description.isNotEmpty
                          ? task.description
                          : 'No description provided. Please contact the '
                              'poster for more details.',
                      style: MT.body.copyWith(
                        fontSize: 14.5,
                        height: 1.6,
                        color: task.description.isNotEmpty
                            ? MT.text.withOpacity(0.88)
                            : MT.textSecondary,
                        fontStyle: task.description.isNotEmpty
                            ? FontStyle.normal
                            : FontStyle.italic,
                      ),
                    ),
                  ),

                  if (task.tags.isNotEmpty) ...[
                    _sectionTitle('Required Skills', Icons.bolt_rounded),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children:
                          task.tags.map((tag) => _SkillChip(tag)).toList(),
                    ),
                  ],

                  if (task.attachments.isNotEmpty) ...[
                    _sectionTitle('Attachments', Icons.attach_file_rounded),
                    Column(
                      children: task.attachments.map((urlOrPath) {
                        final fileName = _attachmentName(urlOrPath);
                        return _AttachmentTile(
                          fileName: fileName,
                          onTap: () => _showAttachmentOptions(
                            context,
                            fileName,
                            urlOrPath,
                          ),
                        );
                      }).toList(),
                    ),
                  ],

                  _sectionTitle(
                    isSeller ? 'Posted by' : 'Task owner',
                    Icons.person_outline_rounded,
                  ),
                  _SurfaceCard(
                    child: Column(
                      children: [
                        if (task.buyerName.isNotEmpty)
                          _infoRow(
                            icon: Icons.person_outline,
                            label: 'Posted by',
                            value: task.buyerName,
                          ),
                        if (task.buyerName.isNotEmpty)
                          const _RowDivider(),
                        _infoRow(
                          icon: Icons.flag_outlined,
                          label: 'Status',
                          value: _statusLabel(task.status),
                          valueColor: statusColor,
                        ),
                        if (task.budgetType.isNotEmpty) ...[
                          const _RowDivider(),
                          _infoRow(
                            icon: Icons.payments_outlined,
                            label: 'Budget type',
                            value: task.budgetType,
                          ),
                        ],
                        if (isOwnTask && task.orderTakers.isNotEmpty) ...[
                          const _RowDivider(),
                          _infoRow(
                            icon: Icons.shopping_bag_outlined,
                            label: 'Orders placed',
                            value: '${task.orderTakers.length}',
                          ),
                        ],
                      ],
                    ),
                  ),

                  const SizedBox(height: 28),

                  if (!isOwnTask) ...[
                    if (isSeller && alreadyOrdered)
                      const Padding(
                        padding: EdgeInsets.only(bottom: 12),
                        child: _NoticeBanner(
                          icon: Icons.check_circle_outline,
                          text: "You've already ordered this task.",
                        ),
                      ),
                    _TaskActions(
                      isSeller: isSeller,
                      onMessage: () => _handleAction(context, userProvider),
                      onTakeOrder: () =>
                          _handleTaskOrder(context, userProvider),
                    ),
                  ] else
                    const _NoticeBanner(
                      icon: Icons.info_outline_rounded,
                      text: 'This is your task',
                    ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _sectionTitle(String title, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 10),
      child: Row(
        children: [
          Icon(icon, size: 16, color: MT.champagne),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: MT.font,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                letterSpacing: 1.1,
                color: MT.champagne,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoRow({
    required IconData icon,
    required String label,
    required String value,
    Color? valueColor,
  }) {
    return Row(
      children: [
        Icon(icon, size: 18, color: MT.textSecondary),
        const SizedBox(width: 10),
        Text(label, style: MT.caption.copyWith(fontSize: 14)),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: MT.font,
              color: valueColor ?? MT.text,
              fontWeight: FontWeight.w600,
              fontSize: 14,
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _handleAction(
      BuildContext context, UserProvider userProvider) async {
    final currentUid = userProvider.uid;
    final otherUid = task.buyerId.isNotEmpty ? task.buyerId : 'unknown';

    if (otherUid == currentUid || otherUid == 'unknown') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Cannot chat with yourself or unknown user.')),
      );
      return;
    }

    try {
      final firestoreService = FirestoreService();
      // Task-scoped chat room
      final chatId = await firestoreService.createOrGetChatRoom(
        currentUid,
        otherUid,
        taskId: task.id.isNotEmpty ? task.id : null,
      );
      final otherInfo = await firestoreService.getUserBasicInfo(otherUid);

      if (!context.mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChatScreen(
            chatId: chatId,
            otherUserId: otherUid,
            otherUserName: otherInfo['name'] ?? task.buyerName,
            taskId: task.id,
            taskTitle: task.title,
            taskPrice: task.price,
            isBuyer: !isSeller, // Buyer can assign; Seller cannot
          ),
        ),
      );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to open chat: $e')),
        );
      }
    }
  }

  Future<void> _handleTaskOrder(BuildContext context, UserProvider userProvider) async {
    final currentUid = userProvider.uid;
    
    if (task.orderTakers.contains(currentUid)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('You have already ordered this task.')),
      );
      return;
    }

    try {
      final firestoreService = FirestoreService();
      await firestoreService.placeTaskOrder(
        task: task,
        sellerId: currentUid,
        sellerName: userProvider.name,
      );

      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Order placed successfully! 🎉 Check My Orders.'),
        ),
      );
      Navigator.pop(context); // Go back after order
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to place order: $e')),
        );
      }
    }
  }

  void _showAttachmentOptions(BuildContext context, String fileName, String urlOrPath) {
    showModalBottomSheet(
      context: context,
      backgroundColor: MT.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: MT.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Text(
                  fileName,
                  style: MT.title.copyWith(fontSize: 16),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 20),
                ListTile(
                  leading: const Icon(Icons.download, color: MT.champagne),
                  title: const Text('Download / Open Attachment', style: MT.label),
                  onTap: () async {
                    Navigator.pop(context);
                    
                    final isHttp = urlOrPath.startsWith('http');
                    
                    if (isHttp) {
                      final uri = Uri.tryParse(urlOrPath);
                      if (uri != null) {
                        try {
                          bool launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
                          if (!launched) {
                            launched = await launchUrl(uri, mode: LaunchMode.platformDefault);
                          }
                          if (!launched && context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Could not open the web attachment.'),
                                duration: Duration(seconds: 4),
                              ),
                            );
                          }
                        } catch (e) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Could not open the web attachment.'),
                                duration: Duration(seconds: 4),
                              ),
                            );
                          }
                        }
                      }
                    } else {
                      try {
                        final result = await OpenFile.open(urlOrPath);
                        if (result.type != ResultType.done && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Could not open file: ${result.message}'),
                              duration: const Duration(seconds: 4),
                            ),
                          );
                        }
                      } catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Error opening file: $e'),
                              duration: const Duration(seconds: 4),
                            ),
                          );
                        }
                      }
                    }
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.close, color: MT.textSecondary),
                  title: const Text('Cancel', style: MT.label),
                  onTap: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Title, category, price and status at the top of the screen.
class _HeroCard extends StatelessWidget {
  const _HeroCard({
    required this.category,
    required this.subCategory,
    required this.title,
    required this.price,
    required this.budgetType,
    required this.statusLabel,
    required this.statusColor,
    required this.isBeginnerFriendly,
  });

  final String category;
  final String subCategory;
  final String title;
  final String price;
  final String budgetType;
  final String statusLabel;
  final Color statusColor;
  final bool isBeginnerFriendly;

  @override
  Widget build(BuildContext context) {
    final categoryText =
        subCategory.isNotEmpty ? '$category \u00B7 $subCategory' : category;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(MT.radiusCard),
        border: Border.all(color: MT.champagne.withOpacity(0.28)),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [MT.elevated, MT.card],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _Pill(
                label: categoryText,
                color: MT.sage,
                maxWidth: 240,
              ),
              _Pill(label: statusLabel, color: statusColor, dot: true),
              if (isBeginnerFriendly)
                const _Pill(
                  label: 'Beginner friendly',
                  color: MT.champagne,
                  icon: Icons.star_rounded,
                ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            title,
            style: MT.display.copyWith(fontSize: 22, height: 1.3),
          ),
          const SizedBox(height: 18),
          Container(height: 1, color: MT.border),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      budgetType.isNotEmpty ? budgetType : 'Budget',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: MT.caption,
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        price,
                        maxLines: 1,
                        style: const TextStyle(
                          fontFamily: MT.font,
                          color: MT.champagne,
                          fontWeight: FontWeight.w700,
                          fontSize: 28,
                          height: 1.2,
                        ),
                      ),
                    ),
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

class _Pill extends StatelessWidget {
  const _Pill({
    required this.label,
    required this.color,
    this.icon,
    this.dot = false,
    this.maxWidth = 200,
  });

  final String label;
  final Color color;
  final IconData? icon;
  final bool dot;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
        decoration: BoxDecoration(
          color: color.withOpacity(0.13),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withOpacity(0.3)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (dot)
              Container(
                width: 7,
                height: 7,
                margin: const EdgeInsets.only(right: 6),
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
            if (icon != null) ...[
              Icon(icon, size: 13, color: color),
              const SizedBox(width: 4),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: MT.font,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Deadline and posted-time tiles. Only the facts the task actually has are
/// shown; the whole row is omitted if neither exists.
class _FactsRow extends StatelessWidget {
  const _FactsRow({required this.deadline, required this.posted});

  final String? deadline;
  final String? posted;

  @override
  Widget build(BuildContext context) {
    final tiles = <Widget>[
      if (deadline != null)
        _FactTile(
          icon: Icons.event_outlined,
          label: 'Deadline',
          value: deadline!,
        ),
      if (posted != null)
        _FactTile(
          icon: Icons.access_time_outlined,
          label: 'Posted',
          value: posted!,
        ),
    ];
    if (tiles.isEmpty) return const SizedBox.shrink();

    // IntrinsicHeight gives the stretched Row a finite height; without it the
    // Row sits in an unbounded-height scroll view and fails to lay out.
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < tiles.length; i++) ...[
            if (i > 0) const SizedBox(width: 12),
            Expanded(child: tiles[i]),
          ],
        ],
      ),
    );
  }
}

class _FactTile extends StatelessWidget {
  const _FactTile({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: MT.card,
        borderRadius: BorderRadius.circular(MT.radiusField),
        border: Border.all(color: MT.border),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: MT.champagne),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: MT.caption.copyWith(fontSize: 11.5),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: MT.label.copyWith(fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SurfaceCard extends StatelessWidget {
  const _SurfaceCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: MT.card,
        borderRadius: BorderRadius.circular(MT.radiusCard),
        border: Border.all(color: MT.border),
      ),
      child: child,
    );
  }
}

class _RowDivider extends StatelessWidget {
  const _RowDivider();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 12),
      child: Divider(height: 1, thickness: 1, color: MT.border),
    );
  }
}

class _SkillChip extends StatelessWidget {
  const _SkillChip(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 260),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: MT.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: MT.border),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: MT.label.copyWith(fontSize: 13),
        ),
      ),
    );
  }
}

class _AttachmentTile extends StatelessWidget {
  const _AttachmentTile({required this.fileName, required this.onTap});

  final String fileName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: MT.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(MT.radiusField),
          side: const BorderSide(color: MT.border),
        ),
        child: InkWell(
          customBorder: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(MT.radiusField),
          ),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: MT.champagne.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.attach_file_rounded,
                    size: 18,
                    color: MT.champagne,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    fileName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: MT.label.copyWith(fontSize: 13.5),
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(
                  Icons.open_in_new_rounded,
                  size: 16,
                  color: MT.textSecondary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NoticeBanner extends StatelessWidget {
  const _NoticeBanner({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: MT.card,
        borderRadius: BorderRadius.circular(MT.radiusField),
        border: Border.all(color: MT.border),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: MT.sage),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: MT.label.copyWith(color: MT.textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}

/// The task's action buttons. Owns only the "which action is running" flag so
/// a slow Firestore call shows a spinner, and a second tap cannot start the
/// same action twice. The handlers themselves live in [TaskDetailScreen] and
/// are unchanged.
class _TaskActions extends StatefulWidget {
  final bool isSeller;
  final Future<void> Function() onMessage;
  final Future<void> Function() onTakeOrder;

  const _TaskActions({
    required this.isSeller,
    required this.onMessage,
    required this.onTakeOrder,
  });

  @override
  State<_TaskActions> createState() => _TaskActionsState();
}

enum _Running { none, message, order }

class _TaskActionsState extends State<_TaskActions> {
  _Running _running = _Running.none;

  Future<void> _run(_Running which, Future<void> Function() action) async {
    if (_running != _Running.none) return;
    setState(() => _running = which);
    try {
      await action();
    } finally {
      // The screen may already be closed (e.g. after a successful order).
      if (mounted) setState(() => _running = _Running.none);
    }
  }

  @override
  Widget build(BuildContext context) {
    final idle = _running == _Running.none;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ArahPrimaryButton(
          label: widget.isSeller ? 'Message to Bid' : 'Contact Seller',
          icon: widget.isSeller
              ? Icons.chat_bubble_outline
              : Icons.person_search_outlined,
          loading: _running == _Running.message,
          onPressed:
              idle ? () => _run(_Running.message, widget.onMessage) : null,
        ),
        if (widget.isSeller) ...[
          const SizedBox(height: 12),
          ArahSecondaryButton(
            label: 'Take Order',
            icon: Icons.shopping_cart_checkout,
            loading: _running == _Running.order,
            onPressed:
                idle ? () => _run(_Running.order, widget.onTakeOrder) : null,
          ),
        ],
      ],
    );
  }
}
