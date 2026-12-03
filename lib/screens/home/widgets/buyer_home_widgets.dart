import 'dart:io';

import 'package:flutter/material.dart';

import '../../../app/brand/arah_logo.dart';
import '../../../app/theme/midnight_teal.dart';
import '../../../app/widgets/brand/arah_motion.dart';
import '../../../app/widgets/brand/arah_ui.dart';
import '../../../app/widgets/smart_match_icon.dart';
import '../../../data/categories.dart';
import '../../../models/user_model.dart';
import '../../../provider/user_search_controller.dart';

/// Horizontal page padding. 20 on phones; on tablets/landscape the content
/// column is capped at ~720 and centred.
double buyerHPad(BuildContext context) {
  final w = MediaQuery.sizeOf(context).width;
  return w > 760 ? (w - 720) / 2 : 20;
}

String buyerGreeting([DateTime? now]) {
  final h = (now ?? DateTime.now()).hour;
  if (h < 12) return 'Good morning';
  if (h < 18) return 'Good afternoon';
  return 'Good evening';
}

// ─────────────────────────────────────────────────────────────────────────
// Header
// ─────────────────────────────────────────────────────────────────────────

class BuyerHomeHeader extends StatelessWidget {
  final String firstName;
  final Widget avatar;
  final int unreadCount;
  final VoidCallback onSmartMatches;
  final VoidCallback onNotifications;

  /// Only passed for users whose role is "Both".
  final Widget? modeToggle;

  const BuyerHomeHeader({
    super.key,
    required this.firstName,
    required this.avatar,
    required this.unreadCount,
    required this.onSmartMatches,
    required this.onNotifications,
    this.modeToggle,
  });

  @override
  Widget build(BuildContext context) {
    final hPad = buyerHPad(context);
    final hasName = firstName.isNotEmpty;
    return Padding(
      padding: EdgeInsets.fromLTRB(hPad, 12, hPad - 10, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              avatar,
              const SizedBox(width: 12),
              Expanded(
                child: hasName
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            buyerGreeting(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: MT.caption.copyWith(fontSize: 13),
                          ),
                          Text(
                            firstName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: MT.title.copyWith(fontSize: 17),
                          ),
                        ],
                      )
                    : Text(
                        'Welcome back',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: MT.title.copyWith(fontSize: 17),
                      ),
              ),
              IconButton(
                tooltip: 'Smart Matches',
                onPressed: onSmartMatches,
                icon: const SmartMatchIcon(
                  size: 24,
                  color: MT.text,
                  badgeColor: MT.champagne,
                  badgeIconColor: MT.bg,
                ),
              ),
              IconButton(
                tooltip: unreadCount > 0
                    ? 'Notifications, $unreadCount unread'
                    : 'Notifications',
                onPressed: onNotifications,
                icon: Badge(
                  isLabelVisible: unreadCount > 0,
                  label: Text(unreadCount > 9 ? '9+' : '$unreadCount'),
                  backgroundColor: MT.champagne,
                  textColor: MT.bg,
                  child: const Icon(Icons.notifications_none_rounded,
                      size: 26, color: MT.text),
                ),
              ),
            ],
          ),
          if (modeToggle != null) ...[
            const SizedBox(height: 14),
            modeToggle!,
          ],
          const SizedBox(height: 22),
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: Semantics(
              header: true,
              child: Text(
                'What needs doing today?',
                style: MT.display.copyWith(fontSize: 30),
              ),
            ),
          ),
          const SizedBox(height: 18),
        ],
      ),
    );
  }
}

/// Profile photo: local file first (what the app already prefers), then the
/// uploaded photo URL, then the initial, then the ARAH symbol.
class BuyerAvatar extends StatelessWidget {
  final File? file;
  final String? url;
  final String name;
  final VoidCallback? onTap;
  final double size;

  const BuyerAvatar({
    super.key,
    required this.file,
    required this.url,
    required this.name,
    this.onTap,
    this.size = 44,
  });

  Widget _fallback() {
    final initial = name.trim().isEmpty ? '' : name.trim()[0].toUpperCase();
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      color: MT.elevated,
      child: initial.isEmpty
          ? ArahSymbol(size: size * 0.55)
          : Text(initial,
              style: MT.title.copyWith(fontSize: size * 0.42, color: MT.text)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Widget content;
    if (file != null) {
      content = Image.file(file!,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _fallback());
    } else if (url != null && url!.isNotEmpty) {
      content = Image.network(url!,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _fallback());
    } else {
      content = _fallback();
    }
    return Semantics(
      button: onTap != null,
      label: 'Your profile',
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        shape: const CircleBorder(side: BorderSide(color: MT.border, width: 1.5)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(width: size, height: size, child: content),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// Search
// ─────────────────────────────────────────────────────────────────────────

/// Fixed-height box for SliverPersistentHeader(pinned: true).
class PinnedBox extends SliverPersistentHeaderDelegate {
  final double extent;
  final Widget child;
  const PinnedBox({required this.extent, required this.child});

  @override
  double get minExtent => extent;
  @override
  double get maxExtent => extent;

  @override
  Widget build(
          BuildContext context, double shrinkOffset, bool overlapsContent) =>
      ColoredBox(color: MT.bg, child: child);

  @override
  bool shouldRebuild(PinnedBox old) =>
      old.extent != extent || old.child != child;
}

class BuyerSearchBar extends StatelessWidget {
  final TextEditingController controller;
  final double height;
  final int filterCount;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;
  final VoidCallback onFilter;

  const BuyerSearchBar({
    super.key,
    required this.controller,
    required this.height,
    required this.filterCount,
    required this.onChanged,
    required this.onClear,
    required this.onFilter,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: SizedBox(
            height: height,
            child: ValueListenableBuilder<TextEditingValue>(
              valueListenable: controller,
              builder: (context, value, _) => TextField(
                controller: controller,
                onChanged: onChanged,
                textInputAction: TextInputAction.search,
                textAlignVertical: TextAlignVertical.center,
                cursorColor: MT.champagne,
                style: const TextStyle(
                    fontFamily: MT.font, fontSize: 15, color: MT.text),
                decoration: InputDecoration(
                  hintText: 'Search tasks or people',
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                  prefixIcon: const Icon(Icons.search_rounded, size: 22),
                  suffixIcon: value.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          icon: const Icon(Icons.close_rounded, size: 20),
                          onPressed: onClear,
                        ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Semantics(
          button: true,
          label: filterCount > 0 ? 'Filters, $filterCount active' : 'Filters',
          excludeSemantics: true,
          child: Material(
            color: filterCount > 0 ? MT.elevated : MT.card,
            animationDuration: arahDuration(context, 160),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(MT.radiusField),
              side: BorderSide(
                color: filterCount > 0
                    ? MT.sage.withValues(alpha: 0.55)
                    : MT.border,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onFilter,
              child: SizedBox(
                width: height,
                height: height,
                child: Center(
                  child: Badge(
                    isLabelVisible: filterCount > 0,
                    label: Text('$filterCount'),
                    backgroundColor: MT.champagne,
                    textColor: MT.bg,
                    child: const Icon(Icons.tune_rounded,
                        size: 22, color: MT.text),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// People matching the search text. Logic lives in [UserSearchController];
/// this only draws its states (searching / error / empty / results).
class BuyerPeopleResults extends StatelessWidget {
  final UserSearchController controller;
  final void Function(UserModel user) onUserTap;

  const BuyerPeopleResults({
    super.key,
    required this.controller,
    required this.onUserTap,
  });

  @override
  Widget build(BuildContext context) {
    final hPad = buyerHPad(context);
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        Widget? panel;
        if (controller.isActive) {
          final Widget body;
          if (controller.error != null) {
            body = _note(Icons.error_outline_rounded, controller.error!,
                MT.error);
          } else if (controller.isSearching && controller.users.isEmpty) {
            body = const Padding(
              padding: EdgeInsets.symmetric(vertical: 18),
              child: Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            );
          } else if (controller.hasNoResults) {
            body = _note(Icons.person_search_outlined,
                'No people found for "${controller.query}"', MT.textSecondary);
          } else {
            body = Column(
              children: [
                for (final u in controller.users.take(6))
                  _PersonRow(user: u, onTap: () => onUserTap(u)),
              ],
            );
          }
          panel = Padding(
            padding: EdgeInsets.fromLTRB(hPad, 0, hPad, 12),
            child: Container(
              decoration: BoxDecoration(
                color: MT.card,
                borderRadius: BorderRadius.circular(MT.radiusCard),
                border: Border.all(color: MT.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
                    child: Text('People',
                        style: MT.label.copyWith(color: MT.textSecondary)),
                  ),
                  body,
                  const SizedBox(height: 6),
                ],
              ),
            ),
          );
        }
        return AnimatedSize(
          duration: arahDuration(context, 200),
          curve: Curves.easeOut,
          alignment: Alignment.topCenter,
          child: panel ?? const SizedBox(width: double.infinity),
        );
      },
    );
  }

  Widget _note(IconData icon, String text, Color color) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        child: Row(
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(width: 10),
            Expanded(
              child: Text(text, style: MT.caption.copyWith(color: color)),
            ),
          ],
        ),
      );
}

class _PersonRow extends StatelessWidget {
  final UserModel user;
  final VoidCallback onTap;
  const _PersonRow({required this.user, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return ArahPressable(
      onTap: onTap,
      borderRadius: BorderRadius.circular(MT.radiusField),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            BuyerAvatar(file: null, url: user.photoUrl, name: user.name, size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(user.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: MT.label.copyWith(fontSize: 14.5)),
                  Text(user.role,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: MT.caption),
                ],
              ),
            ),
            const Icon(Icons.chat_bubble_outline_rounded,
                size: 18, color: MT.textSecondary),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// Orders strip
// ─────────────────────────────────────────────────────────────────────────

/// One slim row that only exists when the buyer has orders in flight.
/// [needsAction] counts orders waiting on the buyer (accept an applicant,
/// fund escrow, approve a delivery).
class BuyerOrdersStrip extends StatelessWidget {
  final int active;
  final int needsAction;
  final VoidCallback onTap;

  const BuyerOrdersStrip({
    super.key,
    required this.active,
    required this.needsAction,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final hPad = buyerHPad(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(hPad, 0, hPad, 16),
      child: ArahPressable(
        onTap: onTap,
        color: MT.card,
        side: const BorderSide(color: MT.border),
        borderRadius: BorderRadius.circular(MT.radiusField),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: MT.elevated,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Badge(
                  isLabelVisible: needsAction > 0,
                  smallSize: 9,
                  backgroundColor: MT.champagne,
                  alignment: Alignment.topRight,
                  offset: const Offset(-2, 4),
                  child: const Icon(Icons.assignment_outlined,
                      size: 20, color: MT.sage),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      active == 1 ? '1 active order' : '$active active orders',
                      style: MT.label.copyWith(fontSize: 14.5),
                    ),
                    if (needsAction > 0)
                      Text(
                        needsAction == 1
                            ? '1 needs your attention'
                            : '$needsAction need your attention',
                        style: MT.caption,
                      )
                    else
                      Text('Track progress', style: MT.caption),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded,
                  size: 22, color: MT.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// Categories
// ─────────────────────────────────────────────────────────────────────────

class BuyerCategoryChips extends StatelessWidget {
  final String selected;
  final String? selectedSub;
  final ValueChanged<String> onSelect;
  final ValueChanged<String> onSelectSub;

  const BuyerCategoryChips({
    super.key,
    required this.selected,
    required this.selectedSub,
    required this.onSelect,
    required this.onSelectSub,
  });

  @override
  Widget build(BuildContext context) {
    final hPad = buyerHPad(context);
    final subs =
        selected == 'All' ? const <String>[] : subCategoriesFor(selected);
    final cats = <String>['All', ...mainCategories];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(horizontal: hPad),
            children: [
              for (final c in cats)
                Center(
                  child: ArahChoicePill(
                    label: c,
                    selected: c == selected,
                    onTap: () => onSelect(c),
                  ),
                ),
            ],
          ),
        ),
        AnimatedSize(
          duration: arahDuration(context, 200),
          curve: Curves.easeOut,
          alignment: Alignment.topCenter,
          child: subs.isEmpty
              ? const SizedBox(width: double.infinity)
              : SizedBox(
                  height: 40,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: EdgeInsets.symmetric(horizontal: hPad),
                    children: [
                      for (final s in subs)
                        Center(
                          child: ArahChoicePill(
                            label: s,
                            selected: s == selectedSub,
                            compact: true,
                            onTap: () => onSelectSub(s),
                          ),
                        ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// Feed header + states
// ─────────────────────────────────────────────────────────────────────────

class BuyerFeedHeader extends StatelessWidget {
  /// Null while loading or after an error (no count is better than a wrong one).
  final int? count;
  final bool showClear;
  final VoidCallback onClear;

  const BuyerFeedHeader({
    super.key,
    required this.count,
    required this.showClear,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final hPad = buyerHPad(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(hPad, 20, hPad - 8, 4),
      child: Row(
        children: [
          Semantics(
              header: true, child: Text('Open tasks', style: MT.title)),
          const SizedBox(width: 10),
          if (count != null)
            Expanded(
              child: Text('$count available',
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: MT.caption),
            )
          else
            const Spacer(),
          if (showClear)
            TextButton(onPressed: onClear, child: const Text('Clear')),
        ],
      ),
    );
  }
}

class BuyerSkeletonList extends StatefulWidget {
  const BuyerSkeletonList({super.key});

  @override
  State<BuyerSkeletonList> createState() => _BuyerSkeletonListState();
}

class _BuyerSkeletonListState extends State<BuyerSkeletonList>
    with SingleTickerProviderStateMixin {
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

  Widget _bar(double h, {double? w, double factor = 1}) => FractionallySizedBox(
        widthFactor: w == null ? factor : null,
        alignment: Alignment.centerLeft,
        child: Container(
          width: w,
          height: h,
          decoration: BoxDecoration(
            color: MT.card,
            borderRadius: BorderRadius.circular(6),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final hPad = buyerHPad(context);
    return Semantics(
      label: 'Loading tasks',
      child: ExcludeSemantics(
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, child) =>
              Opacity(opacity: 0.45 + 0.45 * _c.value, child: child),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: hPad),
            child: Column(
              children: [
                for (var i = 0; i < 5; i++)
                  Container(
                    padding: const EdgeInsets.symmetric(
                        vertical: 18, horizontal: 4),
                    decoration: const BoxDecoration(
                      border: Border(bottom: BorderSide(color: MT.border)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _bar(10, w: 72),
                              const SizedBox(height: 10),
                              _bar(16, factor: 0.85),
                              const SizedBox(height: 8),
                              _bar(16, factor: 0.55),
                              const SizedBox(height: 14),
                              _bar(10, w: 150),
                            ],
                          ),
                        ),
                        const SizedBox(width: 24),
                        _bar(16, w: 56),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class BuyerEmptyState extends StatelessWidget {
  /// True when search / category / filters are narrowing the list.
  final bool filtered;

  /// What is narrowing the list. Only the matching actions are offered.
  final bool hasSearch;
  final bool hasFilters; // category, sub-category or Filters-sheet options

  /// Clears only the search text (keeps category and filters).
  final VoidCallback onBroadenSearch;

  /// Clears category, sub-category and Filters-sheet options (keeps search).
  final VoidCallback onClearFilters;

  /// Resets search, category and filters in one go.
  final VoidCallback onExploreAll;
  final VoidCallback onPostTask;

  const BuyerEmptyState({
    super.key,
    required this.filtered,
    required this.onBroadenSearch,
    required this.onClearFilters,
    required this.onExploreAll,
    required this.onPostTask,
    this.hasSearch = false,
    this.hasFilters = false,
  });

  @override
  Widget build(BuildContext context) {
    if (!filtered) {
      return ArahStateView(
        icon: const ArahSymbol(size: 52, color: MT.elevated),
        title: 'No open tasks right now',
        message: 'Post a task and sellers can start applying.',
        actions: [
          ArahPrimaryButton(
              label: 'Post a task',
              icon: Icons.add_rounded,
              onPressed: onPostTask),
        ],
      );
    }

    return ArahNoResultsState(
      hasSearch: hasSearch,
      hasFilters: hasFilters,
      onBroadenSearch: onBroadenSearch,
      onClearFilters: onClearFilters,
      onExploreAll: onExploreAll,
    );
  }
}

class BuyerErrorState extends StatelessWidget {
  final VoidCallback onRetry;
  const BuyerErrorState({super.key, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return ArahStateView(
      icon: const Icon(Icons.cloud_off_rounded, size: 44, color: MT.sage),
      title: "Couldn't load tasks",
      message: 'Check your connection and try again.',
      actions: [ArahPrimaryButton(label: 'Retry', onPressed: onRetry)],
    );
  }
}

/// Slim banner for "stream errored but we still have tasks on screen".
class BuyerStaleBanner extends StatelessWidget {
  const BuyerStaleBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final hPad = buyerHPad(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(hPad, 8, hPad, 4),
      child: const ArahErrorBanner(
          message: "Couldn't refresh tasks. Pull down to try again."),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// Primary action
// ─────────────────────────────────────────────────────────────────────────

/// "Post a task" — the Buyer's one primary action. Extends to a labelled pill
/// at rest and folds to a round button while the feed scrolls.
class BuyerPostTaskButton extends StatelessWidget {
  final bool extended;
  final VoidCallback onPressed;
  const BuyerPostTaskButton(
      {super.key, required this.extended, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Post a task',
      excludeSemantics: true,
      child: Material(
        color: MT.champagne,
        elevation: 4,
        shadowColor: Colors.black,
        shape: const StadiumBorder(),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onPressed,
          child: AnimatedSize(
            duration: arahDuration(context, 200),
            curve: Curves.easeOut,
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SizedBox(
                height: 56,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.add_rounded, size: 24, color: MT.bg),
                    if (extended) ...[
                      const SizedBox(width: 8),
                      Text(
                        'Post a task',
                        maxLines: 1,
                        style: MT.button.copyWith(fontSize: 15, color: MT.bg),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
