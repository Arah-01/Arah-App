import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../app/theme/midnight_teal.dart';
import '../../app/widgets/brand/arah_motion.dart';
import '../../app/widgets/brand/arah_ui.dart';
import '../../provider/notification_provider.dart';
import '../../provider/user_provider.dart';
import '../../services/auth_service.dart';
import '../../utils/seller_rules.dart';
import '../auth/login_screen.dart';
import '../home/home_screen.dart';
import '../home/seller_home_screen.dart';
import 'change_password_screen.dart';
import 'contact_us_screen.dart';
import 'edit_profile_screen.dart';
import 'feedback_screen.dart';
import 'notifications_settings_screen.dart';
import 'privacy_policy_screen.dart';
import 'privacy_security_screen.dart';
import 'terms_conditions_screen.dart';

/// Settings — Midnight Teal.
///
/// Every row here navigates to a screen (or runs an action) that already
/// exists in the app. Nothing is a placeholder.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  // Static, same value the screen showed before the redesign.
  static const String _appVersion = 'v1.0.0';

  void _open(BuildContext context, Widget screen) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    final role = context.select<UserProvider, String>((p) => p.role);

    return ArahScaffold(
      body: Column(
        children: [
          const _SettingsHeader(),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                      MT.pageHPadding, MT.s8, MT.pageHPadding, MT.s32),
                  children: [
                    _SettingsSection(
                      title: 'Account & Profile',
                      children: [
                        _SettingsRow(
                          icon: Icons.person_outline_rounded,
                          title: 'Edit Profile',
                          subtitle: 'Name, bio, skills & links',
                          onTap: () => _open(context, const EditProfileScreen()),
                        ),
                        _SettingsRow(
                          icon: Icons.swap_horiz_rounded,
                          title: 'Change Workspace',
                          subtitle: 'Switch between Buyer, Seller or Both',
                          valueChip: role,
                          onTap: () => _showChangeRoleSheet(context),
                        ),
                      ],
                    ),
                    _SettingsSection(
                      title: 'Notifications',
                      children: [
                        _SettingsRow(
                          icon: Icons.notifications_none_rounded,
                          title: 'Notification Preferences',
                          subtitle: 'Choose which alerts you receive',
                          onTap: () => _open(
                              context, const NotificationsSettingsScreen()),
                        ),
                      ],
                    ),
                    _SettingsSection(
                      title: 'Privacy & Security',
                      children: [
                        _SettingsRow(
                          icon: Icons.password_rounded,
                          title: 'Change Password',
                          subtitle: 'Update your account password',
                          onTap: () =>
                              _open(context, const ChangePasswordScreen()),
                        ),
                        _SettingsRow(
                          icon: Icons.lock_outline_rounded,
                          title: 'Privacy & Security',
                          subtitle:
                              'Profile visibility, blocked users, delete account',
                          onTap: () =>
                              _open(context, const PrivacySecurityScreen()),
                        ),
                      ],
                    ),
                    _SettingsSection(
                      title: 'Help & Support',
                      children: [
                        _SettingsRow(
                          icon: Icons.support_agent_rounded,
                          title: 'Contact Us',
                          subtitle: 'Get in touch with our team',
                          onTap: () => _open(context, const ContactUsScreen()),
                        ),
                        _SettingsRow(
                          icon: Icons.feedback_outlined,
                          title: 'Send Feedback',
                          subtitle: 'Help us improve ARAH',
                          onTap: () => _open(context, const FeedbackScreen()),
                        ),
                      ],
                    ),
                    _SettingsSection(
                      title: 'About ARAH',
                      children: [
                        _SettingsRow(
                          icon: Icons.privacy_tip_outlined,
                          title: 'Privacy Policy',
                          onTap: () =>
                              _open(context, const PrivacyPolicyScreen()),
                        ),
                        _SettingsRow(
                          icon: Icons.description_outlined,
                          title: 'Terms & Conditions',
                          onTap: () =>
                              _open(context, const TermsConditionsScreen()),
                        ),
                        const _SettingsRow(
                          icon: Icons.info_outline_rounded,
                          title: 'App Version',
                          trailingText: _appVersion,
                        ),
                      ],
                    ),
                    _SettingsSection(
                      title: 'Session',
                      children: [
                        _SettingsRow(
                          icon: Icons.logout_rounded,
                          title: 'Log Out',
                          destructive: true,
                          onTap: () => _confirmLogout(context),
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

  // ───────────────────────── Change workspace ─────────────────────────────
  // Lets the user switch their account's workspace type (Buyer / Seller /
  // Both) without logging out. Logic is unchanged: UserProvider.updateRole()
  // persists it, then the stack is reset to the matching home screen.
  // Seller / Both stay locked for users who fail SellerRules.
  void _showChangeRoleSheet(BuildContext context) {
    final userProvider = context.read<UserProvider>();
    final eligibility = userProvider.sellerEligibility;
    final canSell = eligibility == SellerEligibility.eligible;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    String selected = userProvider.role;

    const options = [
      _RoleOption('Buyer', 'Buyer - Hire talent',
          'Post tasks and find skilled students.'),
      _RoleOption('Seller', 'Seller - Offer skills',
          'Offer your skills and find freelance tasks.'),
      _RoleOption('Both', 'Both',
          'Hire and work, switch anytime from the home screen.'),
    ];

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: MT.card,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final unchanged = selected == userProvider.role;
            final selectedLocked =
                SellerRules.isSellingRole(selected) && !canSell;

            return SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                MT.pageHPadding,
                MT.s4,
                MT.pageHPadding,
                MediaQuery.of(ctx).viewInsets.bottom + MT.s24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Change Workspace', style: MT.title),
                  const SizedBox(height: MT.s4),
                  const Text(
                    'Switch how you use ARAH. You can change this again anytime.',
                    style: MT.caption,
                  ),
                  if (!canSell) ...[
                    const SizedBox(height: MT.s12),
                    _NoticeBox(message: SellerRules.explanation(eligibility)),
                  ],
                  const SizedBox(height: MT.s16),
                  for (final opt in options)
                    _RoleTile(
                      option: opt,
                      selected: selected == opt.value,
                      locked: SellerRules.isSellingRole(opt.value) && !canSell,
                      onTap: () {
                        final locked =
                            SellerRules.isSellingRole(opt.value) && !canSell;
                        if (locked) {
                          messenger.showSnackBar(
                            SnackBar(
                              content: Text(
                                  SellerRules.explanation(eligibility)),
                            ),
                          );
                          return;
                        }
                        setSheetState(() => selected = opt.value);
                      },
                    ),
                  const SizedBox(height: MT.s8),
                  ArahPrimaryButton(
                    label: 'Save',
                    onPressed: unchanged || selectedLocked
                        ? null
                        : () async {
                            final newRole = selected;
                            Navigator.pop(ctx);
                            try {
                              await userProvider.updateRole(newRole);
                            } catch (e) {
                              messenger.showSnackBar(
                                SnackBar(
                                  content: Text(e
                                      .toString()
                                      .replaceFirst('Exception: ', '')),
                                ),
                              );
                              return;
                            }
                            if (!navigator.mounted) return;
                            navigator.pushAndRemoveUntil(
                              MaterialPageRoute(
                                builder: (_) => newRole == 'Seller'
                                    ? const SellerHomeScreen()
                                    : const BuyerHomeScreen(),
                              ),
                              (route) => false,
                            );
                          },
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // ───────────────────────────── Log out ──────────────────────────────────
  void _confirmLogout(BuildContext context) {
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final userProvider = context.read<UserProvider>();
    final notificationProvider = context.read<NotificationProvider>();

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text(
          'You will need to sign in again to use ARAH.',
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
                await FirebaseAuthService().signOut();
              } catch (e) {
                messenger.showSnackBar(
                  const SnackBar(
                      content: Text('Could not log out. Please try again.')),
                );
                return;
              }
              userProvider.clearUser();
              notificationProvider.stop();
              if (!navigator.mounted) return;
              navigator.pushAndRemoveUntil(
                MaterialPageRoute(builder: (_) => const LoginScreen()),
                (route) => false,
              );
            },
            style: FilledButton.styleFrom(
              backgroundColor: MT.error,
              foregroundColor: MT.bg,
              minimumSize: const Size(0, 44),
              textStyle: const TextStyle(
                  fontFamily: MT.font,
                  fontSize: 14,
                  fontWeight: FontWeight.w600),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text('Log Out'),
          ),
        ],
      ),
    );
  }
}

// ═════════════════════════════ Building blocks ═══════════════════════════

class _SettingsHeader extends StatelessWidget {
  const _SettingsHeader();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(MT.s8, MT.s8, MT.pageHPadding, MT.s8),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Back',
            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
            color: MT.text,
            onPressed: () => Navigator.maybePop(context),
          ),
          const SizedBox(width: MT.s4),
          Semantics(
            header: true,
            child: const Text(
              'Settings',
              style: TextStyle(
                fontFamily: MT.font,
                fontSize: 22,
                fontWeight: FontWeight.w600,
                color: MT.text,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Heading + one grouped card of rows, separated by inset hairlines.
class _SettingsSection extends StatelessWidget {
  final String title;
  final List<Widget> children;
  const _SettingsSection({required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) {
        rows.add(const Padding(
          padding: EdgeInsets.only(left: 70),
          child: Divider(height: 1, thickness: 1, color: MT.border),
        ));
      }
      rows.add(children[i]);
    }

    return Padding(
      padding: const EdgeInsets.only(top: MT.s16, bottom: MT.s8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: MT.s8),
            child: Semantics(
              header: true,
              child: Text(
                title.toUpperCase(),
                style: MT.caption.copyWith(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.1,
                  color: MT.sage,
                ),
              ),
            ),
          ),
          Material(
            color: MT.card,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(MT.radiusCard),
              side: const BorderSide(color: MT.border),
            ),
            child: Column(children: rows),
          ),
        ],
      ),
    );
  }
}

/// One settings row. Tappable rows get a ripple + a tiny press-in scale
/// (via [ArahPressable]); rows without [onTap] are plain information.
class _SettingsRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;

  /// Currently selected value, shown as a champagne pill (e.g. the role).
  final String? valueChip;

  /// Static value text for info rows (e.g. app version).
  final String? trailingText;
  final bool destructive;

  const _SettingsRow({
    required this.icon,
    required this.title,
    this.subtitle,
    this.onTap,
    this.valueChip,
    this.trailingText,
    this.destructive = false,
  });

  @override
  Widget build(BuildContext context) {
    final tappable = onTap != null;
    final accent = destructive ? MT.error : MT.champagne;
    final titleColor = destructive ? MT.error : MT.text;

    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: MT.s16, vertical: 14),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: destructive ? MT.errorBg : MT.elevated.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 20, color: accent),
          ),
          const SizedBox(width: MT.s16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontFamily: MT.font,
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    height: 1.3,
                    color: titleColor,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(subtitle!, style: MT.caption),
                ],
              ],
            ),
          ),
          if (valueChip != null) ...[
            const SizedBox(width: MT.s8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: MT.champagne.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(20),
                border:
                    Border.all(color: MT.champagne.withValues(alpha: 0.45)),
              ),
              child: Text(
                valueChip!,
                style: MT.caption.copyWith(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: MT.champagne,
                ),
              ),
            ),
          ],
          if (trailingText != null) ...[
            const SizedBox(width: MT.s8),
            Text(trailingText!, style: MT.caption.copyWith(color: MT.sage)),
          ],
          if (tappable && !destructive) ...[
            const SizedBox(width: MT.s4),
            const Icon(Icons.chevron_right_rounded,
                size: 22, color: MT.textSecondary),
          ],
        ],
      ),
    );

    if (!tappable) return content;
    return ArahPressable(
      borderRadius: BorderRadius.zero,
      onTap: onTap,
      child: content,
    );
  }
}

class _RoleOption {
  final String value;
  final String title;
  final String desc;
  const _RoleOption(this.value, this.title, this.desc);
}

/// Selectable workspace option. Selected = champagne border, soft champagne
/// fill and a check badge, so the state never relies on colour alone.
class _RoleTile extends StatelessWidget {
  final _RoleOption option;
  final bool selected;
  final bool locked;
  final VoidCallback onTap;
  const _RoleTile({
    required this.option,
    required this.selected,
    required this.locked,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: MT.s12),
      child: Semantics(
        inMutuallyExclusiveGroup: true,
        selected: selected,
        enabled: !locked,
        child: Opacity(
          opacity: locked ? 0.5 : 1,
          child: ArahPressable(
            onTap: onTap,
            borderRadius: BorderRadius.circular(16),
            child: AnimatedContainer(
              duration: arahDuration(context, 180),
              curve: Curves.easeOut,
              padding:
                  const EdgeInsets.symmetric(horizontal: MT.s16, vertical: 14),
              decoration: BoxDecoration(
                color: selected
                    ? MT.champagne.withValues(alpha: 0.10)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: selected ? MT.champagne : MT.border,
                  width: selected ? 1.8 : 1.2,
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          option.title,
                          style: TextStyle(
                            fontFamily: MT.font,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: selected ? MT.champagne : MT.text,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(option.desc, style: MT.caption),
                      ],
                    ),
                  ),
                  const SizedBox(width: MT.s8),
                  if (locked)
                    const Icon(Icons.lock_outline_rounded,
                        size: 18, color: MT.textSecondary)
                  else
                    AnimatedContainer(
                      duration: arahDuration(context, 180),
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: selected ? MT.champagne : Colors.transparent,
                        border: Border.all(
                          color: selected ? MT.champagne : MT.border,
                          width: 1.6,
                        ),
                      ),
                      child: selected
                          ? const Icon(Icons.check_rounded,
                              size: 15, color: MT.bg)
                          : null,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NoticeBox extends StatelessWidget {
  final String message;
  const _NoticeBox({required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(MT.s12),
      decoration: BoxDecoration(
        color: MT.champagne.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: MT.champagne.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline_rounded, size: 18, color: MT.champagne),
          const SizedBox(width: MT.s8),
          Expanded(
            child: Text(message, style: MT.caption.copyWith(color: MT.text)),
          ),
        ],
      ),
    );
  }
}
