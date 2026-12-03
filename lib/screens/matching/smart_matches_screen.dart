import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/smart_matching_service.dart';
import '../../app/theme/midnight_scope.dart';
import '../../app/theme/midnight_teal.dart';
import '../../models/match_result_model.dart';
import '../../provider/match_provider.dart';
import '../../provider/user_provider.dart';
import 'match_widgets.dart';

/// Smart Matching screen.
///
/// Data, ordering and loading logic come from [MatchProvider] unchanged.
/// While [MatchProvider.backendAvailable] is false the provider always
/// resolves to an empty result set, so the "on its way" state is shown and
/// no match is ever fabricated.
class SmartMatchesScreen extends StatefulWidget {
  const SmartMatchesScreen({super.key});

  @override
  State<SmartMatchesScreen> createState() => _SmartMatchesScreenState();
}

class _SmartMatchesScreenState extends State<SmartMatchesScreen> {
  MatchFilter _filter = MatchFilter.all;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final uid = context.read<UserProvider>().uid;
      if (uid.isNotEmpty) {
        context.read<MatchProvider>().loadMatches(uid);
      }
    });
  }

  Future<void> _reload() async {
    final uid = context.read<UserProvider>().uid;
    if (uid.isNotEmpty) {
      await context.read<MatchProvider>().retry(uid);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MatchProvider>();
    final isSeller = context.select<UserProvider, String>(
          (u) => u.currentMode,
        ) ==
        'Seller';
    final isLoading = provider.status == MatchLoadStatus.loading;

    return Theme(
      data: MTScope.theme,
      child: Scaffold(
        backgroundColor: MT.bg,
        appBar: AppBar(
          backgroundColor: MT.bg,
          surfaceTintColor: Colors.transparent,
          scrolledUnderElevation: 0,
          elevation: 0,
          toolbarHeight: 68,
          titleSpacing: 0,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Smart Matches',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: MT.font,
                  color: MT.text,
                  fontWeight: FontWeight.w600,
                  fontSize: 20,
                ),
              ),
              Text(
                isSeller ? 'Matched to your skills' : 'Matched to your needs',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: MT.caption.copyWith(fontSize: 12),
              ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: 'Refresh',
              onPressed: isLoading ? null : _reload,
              icon: const Icon(Icons.refresh_rounded, color: MT.champagne),
            ),
            const SizedBox(width: 4),
          ],
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: RefreshIndicator(
                color: MT.champagne,
                backgroundColor: MT.card,
                onRefresh: _reload,
                child: _buildBody(provider, isSeller),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody(MatchProvider provider, bool isSeller) {
    switch (provider.status) {
      case MatchLoadStatus.loading:
        return const MatchesSkeleton();

      case MatchLoadStatus.error:
        return MatchStateView(
          icon: Icons.cloud_off_rounded,
          accent: MT.error,
          title: "Couldn't load your matches",
          subtitle:
              provider.errorMessage ?? 'Check your connection and try again.',
          actionLabel: 'Retry',
          onAction: _reload,
        );

      case MatchLoadStatus.empty:
        if (!MatchProvider.backendAvailable) {
          return MatchStateView(
            icon: Icons.auto_awesome,
            title: 'Smart Matching is on its way',
            subtitle: isSeller
                ? "We're putting the finishing touches on it. Once it's "
                    'live, your best-fit tasks will show up here '
                    'automatically.'
                : "We're putting the finishing touches on it. Once it's "
                    'live, your best-fit collaborators will show up here '
                    'automatically.',
          );
        }
        return MatchStateView(
          icon: Icons.auto_awesome,
          title: 'No matches yet',
          subtitle:
              "We'll show your best matches here as soon as they're found.",
          actionLabel: 'Check again',
          onAction: _reload,
        );

      case MatchLoadStatus.loaded:
        return _buildList(provider.matches, isSeller);
    }
  }

  Widget _buildList(List<MatchResult> all, bool isSeller) {
    final taskCount =
        all.where((m) => m.type == MatchResultType.task).length;
    final userCount = all.length - taskCount;
    final showFilters = taskCount > 0 && userCount > 0;

    // Fall back to "all" if the chosen type no longer has any results
    // (e.g. after a refresh).
    final filter = showFilters ? _filter : MatchFilter.all;
    final visible = all.where((m) {
      switch (filter) {
        case MatchFilter.task:
          return m.type == MatchResultType.task;
        case MatchFilter.user:
          return m.type == MatchResultType.user;
        case MatchFilter.all:
          return true;
      }
    }).toList();

    final headerCount = showFilters ? 2 : 1;

    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      itemCount: visible.length + headerCount,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: MatchSummaryBanner(count: all.length, isSeller: isSeller),
          );
        }
        if (showFilters && index == 1) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: MatchFilterBar(
              selected: filter,
              total: all.length,
              taskCount: taskCount,
              userCount: userCount,
              onChanged: (value) => setState(() => _filter = value),
            ),
          );
        }
        return MatchCard(
          key: ValueKey(visible[index - headerCount].id),
          match: visible[index - headerCount],
        );
      },
    );
  }
}
