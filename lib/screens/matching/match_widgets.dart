import 'package:flutter/material.dart';

import '../../app/theme/midnight_teal.dart';
import '../../models/match_result_model.dart';

/// Presentation-only building blocks for the Smart Matches screen.
/// They render only fields that already exist on [MatchResult].

/// Which result types the list is currently showing (client-side only).
enum MatchFilter { all, task, user }

/// Summary banner shown above the results.
class MatchSummaryBanner extends StatelessWidget {
  const MatchSummaryBanner({
    super.key,
    required this.count,
    required this.isSeller,
  });

  final int count;
  final bool isSeller;

  @override
  Widget build(BuildContext context) {
    final noun = count == 1 ? 'match' : 'matches';
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(MT.radiusCard),
        border: Border.all(color: MT.champagne.withOpacity(0.28)),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: const [MT.elevated, MT.card],
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: MT.champagne.withOpacity(0.14),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: MT.champagne.withOpacity(0.3)),
            ),
            child: const Icon(
              Icons.auto_awesome,
              color: MT.champagne,
              size: 22,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$count $noun for you',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: MT.title.copyWith(fontSize: 16),
                ),
                const SizedBox(height: 2),
                Text(
                  isSeller
                      ? 'Best-fit results, strongest first.'
                      : 'Your best-fit results, strongest first.',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: MT.caption,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Horizontal filter chips (All / Tasks / People) with counts.
class MatchFilterBar extends StatelessWidget {
  const MatchFilterBar({
    super.key,
    required this.selected,
    required this.total,
    required this.taskCount,
    required this.userCount,
    required this.onChanged,
  });

  final MatchFilter selected;
  final int total;
  final int taskCount;
  final int userCount;
  final ValueChanged<MatchFilter> onChanged;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _chip('All', total, MatchFilter.all),
          const SizedBox(width: 8),
          _chip('Tasks', taskCount, MatchFilter.task),
          const SizedBox(width: 8),
          _chip('People', userCount, MatchFilter.user),
        ],
      ),
    );
  }

  Widget _chip(String label, int count, MatchFilter value) {
    final isSelected = selected == value;
    return Semantics(
      button: true,
      selected: isSelected,
      label: '$label, $count',
      excludeSemantics: true,
      child: Material(
        color: isSelected ? MT.champagne : MT.card,
        shape: StadiumBorder(
          side: BorderSide(
            color: isSelected ? MT.champagne : MT.border,
          ),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: () => onChanged(value),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
            child: Text(
              '$label  $count',
              style: TextStyle(
                fontFamily: MT.font,
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: isSelected ? MT.bg : MT.text,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One match result. Shows the type, title, description and, only when the
/// backend supplied one, the match strength.
class MatchCard extends StatelessWidget {
  const MatchCard({super.key, required this.match});

  final MatchResult match;

  @override
  Widget build(BuildContext context) {
    final isTask = match.type == MatchResultType.task;
    final accent = isTask ? MT.champagne : MT.sage;
    final typeLabel = isTask ? 'Task' : 'Person';
    final title = match.title.isNotEmpty ? match.title : 'Untitled';
    final score = match.score;
    final percent = score == null ? null : (score * 100).clamp(0, 100).round();

    return Semantics(
      container: true,
      label: '$typeLabel match. $title. '
          '${match.subtitle}. '
          '${percent != null ? 'Match strength $percent percent.' : ''}',
      excludeSemantics: true,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: MT.card,
          borderRadius: BorderRadius.circular(MT.radiusCard),
          border: Border.all(color: MT.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: accent.withOpacity(0.14),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: accent.withOpacity(0.28)),
                  ),
                  child: Icon(
                    isTask
                        ? Icons.assignment_outlined
                        : Icons.person_outline_rounded,
                    color: accent,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: accent.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          typeLabel,
                          maxLines: 1,
                          style: TextStyle(
                            fontFamily: MT.font,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.3,
                            color: accent,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: MT.title.copyWith(fontSize: 15.5),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (match.subtitle.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                match.subtitle,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: MT.caption.copyWith(fontSize: 13.5, height: 1.5),
              ),
            ],
            if (percent != null) ...[
              const SizedBox(height: 14),
              _StrengthBar(percent: percent, fraction: percent / 100),
            ],
          ],
        ),
      ),
    );
  }
}

class _StrengthBar extends StatelessWidget {
  const _StrengthBar({required this.percent, required this.fraction});

  final int percent;
  final double fraction;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Match strength',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: MT.font,
                  fontSize: 11.5,
                  color: MT.textSecondary,
                ),
              ),
            ),
            Text(
              '$percent%',
              style: const TextStyle(
                fontFamily: MT.font,
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: MT.champagne,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: fraction,
            minHeight: 6,
            backgroundColor: MT.elevated,
            valueColor: const AlwaysStoppedAnimation<Color>(MT.champagne),
          ),
        ),
      ],
    );
  }
}

/// Pulsing placeholder cards for the loading state.
class MatchesSkeleton extends StatefulWidget {
  const MatchesSkeleton({super.key});

  @override
  State<MatchesSkeleton> createState() => _MatchesSkeletonState();
}

class _MatchesSkeletonState extends State<MatchesSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _bar(double? width, double height) => Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: MT.elevated,
          borderRadius: BorderRadius.circular(6),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Loading matches',
      child: ExcludeSemantics(
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            for (var i = 0; i < 4; i++)
              FadeTransition(
                opacity: Tween<double>(begin: 0.45, end: 1).animate(
                  CurvedAnimation(
                    parent: _controller,
                    curve: Curves.easeInOut,
                  ),
                ),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(16),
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
                          Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              color: MT.elevated,
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _bar(54, 10),
                                const SizedBox(height: 10),
                                _bar(double.infinity, 14),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      _bar(double.infinity, 11),
                      const SizedBox(height: 8),
                      _bar(180, 11),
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

/// Shared layout for the empty and error states. Always scrollable so
/// pull-to-refresh keeps working.
class MatchStateView extends StatelessWidget {
  const MatchStateView({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.accent = MT.champagne,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color accent;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final minHeight =
            constraints.maxHeight - 48 < 0 ? 0.0 : constraints.maxHeight - 48;
        return SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: minHeight),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 360),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 112,
                      height: 112,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: accent.withOpacity(0.06),
                        border: Border.all(color: accent.withOpacity(0.18)),
                      ),
                      alignment: Alignment.center,
                      child: Container(
                        width: 76,
                        height: 76,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: MT.card,
                          border: Border.all(color: accent.withOpacity(0.4)),
                        ),
                        child: Icon(icon, size: 34, color: accent),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text(title, textAlign: TextAlign.center, style: MT.title),
                    const SizedBox(height: 8),
                    Text(
                      subtitle,
                      textAlign: TextAlign.center,
                      style: MT.body.copyWith(fontSize: 14),
                    ),
                    if (actionLabel != null && onAction != null) ...[
                      const SizedBox(height: 24),
                      OutlinedButton.icon(
                        onPressed: onAction,
                        icon: const Icon(Icons.refresh_rounded, size: 18),
                        label: Text(actionLabel!),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: MT.champagne,
                          side: BorderSide(
                            color: MT.champagne.withOpacity(0.6),
                          ),
                          minimumSize: const Size(140, 46),
                          padding: const EdgeInsets.symmetric(horizontal: 22),
                          shape: RoundedRectangleBorder(
                            borderRadius:
                                BorderRadius.circular(MT.radiusButton),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
