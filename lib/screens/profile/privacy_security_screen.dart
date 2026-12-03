import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../app/theme/midnight_teal.dart';
import '../../app/widgets/brand/arah_settings.dart';
import '../../app/widgets/brand/arah_ui.dart';
import '../../provider/user_provider.dart';
import '../../provider/notification_provider.dart';
import '../../services/auth_service.dart';
import '../auth/login_screen.dart';
import 'blocked_users_screen.dart';

class PrivacySecurityScreen extends StatefulWidget {
  const PrivacySecurityScreen({super.key});

  @override
  State<PrivacySecurityScreen> createState() => _PrivacySecurityScreenState();
}

class _PrivacySecurityScreenState extends State<PrivacySecurityScreen> {
  final _authService = FirebaseAuthService();

  @override
  Widget build(BuildContext context) {
    final userProvider = context.watch<UserProvider>();
    final isPublic = userProvider.isProfilePublic;
    final blockedCount = userProvider.blockedUserIds.length;

    return ArahScaffold(
      body: Column(
        children: [
          const ArahSettingsHeader(title: 'Privacy & Security'),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                    MT.pageHPadding,
                    MT.s8,
                    MT.pageHPadding,
                    MT.s32,
                  ),
                  children: [
                    ArahSettingsSection(
                      title: 'Privacy',
                      children: [
                        ArahSettingsRow(
                          icon: Icons.visibility_outlined,
                          title: 'Profile Visibility',
                          subtitle: isPublic
                              ? 'Public — Anyone can view'
                              : 'Private — Only you',
                          trailing: ArahSwitch(
                            value: isPublic,
                            onChanged: (val) => context
                                .read<UserProvider>()
                                .updateProfileVisibility(val),
                          ),
                          onTap: () => context
                              .read<UserProvider>()
                              .updateProfileVisibility(!isPublic),
                        ),
                      ],
                    ),
                    ArahSettingsSection(
                      title: 'Safety',
                      children: [
                        ArahSettingsRow(
                          icon: Icons.block_outlined,
                          title: 'Blocked Users',
                          subtitle: blockedCount == 0
                              ? "Manage people you've blocked"
                              : '$blockedCount blocked',
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const BlockedUsersScreen(),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: MT.s16),
                    ArahSettingsSection(
                      title: 'Danger Zone',
                      titleColor: MT.error,
                      children: [
                        ArahSettingsRow(
                          icon: Icons.delete_forever_outlined,
                          title: 'Delete Account',
                          subtitle: 'Permanently remove your account and data',
                          destructive: true,
                          onTap: () => _showDeleteAccountDialog(context),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showDeleteAccountDialog(BuildContext context) {
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final userProvider = context.read<UserProvider>();
    final notificationProvider = context.read<NotificationProvider>();

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'Delete Account',
          style: MT.title.copyWith(color: MT.error),
        ),
        content: const Text(
          'This action is permanent and cannot be undone. All your data, '
          'tasks, and messages will be deleted.',
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            style: TextButton.styleFrom(foregroundColor: MT.textSecondary),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.pop(ctx);
              try {
                await _authService.deleteAccount();
                userProvider.clearUser();
                notificationProvider.stop();
                if (!navigator.mounted) return;
                navigator.pushAndRemoveUntil(
                  MaterialPageRoute(builder: (_) => const LoginScreen()),
                  (route) => false,
                );
              } catch (e) {
                messenger.showSnackBar(
                  SnackBar(
                    content: Text(
                      'Could not delete account. Please re-login and try '
                      'again. Error: $e',
                    ),
                  ),
                );
              }
            },
            style: FilledButton.styleFrom(
              backgroundColor: MT.error,
              foregroundColor: MT.bg,
              minimumSize: const Size(0, 44),
              textStyle: const TextStyle(
                fontFamily: MT.font,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text('Delete Forever'),
          ),
        ],
      ),
    );
  }
}
