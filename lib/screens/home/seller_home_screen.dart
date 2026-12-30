import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:provider/provider.dart';
import '../../app/brand/arah_logo.dart';
import '../../app/widgets/account_status_banner.dart';
import '../../app/theme/midnight_scope.dart';
import '../../app/theme/midnight_teal.dart';
import '../../app/widgets/brand/arah_task_card.dart';
import '../../app/widgets/brand/arah_ui.dart';
import '../../app/widgets/bottom_nav_bar.dart';
import '../../provider/home_provider.dart';
import '../../provider/user_provider.dart';
import '../../utils/seller_rules.dart';
import '../../utils/task_filter.dart';
import '../../app/widgets/task_filter_sheet.dart';
import '../../provider/user_search_controller.dart';
import '../notifications/notifications_screen.dart';
import '../matching/smart_matches_screen.dart';
import '../../provider/notification_provider.dart';
import '../../provider/order_provider.dart';
import '../../models/task_model.dart';
import '../../services/firestore_service.dart';
import 'home_screen.dart';
import 'task_detail_screen.dart';
import 'widgets/buyer_home_widgets.dart'
    show
        BuyerAvatar,
        BuyerCategoryChips,
        BuyerErrorState,
        BuyerSearchBar,
        BuyerSkeletonList,
        BuyerStaleBanner,
        PinnedBox,
        buyerHPad;
import 'widgets/seller_home_widgets.dart';
import '../chat/chat_screen.dart';
import '../profile/user_profile_screen.dart';

class SellerHomeScreen extends StatefulWidget {
  const SellerHomeScreen({super.key});

  @override
  State<SellerHomeScreen> createState() => _SellerHomeScreenState();
}

class _SellerHomeScreenState extends State<SellerHomeScreen> {
  String _selectedCategory = 'All';
  String? _selectedSubCategory;
  String _searchQuery = '';
  double? _minBudget;
  double? _maxBudget;
  String? _selectedSkill;
  final UserSearchController _userSearch = UserSearchController();
  final TextEditingController _searchCtrl = TextEditingController();
  // Task whose "Message to Bid" is opening a chat (shows a spinner, ignores taps).
  String? _biddingTaskId;

  @override
  void dispose() {
    _userSearch.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _push(Widget screen) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
  }

  void _onSearchChanged(String value) {
    setState(() => _searchQuery = value);
    final up = context.read<UserProvider>();
    _userSearch.onQueryChanged(
      value,
      excludeIds: {up.uid, ...up.blockedUserIds},
    );
  }

  Future<void> _refresh() async {
    final uid = context.read<UserProvider>().uid;
    context.read<HomeProvider>().subscribeToOpenTasks(excludeUserId: uid);
  }

  @override
  Widget build(BuildContext context) {
    final userProvider = context.watch<UserProvider>();
    // Last line of defence: whatever route led here, an ineligible user gets
    // the Buyer home instead of the seller feed.
    if (userProvider.uid.isNotEmpty && !userProvider.canUseSellerScreens) {
      return const BuyerHomeScreen();
    }
    final homeProvider = context.watch<HomeProvider>();
    final unread =
        context.select<NotificationProvider, int>((p) => p.unreadCount);

    // Filter from the real Firestore tasks (already excludes own tasks).
    // Same TaskFilter as the Buyer screen, so search + category + price +
    // skill all combine consistently.
    final filter = TaskFilter(
      query: _searchQuery,
      category: _selectedCategory,
      subCategory: _selectedSubCategory,
      minPrice: _minBudget,
      maxPrice: _maxBudget,
      skill: _selectedSkill,
    );
    final List<TaskModel> tasks = filter.apply(
      homeProvider.allTasks.where((t) => !userProvider.isUserBlocked(t.buyerId)),
    );

    final isLoading = homeProvider.isLoadingTasks && tasks.isEmpty;
    final hasError = homeProvider.hasLoadError;
    final showError = hasError && tasks.isEmpty && !isLoading;
    final hasSearch = _searchQuery.trim().isNotEmpty;
    final hasFilterOptions = _selectedCategory != 'All' || _filterCount > 0;
    final hasFilters = hasSearch || hasFilterOptions;

    final firstName = userProvider.name.trim().isEmpty
        ? ''
        : userProvider.name.trim().split(RegExp(r'\s+')).first;
    final hPad = buyerHPad(context);

    // Search row height follows the system text size so it never clips.
    final textScale = MediaQuery.textScalerOf(context).scale(15) / 15;
    final fieldH = math.max(52.0, 30 + 22.5 * textScale);

    return Theme(
      data: MTScope.theme,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: MT.overlay,
        child: Scaffold(
          backgroundColor: MT.bg,
          bottomNavigationBar: const ArahBottomNavBar(
            currentIndex: 0,
            isSeller: true,
            midnight: true,
          ),
          body: SafeArea(
            bottom: false,
            child: RefreshIndicator(
              color: MT.champagne,
              backgroundColor: MT.elevated,
              onRefresh: _refresh,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                slivers: [
                  const SliverToBoxAdapter(child: AccountStatusBanner()),
                  SliverToBoxAdapter(
                    child: SellerHomeHeader(
                      firstName: firstName,
                      avatar: BuyerAvatar(
                        file: userProvider.profileImageFile,
                        url: userProvider.photoUrl,
                        name: userProvider.name,
                      ),
                      unreadCount: unread,
                      onSmartMatches: () => _push(const SmartMatchesScreen()),
                      onNotifications: () =>
                          _push(const NotificationsScreen()),
                      modeToggle: userProvider.role == 'Both'
                          ? const _ModeToggle(isBuyerMode: false)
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
                          controller: _searchCtrl,
                          height: fieldH,
                          filterCount: _filterCount,
                          onChanged: _onSearchChanged,
                          onClear: _clearSearchText,
                          onFilter: () => _showFilters(context),
                        ),
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: SellerPeopleResults(
                      controller: _userSearch,
                      onUserTap: (user) => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              OtherUserProfileScreen(user: user, isSeller: true),
                        ),
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: BuyerCategoryChips(
                      selected: _selectedCategory,
                      selectedSub: _selectedSubCategory,
                      onSelect: (c) => setState(() {
                        _selectedCategory = c;
                        _selectedSubCategory = null;
                      }),
                      onSelectSub: (s) => setState(() {
                        _selectedSubCategory =
                            _selectedSubCategory == s ? null : s;
                      }),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: SellerFeedHeader(
                      count: (isLoading || showError) ? null : tasks.length,
                      refreshing: homeProvider.isLoadingTasks && !isLoading,
                      showClear: hasFilters,
                      onClear: _clearAll,
                    ),
                  ),
                  if (hasError && tasks.isNotEmpty)
                    const SliverToBoxAdapter(child: BuyerStaleBanner()),
                  ..._feedSlivers(
                    context,
                    tasks: tasks,
                    isLoading: isLoading,
                    showError: showError,
                    hasSearch: hasSearch,
                    hasFilterOptions: hasFilterOptions,
                    hPad: hPad,
                  ),
                  const SliverToBoxAdapter(child: SizedBox(height: 32)),
                ],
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
    required bool hasSearch,
    required bool hasFilterOptions,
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
                .subscribeToOpenTasks(
                    excludeUserId: context.read<UserProvider>().uid),
          ),
        ),
      ];
    }
    if (tasks.isEmpty) {
      return [SliverToBoxAdapter(child: _buildEmptyState(context))];
    }
    return [
      SliverPadding(
        padding: EdgeInsets.symmetric(horizontal: hPad),
        sliver: SliverList(
          delegate: SliverChildBuilderDelegate(
            (context, index) => _buildSellerCard(context, tasks[index]),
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

  void _clearSearchText() {
    _searchCtrl.clear();
    _userSearch.clear();
    setState(() => _searchQuery = '');
  }

  void _clearAll() {
    _clearSearchText();
    setState(() {
      _selectedCategory = 'All';
      _selectedSubCategory = null;
      _clearFilterSheetOptions();
    });
  }

  int get _filterCount =>
      TaskFilter(minPrice: _minBudget, maxPrice: _maxBudget, skill: _selectedSkill)
          .sheetFilterCount;

  void _showFilters(BuildContext context) {
    final hp = context.read<HomeProvider>();
    final user = context.read<UserProvider>();
    showTaskFilterSheet(
      context,
      minPrice: _minBudget,
      maxPrice: _maxBudget,
      skill: _selectedSkill,
      skills: TaskFilter.availableSkills(hp.allTasks, extra: user.skills),
      onApply: (min, max, skill) => setState(() {
        _minBudget = min;
        _maxBudget = max;
        _selectedSkill = skill;
      }),
    );
  }

  void _clearFilterSheetOptions() {
    _minBudget = null;
    _maxBudget = null;
    _selectedSkill = null;
  }

  Widget _buildSellerCard(BuildContext context, TaskModel task) {
    final bidding = _biddingTaskId == task.id;
    return ArahTaskCard(
      key: ValueKey(task.id),
      task: task,
      sellerView: true,
      onTap: () => _push(TaskDetailScreen(task: task, isSeller: true)),
      footer: SellerBidButton(
        loading: bidding,
        onPressed: () async {
          if (_biddingTaskId != null) return; // one chat opening at a time
          setState(() => _biddingTaskId = task.id);
          try {
            await _messageToBid(context, task);
          } finally {
            if (mounted) setState(() => _biddingTaskId = null);
          }
        },
      ),
    );
  }

  Future<void> _messageToBid(BuildContext context, TaskModel task) async {
    final userProvider = context.read<UserProvider>();
    final currentUid = userProvider.uid;
    final otherUid = task.buyerId;

    if (otherUid.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Cannot start a chat: task has no buyer ID.'),
        ),
      );
      return;
    }

    if (otherUid == currentUid) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('This is your own task.')));
      return;
    }

    try {
      final firestoreService = FirestoreService();
      final chatId = await firestoreService.createOrGetChatRoom(
        currentUid,
        otherUid,
        taskId: task.id,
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
            isBuyer: false, // Seller cannot assign
          ),
        ),
      );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to open chat: $e')));
      }
    }
  }

  Widget _buildEmptyState(BuildContext context) {
    final hasSearch = _searchQuery.trim().isNotEmpty;
    final hasFilters = _selectedCategory != 'All' || _filterCount > 0;
    if (hasSearch || hasFilters) {
      // The list is empty because of what the user searched / filtered.
      return ArahNoResultsState(
        hasSearch: hasSearch,
        hasFilters: hasFilters,
        onBroadenSearch: _clearSearchText,
        onClearFilters: () => setState(() {
          _selectedCategory = 'All';
          _selectedSubCategory = null;
          _clearFilterSheetOptions();
        }),
        onExploreAll: _clearAll,
      );
    }
    return const ArahStateView(
      icon: ArahSymbol(size: 52, color: MT.elevated),
      title: 'No tasks available',
      message: 'New tasks will appear here.\nPull down to refresh.',
    );
  }
}

/// Mode toggle for "Both" role users. Same behaviour as before; only the
/// look changed (matches the Buyer Home toggle).
class _ModeToggle extends StatelessWidget {
  final bool isBuyerMode;
  const _ModeToggle({required this.isBuyerMode});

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
          _toggleChip(context, 'Buyer', isBuyerMode, () async {
            if (!isBuyerMode) {
              await context.read<UserProvider>().switchMode('Buyer');
              final uid = context.read<UserProvider>().uid;
              context.read<HomeProvider>().subscribeToOpenTasks(
                excludeUserId: uid,
              );
              context.read<OrderProvider>().subscribeToOrders(
                uid,
                isSeller: false,
              );
              if (context.mounted) {
                Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(builder: (_) => const BuyerHomeScreen()),
                  (route) => false,
                );
              }
            }
          }),
          _toggleChip(context, 'Seller', !isBuyerMode, () async {
            if (isBuyerMode) {
              try {
                await context.read<UserProvider>().switchMode('Seller');
              } on SellerRestrictionException catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(e.message)),
                  );
                }
                return;
              }
              final uid = context.read<UserProvider>().uid;
              context.read<HomeProvider>().subscribeToOpenTasks(
                excludeUserId: uid,
              );
              context.read<OrderProvider>().subscribeToOrders(
                uid,
                isSeller: true,
              );
              if (context.mounted) {
                Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(builder: (_) => const SellerHomeScreen()),
                  (route) => false,
                );
              }
            }
          }),
        ],
      ),
    );
  }

  Widget _toggleChip(
    BuildContext context,
    String label,
    bool isActive,
    VoidCallback onTap,
  ) {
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