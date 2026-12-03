import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../app/theme/midnight_teal.dart';
import '../../app/widgets/brand/arah_settings.dart';
import '../../app/widgets/brand/arah_ui.dart';
import '../../provider/user_provider.dart';
import '../../services/firestore_service.dart';

/// Standalone management screen for everyone the current user has blocked.
/// Reachable from Settings → Privacy & Security → Blocked Users, so people
/// don't have to remember which chat a block happened in just to undo it.
class BlockedUsersScreen extends StatefulWidget {
  const BlockedUsersScreen({super.key});

  @override
  State<BlockedUsersScreen> createState() => _BlockedUsersScreenState();
}

class _BlockedUser {
  final String id;
  final String name;
  final String photoUrl;
  _BlockedUser({required this.id, required this.name, required this.photoUrl});
}

enum _LoadState { loading, loaded, error }

class _BlockedUsersScreenState extends State<BlockedUsersScreen> {
  final _firestoreService = FirestoreService();
  _LoadState _state = _LoadState.loading;
  List<_BlockedUser> _blockedUsers = [];
  final Set<String> _unblockingIds = {}; // per-row spinner while unblocking

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _state = _LoadState.loading);

    final uid = context.read<UserProvider>().uid;
    if (uid.isEmpty) {
      if (mounted) setState(() => _state = _LoadState.error);
      return;
    }

    try {
      final ids = await _firestoreService.getBlockedUserIds(uid);
      final users = <_BlockedUser>[];
      for (final id in ids) {
        final info = await _firestoreService.getUserBasicInfo(id);
        users.add(_BlockedUser(
          id: id,
          name: info['name'] ?? 'Unknown',
          photoUrl: info['photoUrl'] ?? '',
        ));
      }
      if (!mounted) return;
      setState(() {
        _blockedUsers = users;
        _state = _LoadState.loaded;
      });
    } catch (e) {
      debugPrint('BlockedUsersScreen load error: $e');
      if (mounted) setState(() => _state = _LoadState.error);
    }
  }

  Future<void> _confirmUnblock(_BlockedUser user) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Unblock User?'),
        content: Text(
          "You'll be able to message ${user.name} again after unblocking.",
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            style: TextButton.styleFrom(foregroundColor: MT.textSecondary),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 44),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text('Unblock'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _unblockingIds.add(user.id));

    final userProvider = context.read<UserProvider>();
    try {
      await _firestoreService.unblockUser(
        blockerId: userProvider.uid,
        blockedId: user.id,
      );
      await userProvider.refreshBlockedUsers();
      if (!mounted) return;
      setState(() {
        _blockedUsers.removeWhere((u) => u.id == user.id);
        _unblockingIds.remove(user.id);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${user.name} has been unblocked')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _unblockingIds.remove(user.id));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unblock failed: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ArahScaffold(
      body: Column(
        children: [
          const ArahSettingsHeader(title: 'Blocked Users'),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: _buildBody(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    switch (_state) {
      case _LoadState.loading:
        return const Center(child: CircularProgressIndicator());

      case _LoadState.error:
        return Center(
          child: ArahStateView(
            icon: const Icon(Icons.cloud_off_rounded,
                size: 44, color: MT.sage),
            title: "Couldn't load blocked users",
            message: 'Check your connection and try again.',
            actions: [
              ArahPrimaryButton(label: 'Retry', onPressed: _load),
            ],
          ),
        );

      case _LoadState.loaded:
        if (_blockedUsers.isEmpty) {
          return const Center(
            child: ArahStateView(
              icon: Icon(Icons.block_rounded, size: 48, color: MT.sage),
              title: "You haven't blocked anyone",
              message: "Blocked users won't be able to message you, and you "
                  "won't see their tasks or messages.",
            ),
          );
        }

        return RefreshIndicator(
          color: MT.champagne,
          backgroundColor: MT.card,
          onRefresh: _load,
          child: ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(
              MT.pageHPadding,
              MT.s8,
              MT.pageHPadding,
              MT.s32,
            ),
            itemCount: _blockedUsers.length + 1,
            separatorBuilder: (_, index) => index == 0
                ? const SizedBox.shrink()
                : const Divider(height: 1, thickness: 1, color: MT.border),
            itemBuilder: (context, index) {
              if (index == 0) {
                return Padding(
                  padding: const EdgeInsets.fromLTRB(4, MT.s4, 4, MT.s12),
                  child: Text(
                    '${_blockedUsers.length} blocked '
                    '${_blockedUsers.length == 1 ? 'user' : 'users'}',
                    style: MT.caption,
                  ),
                );
              }

              final user = _blockedUsers[index - 1];
              final isUnblocking = _unblockingIds.contains(user.id);

              return Padding(
                padding: const EdgeInsets.symmetric(vertical: MT.s12),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 22,
                      backgroundColor: MT.elevated,
                      backgroundImage: user.photoUrl.isNotEmpty
                          ? NetworkImage(user.photoUrl)
                          : null,
                      child: user.photoUrl.isEmpty
                          ? Text(
                              user.name.isNotEmpty
                                  ? user.name[0].toUpperCase()
                                  : '?',
                              style: const TextStyle(
                                fontFamily: MT.font,
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: MT.champagne,
                              ),
                            )
                          : null,
                    ),
                    const SizedBox(width: MT.s16),
                    Expanded(
                      child: Text(
                        user.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: MT.font,
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          color: MT.text,
                        ),
                      ),
                    ),
                    const SizedBox(width: MT.s12),
                    SizedBox(
                      height: 38,
                      child: OutlinedButton(
                        onPressed:
                            isUnblocking ? null : () => _confirmUnblock(user),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: MT.champagne,
                          disabledForegroundColor: MT.textSecondary,
                          side: BorderSide(
                            color: MT.champagne.withValues(alpha: 0.5),
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          shape: const StadiumBorder(),
                          textStyle: const TextStyle(
                            fontFamily: MT.font,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        child: isUnblocking
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2),
                              )
                            : const Text('Unblock'),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        );
    }
  }
}
