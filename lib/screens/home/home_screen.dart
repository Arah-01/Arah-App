import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:provider/provider.dart';

import '../../app/widgets/account_status_banner.dart';
import '../../app/theme/midnight_scope.dart';
import '../../app/theme/midnight_teal.dart';
import '../../app/widgets/bottom_nav_bar.dart';
import '../../app/widgets/brand/arah_task_card.dart';
import '../../app/widgets/task_filter_sheet.dart';
import '../../models/task_model.dart';
import '../../models/user_model.dart';
import '../../provider/home_provider.dart';
import '../../provider/notification_provider.dart';
import '../../provider/order_provider.dart';
import '../../provider/user_provider.dart';
import '../../provider/user_search_controller.dart';
import '../../services/firestore_service.dart';
import '../../utils/seller_rules.dart';
import '../../utils/task_filter.dart';
import '../chat/chat_screen.dart';
import '../matching/smart_matches_screen.dart';
import '../notifications/notifications_screen.dart';
import '../orders/my_orders_screen.dart';
import '../profile/user_profile_screen.dart';
import '../request/create_request_screen.dart';
import 'seller_home_screen.dart';
import 'task_detail_screen.dart';
import 'widgets/buyer_home_widgets.dart';

/// Buyer Home (Midnight Teal).
///
/// Data flow is unchanged: tasks come from [HomeProvider] (open tasks stream,
/// filters, search query), the signed-in user from [UserProvider], orders from
/// [OrderProvider], unread count from [NotificationProvider], and people
/// search from [UserSearchController]. Every destination reuses the existing
/// screen and constructor.
class BuyerHomeScreen extends StatefulWidget {
  const BuyerHomeScreen({super.key});

  @override
  State<BuyerHomeScreen> createState() => _BuyerHomeScreenState();
}

class _BuyerHomeScreenState extends State<BuyerHomeScreen> {
  final UserSearchController _userSearch = UserSearchController();
  late final TextEditingController _searchController;
  bool _fabExtended = true;

  @override
  void initState() {
    super.initState();
    // The provider outlives this screen, so start from whatever it holds.
    _searchController =
        TextEditingController(text: context.read<HomeProvider>().searchQuery);
  }

  @override
  void dispose() {
    _searchController.dispose();
    _userSearch.dispose();
    super.dispose();
  }

  // ─── Actions ─────────────────────────────────────────────────────────────

  void _push(Widget screen) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => screen));

  void _onSearchChanged(String value) {
    context.read<HomeProvider>().updateSearchQuery(value);

    // People search: debounced and race-safe (see UserSearchController).
    final up = context.read<UserProvider>();
    _userSearch.onQueryChanged(
      value,
      excludeIds: {up.uid, ...up.blockedUserIds},
    );
  }

  void _clearSearch() {
    _searchController.clear();
    context.read<HomeProvider>().updateSearchQuery('');
    _userSearch.clear();
  }

  void _clearAllFilters() {
    _searchController.clear();
    _userSearch.clear();
    context.read<HomeProvider>().resetFilters();
  }

  /// Empty-state action: drop category, sub-category and Filters-sheet
  /// options but keep what the user typed in the search bar.
  void _clearFilterOptions() {
    final home = context.read<HomeProvider>();
    home.selectCategory('All'); // also clears the sub-category
    home.updateSheetFilters(); // price range + skill back to "Any"
  }

  Future<void> _refresh() async {
    final home = context.read<HomeProvider>();
    home.subscribeToOpenTasks(excludeUserId: context.read<UserProvider>().uid);
    // Keep the indicator up until the stream answers (4s at most).
    final end = DateTime.now().add(const Duration(seconds: 4));
    while (home.isLoadingTasks && DateTime.now().isBefore(end)) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
  }

  void _showFilters() {
    final hp = context.read<HomeProvider>();
    final user = context.read<UserProvider>();
    showTaskFilterSheet(
      context,
      minPrice: hp.minBudget,
      maxPrice: hp.maxBudget,
      skill: hp.selectedSkill,
      skills: TaskFilter.availableSkills(hp.allTasks, extra: user.skills),
      onApply: (min, max, skill) => hp.updateSheetFilters(
        minPrice: min,
        maxPrice: max,
        skill: skill,
      ),
    );
  }

  /// Tapping a person in search opens their profile (Message lives there).
  void _openUserProfile(UserModel user) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => OtherUserProfileScreen(user: user, isSeller: false),
      ),
    );
  }

  // Kept for reference: opens the chat room directly.
  // ignore: unused_element
  Future<void> _openChatWithUser(UserModel user) async {
    final myUid = context.read<UserProvider>().uid;
    final firestoreService = FirestoreService();
    final chatId = await firestoreService.createOrGetChatRoom(myUid, user.id);

    if (!mounted) return;
    _clearSearch();

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatScreen(
          chatId: chatId,
          otherUserId: user.id,
          otherUserName: user.name,
          isBuyer: true,
        ),
      ),
    );
  }

  bool _onScroll(UserScrollNotification n) {
    // Only the page's own vertical scroll (not the horizontal chip rows).
    if (n.depth != 0 || n.metrics.axis != Axis.vertical) return false;
    bool? extend;
    if (n.direction == ScrollDirection.reverse) {
      extend = false; // scrolling down the feed -> fold
    } else if (n.direction == ScrollDirection.forward || n.metrics.pixels <= 0) {
      extend = true; // scrolling back up / at the top -> unfold
    }
    if (extend != null && extend != _fabExtended) {
      setState(() => _fabExtended = extend!);
    }
    return false;
  }

  // ─── Build ───────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final home = context.watch<HomeProvider>();
    final user = context.watch<UserProvider>();
    final orders = context.watch<OrderProvider>();
    final unread =
        context.select<NotificationProvider, int>((p) => p.unreadCount);

    final tasks = home.filteredTasks
        .where((t) => !user.isUserBlocked(t.buyerId))
        .toList();
    final isLoading = home.isLoadingTasks && home.allTasks.isEmpty;
    final hasError = home.hasLoadError;
    final showError = hasError && tasks.isEmpty;
    final hasSearch = home.searchQuery.trim().isNotEmpty;
    final hasFilterOptions =
        home.selectedCategory != 'All' || home.sheetFilterCount > 0;
    final hasFilters = hasSearch || hasFilterOptions;

    final activeOrders = orders.activeOrders;
    final needsAction = activeOrders
        .where((o) =>
            o.status == OrderStatus.pendingApproval ||
            o.status == OrderStatus.awaitingPayment ||
            o.status == OrderStatus.delivered)
        .length;

    final firstName = user.name.trim().isEmpty
        ? ''
        : user.name.trim().split(RegExp(r'\s+')).first;
    final hPad = buyerHPad(context);

    // Search row height follows the system text size so it never clips.
    final textScale = MediaQuery.textScalerOf(context).scale(15) / 15;
    final fieldH = math.max(52.0, 30 + 22.5 * textScale);

    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;

    return Theme(
      data: MTScope.theme,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: MT.overlay,
        child: Scaffold(
          backgroundColor: MT.bg,
          bottomNavigationBar: const ArahBottomNavBar(
            currentIndex: 0,
            isSeller: false,
            midnight: true,
          ),
          floatingActionButton: keyboardOpen
              ? null
              : BuyerPostTaskButton(
                  extended: _fabExtended,
                  onPressed: () => _push(const CreateRequestScreen()),
                ),
          body: SafeArea(
            bottom: false,
            child: RefreshIndicator(
              color: MT.champagne,
              backgroundColor: MT.elevated,
              onRefresh: _refresh,
              child: NotificationListener<UserScrollNotification>(
                onNotification: _onScroll,
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  slivers: [
                    const SliverToBoxAdapter(child: AccountStatusBanner()),
                    SliverToBoxAdapter(
                      child: BuyerHomeHeader(
                        firstName: firstName,
                        avatar: BuyerAvatar(
                          file: user.profileImageFile,
                          url: user.photoUrl,
                          name: user.name,
                          onTap: () =>
                              _push(const UserProfileScreen(isSeller: false)),
                        ),
                        unreadCount: unread,
                        onSmartMatches: () => _push(const SmartMatchesScreen()),
                        onNotifications: () =>
                            _push(const NotificationsScreen()),
                        modeToggle: user.role == 'Both'
                            ? const _ModeToggle(isBuyerMode: true)
                            : null,
                      ),
                    ),
                    SliverPersistentHeader(
                      pinned: true,
                      delegate: PinnedBox(
                        extent: 6 + fieldH + 12,
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(hPad, 6, hPad, 12),
                          child: BuyerSearchBar(
                            controller: _searchController,
                            height: fieldH,
                            filterCount: home.sheetFilterCount,
                            onChanged: _onSearchChanged,
                            onClear: _clearSearch,
                            onFilter: _showFilters,
                          ),
                        ),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: BuyerPeopleResults(
                        controller: _userSearch,
                        onUserTap: _openUserProfile,
                      ),
                    ),
                    if (activeOrders.isNotEmpty)
                      SliverToBoxAdapter(
                        child: BuyerOrdersStrip(
                          active: activeOrders.length,
                          needsAction: needsAction,
                          onTap: () =>
                              _push(const MyOrdersScreen(isSeller: false)),
                        ),
                      ),
                    SliverToBoxAdapter(
                      child: BuyerCategoryChips(
                        selected: home.selectedCategory,
                        selectedSub: home.selectedSubCategory,
                        onSelect: (c) =>
                            context.read<HomeProvider>().selectCategory(c),
                        onSelectSub: (s) =>
                            context.read<HomeProvider>().selectSubCategory(s),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: BuyerFeedHeader(
                        count: (isLoading || showError) ? null : tasks.length,
                        showClear: hasFilters,
                        onClear: _clearAllFilters,
                      ),
                    ),
                    if (hasError && tasks.isNotEmpty)
                      const SliverToBoxAdapter(child: BuyerStaleBanner()),
                    ..._feedSlivers(
                      context,
                      tasks: tasks,
                      isLoading: isLoading,
                      showError: showError,
                      hasFilters: hasFilters,
                      hasSearch: hasSearch,
                      hasFilterOptions: hasFilterOptions,
                      currentUid: user.uid,
                      hPad: hPad,
                    ),
                    // Room for the floating button over the last row.
                    const SliverToBoxAdapter(child: SizedBox(height: 104)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _feedSlivers(
    BuildContext context, {
    required List<TaskModel> tasks,
    required bool isLoading,
    required bool showError,
    required bool hasFilters,
    required bool hasSearch,
    required bool hasFilterOptions,
    required String currentUid,
    required double hPad,
  }) {
    if (isLoading) {
      return const [SliverToBoxAdapter(child: BuyerSkeletonList())];
    }
    if (showError) {
      return [
        SliverToBoxAdapter(
          child: BuyerErrorState(
            onRetry: () => context
                .read<HomeProvider>()
                .subscribeToOpenTasks(excludeUserId: currentUid),
          ),
        ),
      ];
    }
    if (tasks.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: BuyerEmptyState(
            filtered: hasFilters,
            hasSearch: hasSearch,
            hasFilters: hasFilterOptions,
            onBroadenSearch: _clearSearch,
            onClearFilters: _clearFilterOptions,
            onExploreAll: _clearAllFilters,
            onPostTask: () => _push(const CreateRequestScreen()),
          ),
        ),
      ];
    }
    return [
      SliverPadding(
        padding: EdgeInsets.symmetric(horizontal: hPad),
        sliver: SliverList(
          delegate: SliverChildBuilderDelegate(
            (context, index) {
              final task = tasks[index];
              return ArahTaskCard(
                key: ValueKey(task.id),
                task: task,
                isOwn: currentUid.isNotEmpty && task.buyerId == currentUid,
                onTap: () => _push(TaskDetailScreen(task: task, isSeller: false)),
              );
            },
            childCount: tasks.length,
            findChildIndexCallback: (key) {
              if (key is ValueKey<String>) {
                final i = tasks.indexWhere((t) => t.id == key.value);
                return i < 0 ? null : i;
              }
              return null;
            },
          ),
        ),
      ),
    ];
  }
}

/// Mode toggle for "Both" role users. Same behaviour as before (switch mode,
/// re-subscribe tasks + orders, replace the stack with the other home);
/// only the look changed.
class _ModeToggle extends StatelessWidget {
  final bool isBuyerMode;
  const _ModeToggle({required this.isBuyerMode});

  Future<void> _switchToBuyer(BuildContext context) async {
    if (isBuyerMode) return;
    final userProvider = context.read<UserProvider>();
    final homeProvider = context.read<HomeProvider>();
    final orderProvider = context.read<OrderProvider>();
    final navigator = Navigator.of(context);

    await userProvider.switchMode('Buyer');
    final uid = userProvider.uid;
    homeProvider.subscribeToOpenTasks(excludeUserId: uid);
    orderProvider.subscribeToOrders(uid, isSeller: false);
    navigator.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const BuyerHomeScreen()),
      (route) => false,
    );
  }

  Future<void> _switchToSeller(BuildContext context) async {
    if (!isBuyerMode) return;
    final userProvider = context.read<UserProvider>();
    final homeProvider = context.read<HomeProvider>();
    final orderProvider = context.read<OrderProvider>();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);

    try {
      await userProvider.switchMode('Seller');
    } on SellerRestrictionException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
      return;
    }
    final uid = userProvider.uid;
    homeProvider.subscribeToOpenTasks(excludeUserId: uid);
    orderProvider.subscribeToOrders(uid, isSeller: true);
    navigator.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const SellerHomeScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: MT.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: MT.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _chip(context, 'Buyer', isBuyerMode, () => _switchToBuyer(context)),
          _chip(context, 'Seller', !isBuyerMode, () => _switchToSeller(context)),
        ],
      ),
    );
  }

  Widget _chip(
      BuildContext context, String label, bool isActive, VoidCallback onTap) {
    return Semantics(
      button: true,
      selected: isActive,
      label: '$label mode',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
          decoration: BoxDecoration(
            color: isActive ? MT.champagne : Colors.transparent,
            borderRadius: BorderRadius.circular(17),
          ),
          child: Text(
            label,
            style: MT.label.copyWith(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: isActive ? MT.bg : MT.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}