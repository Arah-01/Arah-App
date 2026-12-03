import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../app/theme/midnight_teal.dart';
import '../../../app/widgets/brand/arah_motion.dart';
import '../../../app/widgets/brand/arah_ui.dart';

/// Presentation-only building blocks for the Chat screens (conversation list,
/// conversation, Arah Assistant). Nothing in here reads or writes data; the
/// screens pass in everything they show and every callback they trigger.
///
/// Midnight Teal rules used throughout:
///  * my messages   -> champagne bubble, deep-teal text
///  * their messages -> card bubble with a hairline border, light text
///  * unread / primary actions -> champagne

// ─────────────────────────────────────────────────────────────────────────
// Helpers
// ─────────────────────────────────────────────────────────────────────────

bool chatSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// "Today", "Yesterday", a weekday for the last week, then a short date.
String chatDayLabel(DateTime d, {DateTime? now}) {
  final n = now ?? DateTime.now();
  final today = DateTime(n.year, n.month, n.day);
  final day = DateTime(d.year, d.month, d.day);
  final diff = today.difference(day).inDays;
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Yesterday';
  if (diff > 1 && diff < 7) return DateFormat('EEEE').format(d);
  if (d.year == n.year) return DateFormat('d MMM').format(d);
  return DateFormat('d MMM y').format(d);
}

// ─────────────────────────────────────────────────────────────────────────
// Avatar
// ─────────────────────────────────────────────────────────────────────────

/// Round avatar: network photo when there is one, otherwise the initial on
/// an elevated teal disc.
class ChatAvatar extends StatelessWidget {
  final String name;
  final String? url;
  final double size;

  const ChatAvatar({
    super.key,
    required this.name,
    this.url,
    this.size = 44,
  });

  Widget _initial(double s) {
    final initial = name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();
    return Container(
      width: s,
      height: s,
      alignment: Alignment.center,
      color: MT.elevated,
      child: Text(
        initial,
        style: MT.title.copyWith(fontSize: s * 0.42, color: MT.champagne),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final inner = size - 3;
    final hasUrl = url != null && url!.isNotEmpty;
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        padding: const EdgeInsets.all(1.5),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: MT.border),
        ),
        child: ClipOval(
          child: hasUrl
              ? Image.network(
                  url!,
                  width: inner,
                  height: inner,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => _initial(inner),
                )
              : _initial(inner),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// Conversation: date chip, bubbles
// ─────────────────────────────────────────────────────────────────────────

class ChatDateChip extends StatelessWidget {
  final String label;
  const ChatDateChip({super.key, required this.label});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(0, 14, 0, 6),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            color: MT.card,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: MT.border),
          ),
          child: Text(
            label,
            style: MT.caption.copyWith(
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              color: MT.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

/// Bubble surface shared by text, file and assistant messages. [tail] marks
/// the last bubble of a run from one sender (its inner bottom corner is
/// squarer, like a speech tail).
class ChatBubbleShell extends StatelessWidget {
  final bool isMe;
  final bool tail;
  final EdgeInsets padding;
  final Widget child;
  final VoidCallback? onLongPress;

  const ChatBubbleShell({
    super.key,
    required this.isMe,
    required this.child,
    this.tail = true,
    this.padding = const EdgeInsets.fromLTRB(14, 9, 12, 7),
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final maxW = math.min(MediaQuery.sizeOf(context).width * 0.78, 520.0);
    const big = Radius.circular(18);
    const small = Radius.circular(6);
    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxW),
        child: GestureDetector(
          onLongPress: onLongPress,
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              color: isMe ? MT.champagne : MT.card,
              border: isMe ? null : Border.all(color: MT.border),
              borderRadius: BorderRadius.only(
                topLeft: big,
                topRight: big,
                bottomLeft: (!isMe && tail) ? small : big,
                bottomRight: (isMe && tail) ? small : big,
              ),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Sent (single check) vs read (double check, solid teal). Driven only by the
/// message's own `isRead`; nothing here fakes a "read" state.
class ChatReadTick extends StatelessWidget {
  final bool isRead;
  const ChatReadTick({super.key, required this.isRead});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: isRead ? 'Read' : 'Sent',
      child: ExcludeSemantics(
        child: Icon(
          isRead ? Icons.done_all_rounded : Icons.done_rounded,
          size: 15,
          color: isRead ? MT.elevated : MT.bg.withValues(alpha: 0.5),
        ),
      ),
    );
  }
}

class _BubbleMeta extends StatelessWidget {
  final DateTime timestamp;
  final bool isMe;
  final bool isEdited;
  final bool isRead;

  const _BubbleMeta({
    required this.timestamp,
    required this.isMe,
    required this.isEdited,
    required this.isRead,
  });

  @override
  Widget build(BuildContext context) {
    final c = isMe ? MT.bg.withValues(alpha: 0.62) : MT.textSecondary;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (isEdited) ...[
          Text(
            'edited',
            style: MT.caption.copyWith(
                fontSize: 10.5, fontStyle: FontStyle.italic, color: c),
          ),
          const SizedBox(width: 5),
        ],
        Text(
          DateFormat('HH:mm').format(timestamp),
          style: MT.caption.copyWith(fontSize: 10.5, color: c),
        ),
        if (isMe) ...[
          const SizedBox(width: 3),
          ChatReadTick(isRead: isRead),
        ],
      ],
    );
  }
}

class ChatTextBubble extends StatelessWidget {
  final String text;
  final DateTime timestamp;
  final bool isMe;
  final bool isEdited;
  final bool isRead;
  final bool tail;
  final VoidCallback? onLongPress;

  const ChatTextBubble({
    super.key,
    required this.text,
    required this.timestamp,
    required this.isMe,
    required this.isEdited,
    required this.isRead,
    this.tail = true,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    // The time sits on the last line, so that line gets blank room for it.
    final reserve = 50.0 + (isMe ? 20 : 0) + (isEdited ? 36 : 0);
    return ChatBubbleShell(
      isMe: isMe,
      tail: tail,
      onLongPress: onLongPress,
      child: Stack(
        children: [
          Text.rich(
            TextSpan(
              text: text,
              children: [
                WidgetSpan(child: SizedBox(width: reserve, height: 14)),
              ],
            ),
            style: MT.body.copyWith(
              fontSize: 15,
              height: 1.4,
              color: isMe ? MT.bg : MT.text,
            ),
          ),
          Positioned(
            right: 0,
            bottom: 0,
            child: _BubbleMeta(
              timestamp: timestamp,
              isMe: isMe,
              isEdited: isEdited,
              isRead: isRead,
            ),
          ),
        ],
      ),
    );
  }
}

/// Bubble around an attachment (image preview or file card) + time/tick.
class ChatFileBubble extends StatelessWidget {
  final Widget child;
  final DateTime timestamp;
  final bool isMe;
  final bool isRead;
  final bool tail;

  const ChatFileBubble({
    super.key,
    required this.child,
    required this.timestamp,
    required this.isMe,
    required this.isRead,
    this.tail = true,
  });

  @override
  Widget build(BuildContext context) {
    return ChatBubbleShell(
      isMe: isMe,
      tail: tail,
      padding: const EdgeInsets.all(6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          child,
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 5, 4, 2),
            child: _BubbleMeta(
              timestamp: timestamp,
              isMe: isMe,
              isEdited: false,
              isRead: isRead,
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// Conversation: task strip, upload banner, blocked panel, input
// ─────────────────────────────────────────────────────────────────────────

/// Slim "what are we talking about" strip under the header.
class ChatTaskStrip extends StatelessWidget {
  final String title;
  final String price;
  final Widget? trailing;

  const ChatTaskStrip({
    super.key,
    required this.title,
    required this.price,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
      decoration: const BoxDecoration(
        color: MT.card,
        border: Border(bottom: BorderSide(color: MT.border)),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: MT.elevated,
              borderRadius: BorderRadius.circular(11),
            ),
            child: const Icon(Icons.assignment_outlined,
                size: 18, color: MT.sage),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title.trim().isEmpty ? 'Task' : title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: MT.label.copyWith(fontSize: 13.5),
                ),
                if (price.trim().isNotEmpty)
                  Text(
                    price,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: MT.caption.copyWith(
                      color: MT.champagne,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 10),
            trailing!,
          ],
        ],
      ),
    );
  }
}

/// Buyer-only "Assign to Seller" pill.
class ChatAssignButton extends StatelessWidget {
  final bool loading;
  final VoidCallback? onPressed;

  const ChatAssignButton({
    super.key,
    required this.loading,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: onPressed != null,
      label: 'Assign to seller',
      excludeSemantics: true,
      child: Material(
        color: onPressed == null
            ? MT.champagne.withValues(alpha: 0.5)
            : MT.champagne,
        shape: const StadiumBorder(),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onPressed,
          child: SizedBox(
            height: 36,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Center(
                widthFactor: 1,
                child: loading
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: MT.bg),
                      )
                    : Text(
                        'Assign to Seller',
                        maxLines: 1,
                        style: MT.label.copyWith(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: MT.bg,
                        ),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class ChatAssignedChip extends StatelessWidget {
  const ChatAssignedChip({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: MT.sage.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: MT.sage.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.check_circle_rounded, size: 15, color: MT.sage),
          const SizedBox(width: 5),
          Text(
            'Assigned',
            style: MT.caption.copyWith(
              fontSize: 12,
              color: MT.sage,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class ChatUploadBanner extends StatelessWidget {
  final String name;

  /// 0..1, or 0 while the size is still unknown (indeterminate bar).
  final double progress;

  const ChatUploadBanner({
    super.key,
    required this.name,
    required this.progress,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      decoration: BoxDecoration(
        color: MT.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: MT.border),
      ),
      child: Row(
        children: [
          const Icon(Icons.upload_file_rounded, size: 22, color: MT.champagne),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Sending $name',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: MT.caption.copyWith(color: MT.text),
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    minHeight: 4,
                    color: MT.champagne,
                    backgroundColor: MT.elevated,
                    value: progress > 0 ? progress : null,
                  ),
                ),
              ],
            ),
          ),
          if (progress > 0) ...[
            const SizedBox(width: 12),
            Text(
              '${(progress * 100).toStringAsFixed(0)}%',
              style: MT.caption.copyWith(color: MT.textSecondary),
            ),
          ],
        ],
      ),
    );
  }
}

/// Replaces the input when either side has blocked the other.
class ChatBlockedPanel extends StatelessWidget {
  final bool iBlockedThem;
  final String otherName;
  final VoidCallback onUnblock;

  const ChatBlockedPanel({
    super.key,
    required this.iBlockedThem,
    required this.otherName,
    required this.onUnblock,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(16, 14, 10, 14),
        decoration: BoxDecoration(
          color: MT.errorBg,
          border: Border(
            top: BorderSide(color: MT.error.withValues(alpha: 0.35)),
          ),
        ),
        child: Row(
          children: [
            const Icon(Icons.block_rounded, size: 22, color: MT.error),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    iBlockedThem
                        ? 'You blocked $otherName'
                        : 'Messaging unavailable',
                    style: MT.label.copyWith(color: MT.error),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    iBlockedThem
                        ? "You can't send or receive new messages here. Unblock to continue the conversation."
                        : "You can't send messages to this user.",
                    style: MT.caption.copyWith(height: 1.35),
                  ),
                ],
              ),
            ),
            if (iBlockedThem)
              TextButton(onPressed: onUnblock, child: const Text('Unblock')),
          ],
        ),
      ),
    );
  }
}

/// Message composer: rounded field, optional attach button, send button that
/// lights up champagne once there is text.
class ChatInputBar extends StatelessWidget {
  final TextEditingController controller;
  final VoidCallback onSend;
  final String hint;

  /// Null hides the attach button (the Arah Assistant has no attachments).
  final VoidCallback? onAttach;
  final bool attachEnabled;

  /// False = single line that sends on the keyboard's action key.
  final bool multiline;

  const ChatInputBar({
    super.key,
    required this.controller,
    required this.onSend,
    this.hint = 'Message',
    this.onAttach,
    this.attachEnabled = true,
    this.multiline = true,
  });

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: MT.bg,
        border: Border(top: BorderSide(color: MT.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: MT.card,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: MT.border),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: TextField(
                          controller: controller,
                          maxLines: multiline ? 6 : 1,
                          minLines: 1,
                          cursorColor: MT.champagne,
                          textCapitalization: TextCapitalization.sentences,
                          textInputAction: multiline
                              ? TextInputAction.newline
                              : TextInputAction.send,
                          style: MT.body.copyWith(fontSize: 15, color: MT.text),
                          decoration: InputDecoration(
                            hintText: hint,
                            hintStyle:
                                MT.body.copyWith(fontSize: 15, height: 1.3),
                            filled: false,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            disabledBorder: InputBorder.none,
                            contentPadding: EdgeInsets.fromLTRB(
                                18, 13, onAttach == null ? 18 : 4, 13),
                          ),
                          onSubmitted: (_) => onSend(),
                        ),
                      ),
                      if (onAttach != null)
                        IconButton(
                          tooltip: 'Attach a file',
                          icon: const Icon(Icons.attach_file_rounded, size: 22),
                          color: MT.textSecondary,
                          disabledColor:
                              MT.textSecondary.withValues(alpha: 0.4),
                          onPressed: attachEnabled ? onAttach : null,
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: controller,
                builder: (context, value, _) {
                  final ready = value.text.trim().isNotEmpty;
                  return Semantics(
                    button: true,
                    label: 'Send message',
                    excludeSemantics: true,
                    child: AnimatedContainer(
                      duration: arahDuration(context, 160),
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: ready ? MT.champagne : MT.elevated,
                        shape: BoxShape.circle,
                      ),
                      child: Material(
                        type: MaterialType.transparency,
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: onSend,
                          child: Icon(
                            Icons.arrow_upward_rounded,
                            size: 24,
                            color: ready ? MT.bg : MT.sage,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Row used inside the attachment / message-action bottom sheets.
class ChatSheetTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;

  const ChatSheetTile({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final fade = enabled ? 1.0 : 0.45;
    return ListTile(
      enabled: enabled,
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
      leading: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: MT.elevated,
          borderRadius: BorderRadius.circular(13),
        ),
        child: Icon(icon,
            size: 21, color: MT.champagne.withValues(alpha: fade)),
      ),
      title: Text(
        title,
        style: MT.label
            .copyWith(fontSize: 15, color: MT.text.withValues(alpha: fade)),
      ),
      subtitle: subtitle == null
          ? null
          : Text(subtitle!,
              style: MT.caption.copyWith(
                  color: MT.textSecondary.withValues(alpha: fade))),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// Loading skeletons
// ─────────────────────────────────────────────────────────────────────────

class _Pulse extends StatefulWidget {
  final Widget child;
  final String label;
  const _Pulse({required this.child, required this.label});

  @override
  State<_Pulse> createState() => _PulseState();
}

class _PulseState extends State<_Pulse> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1100));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (arahReduceMotion(context)) {
      _c.stop();
      _c.value = 0.5;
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
      label: widget.label,
      child: ExcludeSemantics(
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, child) =>
              Opacity(opacity: 0.45 + 0.45 * _c.value, child: child),
          child: widget.child,
        ),
      ),
    );
  }
}

Widget _skelBox({double? w, required double h, double r = 6}) => Container(
      width: w,
      height: h,
      decoration: BoxDecoration(
        color: MT.card,
        borderRadius: BorderRadius.circular(r),
      ),
    );

/// Placeholder bubbles while a conversation loads.
class ChatMessagesSkeleton extends StatelessWidget {
  const ChatMessagesSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    Widget row(bool mine, double factor, double h) => Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Align(
            alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: factor,
              child: _skelBox(h: h, r: 18),
            ),
          ),
        );
    return _Pulse(
      label: 'Loading messages',
      child: ListView(
        reverse: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
        children: [
          row(true, 0.42, 44),
          row(false, 0.6, 62),
          row(true, 0.5, 44),
          row(false, 0.34, 44),
          row(false, 0.55, 62),
          row(true, 0.38, 44),
        ],
      ),
    );
  }
}

/// Placeholder rows while the conversation list loads.
class ChatListSkeleton extends StatelessWidget {
  const ChatListSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return _Pulse(
      label: 'Loading conversations',
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          for (var i = 0; i < 6; i++)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: const BoxDecoration(
                        color: MT.card, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _skelBox(w: 120, h: 13),
                        const SizedBox(height: 9),
                        FractionallySizedBox(
                          widthFactor: 0.8,
                          child: _skelBox(h: 11),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// Conversation list
// ─────────────────────────────────────────────────────────────────────────

class ChatListHeader extends StatelessWidget {
  /// Null while loading (no number is better than a wrong one).
  final int? unreadTotal;
  const ChatListHeader({super.key, this.unreadTotal});

  @override
  Widget build(BuildContext context) {
    final hasUnread = (unreadTotal ?? 0) > 0;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text('Messages', style: MT.display.copyWith(fontSize: 28)),
          ),
          const SizedBox(height: 2),
          Text(
            hasUnread
                ? (unreadTotal == 1 ? '1 unread' : '$unreadTotal unread')
                : 'Your conversations',
            style: MT.caption.copyWith(
              fontSize: 13,
              color: hasUnread ? MT.champagne : MT.textSecondary,
              fontWeight: hasUnread ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }
}

class ChatAssistantTile extends StatelessWidget {
  final VoidCallback onTap;
  const ChatAssistantTile({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
      child: ArahPressable(
        onTap: onTap,
        color: MT.card,
        side: BorderSide(color: MT.champagne.withValues(alpha: 0.28)),
        borderRadius: BorderRadius.circular(MT.radiusCard),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: MT.champagne.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.auto_awesome_rounded,
                    size: 22, color: MT.champagne),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Arah Assistant',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: MT.label.copyWith(fontSize: 15)),
                    const SizedBox(height: 2),
                    Text(
                      'Ask me anything! I can assist with Arah App...',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: MT.caption.copyWith(fontSize: 12.5),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(
                        color: MT.sage, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 5),
                  Text('Active',
                      style: MT.caption.copyWith(
                          fontSize: 12,
                          color: MT.sage,
                          fontWeight: FontWeight.w600)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ChatListTile extends StatelessWidget {
  final String name;
  final String photoUrl;
  final String preview;
  final String time;
  final int unread;

  /// Visual only: shows a placeholder bar while the other user's name loads.
  final bool loadingName;
  final VoidCallback onTap;

  const ChatListTile({
    super.key,
    required this.name,
    required this.photoUrl,
    required this.preview,
    required this.time,
    required this.unread,
    required this.onTap,
    this.loadingName = false,
  });

  @override
  Widget build(BuildContext context) {
    final hasUnread = unread > 0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ArahPressable(
          onTap: onTap,
          borderRadius: BorderRadius.zero,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: Row(
              children: [
                ChatAvatar(name: name, url: photoUrl, size: 54),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: loadingName
                                ? Align(
                                    alignment: Alignment.centerLeft,
                                    child: _skelBox(w: 110, h: 13),
                                  )
                                : Text(
                                    name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: MT.label.copyWith(
                                      fontSize: 15.5,
                                      fontWeight: hasUnread
                                          ? FontWeight.w700
                                          : FontWeight.w600,
                                    ),
                                  ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            time,
                            style: MT.caption.copyWith(
                              fontSize: 12,
                              color:
                                  hasUnread ? MT.champagne : MT.textSecondary,
                              fontWeight:
                                  hasUnread ? FontWeight.w600 : FontWeight.w400,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              preview.isNotEmpty ? preview : 'No messages yet',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: MT.caption.copyWith(
                                fontSize: 13,
                                color: hasUnread ? MT.text : MT.textSecondary,
                                fontWeight: hasUnread
                                    ? FontWeight.w500
                                    : FontWeight.w400,
                              ),
                            ),
                          ),
                          if (hasUnread) ...[
                            const SizedBox(width: 10),
                            Semantics(
                              label: '$unread unread',
                              excludeSemantics: true,
                              child: Container(
                                constraints: const BoxConstraints(
                                    minWidth: 22, minHeight: 22),
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 7),
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: MT.champagne,
                                  borderRadius: BorderRadius.circular(11),
                                ),
                                child: Text(
                                  unread > 99 ? '99+' : '$unread',
                                  style: MT.caption.copyWith(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: MT.bg,
                                    height: 1.1,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const Padding(
          padding: EdgeInsets.only(left: 88, right: 20),
          child: Divider(height: 1, thickness: 1, color: MT.border),
        ),
      ],
    );
  }
}

/// Centered state used for the list / conversation empty and error cases.
class ChatStateView extends StatelessWidget {
  final Widget icon;
  final String title;
  final String message;
  const ChatStateView({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        child: ArahStateView(icon: icon, title: title, message: message),
      ),
    );
  }
}

/// Same as [ChatStateView] but for use inside a scrolling list (no Center).
class ChatStateViewInline extends StatelessWidget {
  final Widget icon;
  final String title;
  final String message;
  const ChatStateViewInline({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
  });

  @override
  Widget build(BuildContext context) =>
      ArahStateView(icon: icon, title: title, message: message);
}
