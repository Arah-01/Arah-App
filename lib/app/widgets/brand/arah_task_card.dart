import 'package:flutter/material.dart';
import '../../../models/task_model.dart';
import '../../theme/midnight_teal.dart';
import 'arah_motion.dart';

/// One open task, as an open row on the page (no container, a hairline
/// divider) so a long feed stays calm and easy to scan.
///
/// Everything shown comes from [TaskModel]; nothing is invented. Fields that
/// are empty (tags, deadline, buyer name) simply don't render.
class ArahTaskCard extends StatelessWidget {
  final TaskModel task;
  final VoidCallback onTap;

  /// True when the signed-in user posted this task. Shows a "Yours" marker
  /// and, when sellers have applied, who they are (this is the information
  /// the previous Buyer Home already surfaced for own tasks).
  final bool isOwn;

  /// Seller feed variant. Adds what sellers need to decide: the description
  /// (2 lines), every tag, an "Anonymous" fallback for a missing buyer name
  /// and the "Order Takers" box (who has already taken the order).
  final bool sellerView;

  /// Optional action row under the content (Seller Home puts "Message to
  /// Bid" here). It handles its own taps; tapping elsewhere on the card
  /// still calls [onTap].
  final Widget? footer;

  const ArahTaskCard({
    super.key,
    required this.task,
    required this.onTap,
    this.isOwn = false,
    this.sellerView = false,
    this.footer,
  });

  static const _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  /// Stored `postedTime` wins (it is what the backend writes); otherwise the
  /// age is derived from `createdAt`.
  static String postedLabel(TaskModel t, {DateTime? now}) {
    if (t.postedTime.trim().isNotEmpty) return t.postedTime.trim();
    final diff = (now ?? DateTime.now()).difference(t.createdAt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${t.createdAt.day} ${_months[t.createdAt.month - 1]}';
  }

  /// Returns the label, whether it is already past, and whether it is due
  /// today or tomorrow. Uses only the stored deadline; it says nothing about
  /// whether the task can still be taken.
  static ({String label, bool passed, bool soon}) deadlineLabel(DateTime d,
      {DateTime? now}) {
    final n = now ?? DateTime.now();
    final days = DateTime(d.year, d.month, d.day)
        .difference(DateTime(n.year, n.month, n.day))
        .inDays;
    if (days < 0) return (label: 'Deadline passed', passed: true, soon: false);
    if (days == 0) return (label: 'Due today', passed: false, soon: true);
    if (days == 1) return (label: 'Due tomorrow', passed: false, soon: true);
    return (
      label: 'Due ${d.day} ${_months[d.month - 1]}',
      passed: false,
      soon: false
    );
  }

  @override
  Widget build(BuildContext context) {
    final deadline =
        task.deadline == null ? null : deadlineLabel(task.deadline!);
    final topic =
        task.subCategory.trim().isNotEmpty ? task.subCategory : task.category;
    final tags = <String>[
      if (task.isBeginnerFriendly) 'Beginner friendly',
      ...task.tags.where((t) => t.trim().isNotEmpty),
    ].take(sellerView ? 99 : 3).toList();

    // The footer sits OUTSIDE the pressable area: ArahPressable merges its
    // children's semantics, which would hide a button placed inside it.
    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: MT.border)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ArahPressable(
            onTap: onTap,
            borderRadius: BorderRadius.circular(MT.radiusField),
            child: Padding(
              padding: EdgeInsets.fromLTRB(4, 18, 4, footer == null ? 18 : 0),
              child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            topic,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: MT.caption.copyWith(
                              color: MT.sage,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        if (isOwn) ...[
                          const SizedBox(width: 8),
                          const _YoursMark(),
                        ],
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      task.title.trim().isEmpty ? 'Untitled task' : task.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: MT.title.copyWith(fontSize: 16.5, height: 1.3),
                    ),
                    if (sellerView && task.description.trim().isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        task.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: MT.caption.copyWith(fontSize: 13, height: 1.45),
                      ),
                    ],
                    if (tags.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [for (final t in tags) _TagPill(t)],
                      ),
                    ],
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 16,
                      runSpacing: 4,
                      children: [
                        _Meta(
                            icon: Icons.schedule_rounded,
                            text: postedLabel(task)),
                        if (deadline != null &&
                            !deadline.passed &&
                            !deadline.soon)
                          _Meta(
                              icon: Icons.event_outlined,
                              text: deadline.label),
                        if (task.buyerName.trim().isNotEmpty && !isOwn)
                          _Meta(
                              icon: Icons.person_outline_rounded,
                              text: task.buyerName)
                        else if (sellerView && !isOwn)
                          const _Meta(
                              icon: Icons.person_outline_rounded,
                              text: 'Anonymous'),
                      ],
                    ),
                    if (deadline != null &&
                        (deadline.passed || deadline.soon)) ...[
                      const SizedBox(height: 10),
                      _DeadlineMark(
                          text: deadline.label, passed: deadline.passed),
                    ],
                    if (isOwn && task.orderTakerNames.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      _Applicants(names: task.orderTakerNames),
                    ],
                    if (sellerView &&
                        !isOwn &&
                        task.orderTakerNames.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      _OrderTakers(names: task.orderTakerNames),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 14),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 112),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(
                        task.price,
                        maxLines: 1,
                        style: MT.title.copyWith(
                            fontSize: 18, color: MT.champagne),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      task.budgetType,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.end,
                      style: MT.caption.copyWith(fontSize: 11.5),
                    ),
                  ],
                ),
              ),
            ],
              ),
            ),
          ),
          if (footer != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 14, 4, 18),
              child: footer,
            ),
        ],
      ),
    );
  }
}

class _YoursMark extends StatelessWidget {
  const _YoursMark();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: MT.sage.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        'Yours',
        style: MT.caption.copyWith(
          fontSize: 11,
          color: MT.text,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _TagPill extends StatelessWidget {
  final String text;
  const _TagPill(this.text);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: MT.border),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: MT.caption.copyWith(fontSize: 11.5, color: MT.sage),
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  final IconData icon;
  final String text;
const _Meta({required this.icon, required this.text});
  @override
  Widget build(BuildContext context) {
const c = MT.textSecondary;    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: c),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: MT.caption.copyWith(color: c),
          ),
        ),
      ],
    );
  }
}

class _Applicants extends StatelessWidget {
  final List<String> names;
  const _Applicants({required this.names});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.people_outline_rounded, size: 16, color: MT.sage),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            'Applied: ${names.join(', ')}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: MT.caption.copyWith(color: MT.text),
          ),
        ),
      ],
    );
  }
}

/// Deadline that needs attention: due today / tomorrow (champagne) or already
/// past (error). Later deadlines stay as a quiet meta line.
class _DeadlineMark extends StatelessWidget {
  final String text;
  final bool passed;
  const _DeadlineMark({required this.text, required this.passed});

  @override
  Widget build(BuildContext context) {
    final c = passed ? MT.error : MT.champagne;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
              passed ? Icons.error_outline_rounded : Icons.schedule_rounded,
              size: 14,
              color: c),
          const SizedBox(width: 6),
          Text(
            text,
            style: MT.caption
                .copyWith(color: c, fontWeight: FontWeight.w600, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

/// Seller feed: who has already taken this order.
class _OrderTakers extends StatelessWidget {
  final List<String> names;
  const _OrderTakers({required this.names});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: MT.sage.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: MT.sage.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.people_alt_outlined, size: 16, color: MT.sage),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Order Takers',
                    style: MT.caption.copyWith(
                        color: MT.sage, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(names.join(', '),
                    style: MT.caption.copyWith(color: MT.text, fontSize: 13)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
