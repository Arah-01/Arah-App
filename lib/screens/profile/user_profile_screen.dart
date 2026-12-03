import 'dart:io';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../app/theme/midnight_scope.dart';
import '../../app/theme/midnight_teal.dart';
import '../../app/widgets/bottom_nav_bar.dart';
import '../../app/widgets/brand/arah_motion.dart';
import '../../provider/order_provider.dart';
import '../../provider/user_provider.dart';
import '../orders/my_orders_screen.dart';
import 'edit_profile_screen.dart';
import 'profile_image_viewer.dart';
import 'settings_screen.dart';

/// ARAH Profile screen — Midnight Teal, editorial layout.
///
/// Every value comes from the existing [UserProvider] / [OrderProvider], and
/// a section is rendered only when it has something real to show. The cover
/// photo is chosen by the user ([UserProvider.pickAndUploadCover]).
///
///   1. Header      — user-chosen cover, round avatar, name, @username,
///                    role · age · country
///   2. Stats band  — completed, active orders, rating
///   3. Completion  — only while the profile is incomplete
///   4. About, Details, Skills
///   5. Performance — trust score, response rate, avg. completion
///   6. Links       — portfolio, GitHub, LinkedIn
///
/// Editing, profile-photo upload, image viewer and bottom-nav routing are the
/// existing flows, unchanged.
class UserProfileScreen extends StatefulWidget {
  final bool isSeller;
  const UserProfileScreen({super.key, this.isSeller = false});

  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen> {
  static const double _hPad = 24;
  static const double _maxWidth = 640;

  @override
  void initState() {
    super.initState();
    // Refresh system-generated stats every time the Profile tab is opened.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<UserProvider>().loadStats();
    });
  }

  // ─── Actions (existing flows) ──────────────────────────────────────────

  void _goToEditProfile(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const EditProfileScreen()),
    );
  }

  void _goToSettings(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const SettingsScreen()),
    );
  }

  void _goToOrders(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
          builder: (_) => MyOrdersScreen(isSeller: widget.isSeller)),
    );
  }

  void _showPickerOptions(BuildContext context, {bool cover = false}) {
    final userProvider = context.read<UserProvider>();
    final messenger = ScaffoldMessenger.of(context);

    Future<void> pick(ImageSource source) async {
      if (!cover) {
        userProvider.pickAndUploadImage(source);
        return;
      }
      final ok = await userProvider.pickAndUploadCover(source);
      if (!ok) {
        messenger.showSnackBar(
          SnackBar(
            backgroundColor: MT.elevated,
            behavior: SnackBarBehavior.floating,
            content: Text('Could not update your cover photo',
                style: MT.body.copyWith(color: MT.text, fontSize: 14)),
          ),
        );
      }
    }

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: MT.card,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (cover)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text('Cover photo', style: MT.title),
                    ),
                  ),
                _SheetTile(
                  icon: Icons.photo_library_outlined,
                  label: 'Photo gallery',
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    pick(ImageSource.gallery);
                  },
                ),
                _SheetTile(
                  icon: Icons.photo_camera_outlined,
                  label: 'Camera',
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    pick(ImageSource.camera);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _openAvatar(
    BuildContext context, {
    required File? profileImage,
    required String? photoUrl,
  }) {
    final hasImage =
        profileImage != null || (photoUrl != null && photoUrl.isNotEmpty);
    if (!hasImage) {
      _showPickerOptions(context);
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ProfileImageViewer(
          profileImage: profileImage,
          photoUrl: photoUrl,
          onChangePhoto: () => _showPickerOptions(context),
        ),
      ),
    );
  }

  Future<void> _openLink(String url) async {
    if (url.isEmpty) return;
    final uri = Uri.tryParse(url.startsWith('http') ? url : 'https://$url');
    if (uri == null) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: MT.elevated,
          behavior: SnackBarBehavior.floating,
          content: Text('Could not open link',
              style: MT.body.copyWith(color: MT.text, fontSize: 14)),
        ),
      );
    }
  }

  // ─── Formatting helpers ────────────────────────────────────────────────

  /// Friendly duration. Callers only pass a non-null value.
  String _formatCompletionTime(double minutes) {
    if (minutes < 60) return '${minutes.round()}m';
    final hours = minutes / 60;
    if (hours < 24) return '${hours.toStringAsFixed(hours < 10 ? 1 : 0)}h';
    return '${(hours / 24).toStringAsFixed(1)}d';
  }

  String _formatResponseRate(double rate) => '${(rate * 100).round()}%';

  String _roleLabel(String role) => role == 'Both' ? 'Buyer & Seller' : role;

  String _prettyUrl(String url) {
    var s = url.trim().replaceFirst(RegExp(r'^https?://'), '');
    s = s.replaceFirst(RegExp(r'^www\.'), '');
    if (s.endsWith('/')) s = s.substring(0, s.length - 1);
    return s;
  }

  // ─── Build ─────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: MTScope.theme,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: MT.overlay,
        child: Scaffold(
          backgroundColor: MT.bg,
          bottomNavigationBar: ArahBottomNavBar(
            currentIndex: 3,
            isSeller: widget.isSeller,
            midnight: true,
          ),
          body: Builder(builder: _buildBody),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    final p = context.watch<UserProvider>();
    final activeOrders =
        context.select<OrderProvider, int>((o) => o.activeOrders.length);

    final bio = p.bio.trim();
    final college = p.collegeName.trim();
    final experience = p.experienceLevel.trim();
    final skills = p.skills.where((s) => s.trim().isNotEmpty).toList();

    final links = <_LinkData>[
      if (p.portfolioUrl.trim().isNotEmpty)
        _LinkData(Icons.language_rounded, 'Portfolio', p.portfolioUrl.trim()),
      if (p.githubUrl.trim().isNotEmpty)
        _LinkData(Icons.code_rounded, 'GitHub', p.githubUrl.trim()),
      if (p.linkedinUrl.trim().isNotEmpty)
        _LinkData(
            Icons.business_center_outlined, 'LinkedIn', p.linkedinUrl.trim()),
    ];

    final headline = <_StatData>[
      _StatData(value: '${p.tasksCompleted}', label: 'Completed'),
      _StatData(
        value: '$activeOrders',
        label: 'Active',
        onTap: () => _goToOrders(context),
      ),
      if (p.ratingCount > 0)
        _StatData(
          value: p.avgRating.toStringAsFixed(1),
          label: p.ratingCount == 1 ? '1 rating' : '${p.ratingCount} ratings',
          star: true,
        ),
    ];

    final performance = <_LedgerData>[
      if (p.trustScore > 0) _LedgerData('Trust score', '${p.trustScore}'),
      if (p.responseRate != null)
        _LedgerData('Response rate', _formatResponseRate(p.responseRate!)),
      if (p.avgCompletionTimeMinutes != null)
        _LedgerData('Avg. completion',
            _formatCompletionTime(p.avgCompletionTimeMinutes!)),
    ];

    final sections = <Widget>[
      _StatsBand(items: headline),
      if (p.profileCompletion < 1.0)
        _CompletionRow(
          progress: p.profileCompletion,
          missing: p.missingProfileFields,
          onTap: () => _goToEditProfile(context),
        ),
      if (bio.isNotEmpty)
        _Section(
          title: 'About',
          child: Text(bio, style: MT.body.copyWith(height: 1.65)),
        ),
      if (college.isNotEmpty || experience.isNotEmpty)
        _Section(
          title: 'Details',
          child: _Ledger(rows: [
            if (college.isNotEmpty) _LedgerData('College', college),
            if (experience.isNotEmpty) _LedgerData('Experience', experience),
          ]),
        ),
      if (skills.isNotEmpty)
        _Section(
          title: 'Skills',
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [for (final s in skills) _SkillChip(label: s)],
          ),
        ),
      if (performance.isNotEmpty)
        _Section(
          title: 'Performance',
          child: _Ledger(rows: performance),
        ),
      if (links.isNotEmpty)
        _Section(
          title: 'Links',
          child: _LinkList(
            links: links,
            display: _prettyUrl,
            onOpen: _openLink,
          ),
        ),
    ];

    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(0, -0.8),
          radius: 1.1,
          colors: [MT.bgGlow, MT.bg],
        ),
      ),
      child: SafeArea(
      top: false,
      bottom: false,
      child: RefreshIndicator(
        color: MT.champagne,
        backgroundColor: MT.elevated,
        onRefresh: () => context.read<UserProvider>().loadStats(),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _maxWidth),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Reveal(index: 0, child: _buildIdentity(context, p)),
                  for (var i = 0; i < sections.length; i++)
                    _Reveal(
                      index: i + 1,
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                            _hPad, i == 0 ? 28 : 32, _hPad, 0),
                        child: sections[i],
                      ),
                    ),
                  const SizedBox(height: 48),
                ],
              ),
            ),
          ),
        ),
      ),
      ),
    );
  }

  // ─── Header: user-chosen cover, round portrait straddling its edge ─────

  Widget _buildIdentity(BuildContext context, UserProvider p) {
    final name = p.name.trim();
    final username = p.username.trim();
    final displayName =
        name.isNotEmpty ? name : (username.isNotEmpty ? username : 'Your name');
    final age = p.age;
    final country = p.country.trim();

    final topInset = MediaQuery.paddingOf(context).top;
    final w = MediaQuery.sizeOf(context).width;
    const double barH = 52;
    final double coverH = topInset + (w * 0.52).clamp(176.0, 236.0);
    final double avatarSize = (w * 0.28).clamp(96.0, 116.0);
    const double ring = 5;
    final double avatarOuter = avatarSize + ring * 2 + 2.6;
    final double half = avatarOuter / 2;

    final file = p.profileImageFile;
    final url = p.photoUrl;
    final hasImage = file != null || (url != null && url.isNotEmpty);
    final ImageProvider? image = file != null
        ? FileImage(file)
        : (url != null && url.isNotEmpty ? NetworkImage(url) : null);

    final coverFile = p.coverImageFile;
    final coverUrl = p.coverUrl;
    final ImageProvider? cover = coverFile != null
        ? FileImage(coverFile)
        : (coverUrl != null && coverUrl.isNotEmpty
            ? NetworkImage(coverUrl)
            : null);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: coverH + half,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // Cover
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: coverH,
                child: _buildCover(
                  context,
                  cover: cover,
                  topPad: topInset + barH,
                  bottomPad: half + 10,
                ),
              ),
              // Top bar (over the cover)
              Positioned(
                top: topInset,
                left: 0,
                right: 0,
                height: barH,
                child: _buildTopBar(context, p.isLoadingStats),
              ),
              // Edit / add cover
              Positioned(
                right: _hPad,
                top: coverH - 36 - 14,
                child: _CoverButton(
                  hasCover: cover != null,
                  busy: p.isUploadingCover,
                  onTap: () => _showPickerOptions(context, cover: true),
                ),
              ),
              // Portrait straddling the cover's bottom edge
              Positioned(
                top: coverH - half,
                left: 0,
                right: 0,
                child: Center(
                  child: _buildAvatar(
                    context,
                    image: image,
                    hasImage: hasImage,
                    name: displayName,
                    size: avatarSize,
                    ring: ring,
                    outer: avatarOuter,
                    file: file,
                    url: url,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: _hPad),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  displayName,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: MT.display.copyWith(fontSize: 26),
                ),
              ),
              // Earned badge — existing rule (showVerifiedBadge).
              if (p.showVerifiedBadge) ...[
                const SizedBox(width: 7),
                const Icon(Icons.verified_rounded, color: MT.sage, size: 21),
              ],
            ],
          ),
        ),
        if (username.isNotEmpty) ...[
          const SizedBox(height: 3),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: _hPad),
            child: Text('@$username',
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: MT.caption.copyWith(fontSize: 14)),
          ),
        ],
        const SizedBox(height: 18),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: _hPad),
          child: Center(
            child: _InfoCapsule(
              segments: [
                _CapsuleSegment(
                    Icons.workspace_premium_outlined, _roleLabel(p.role),
                    accent: true),
                if (age != null) _CapsuleSegment(Icons.cake_outlined, '$age'),
                if (country.isNotEmpty)
                  _CapsuleSegment(Icons.location_on_outlined, country),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// Full-width cover with rounded bottom corners. Shows the photo the user
  /// chose; with none it is a calm teal panel (tap to add one).
  Widget _buildCover(
    BuildContext context, {
    required ImageProvider? cover,
    required double topPad,
    required double bottomPad,
  }) {
    final Widget placeholder = ArahPressable(
      onTap: () => _showPickerOptions(context, cover: true),
      semanticLabel: 'Add cover photo',
      child: Stack(
        fit: StackFit.expand,
        children: [
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [MT.elevated, MT.card],
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.only(top: topPad, bottom: bottomPad),
            child: Center(
              child: Icon(Icons.landscape_outlined,
                  size: 38, color: MT.sage.withValues(alpha: 0.35)),
            ),
          ),
        ],
      ),
    );

    final Widget content = cover == null
        ? placeholder
        : Stack(
            fit: StackFit.expand,
            children: [
              Image(
                image: cover,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => placeholder,
              ),
              // Darkens the top so the controls are always readable.
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.5),
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.25),
                    ],
                    stops: const [0.0, 0.45, 1.0],
                  ),
                ),
              ),
            ],
          );

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(32)),
      child: content,
    );
  }

  Widget _buildTopBar(BuildContext context, bool loading) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(_hPad, 0, 14, 0),
      child: Row(
        children: [
          Text('PROFILE',
              style: MT.caption.copyWith(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 2.2,
                  color: MT.text)),
          const SizedBox(width: 10),
          AnimatedOpacity(
            opacity: loading ? 1 : 0,
            duration: arahDuration(context, 200),
            child: const SizedBox(
              width: 12,
              height: 12,
              child: CircularProgressIndicator(strokeWidth: 1.8),
            ),
          ),
          const Spacer(),
          ArahPressable(
            onTap: () => _goToSettings(context),
            color: MT.bg.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(999),
            side: BorderSide(color: MT.text.withValues(alpha: 0.18)),
            semanticLabel: 'Settings',
            child: const SizedBox(
              width: 42,
              height: 42,
              child: Icon(CupertinoIcons.gear_alt, color: MT.text, size: 20),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAvatar(
    BuildContext context, {
    required ImageProvider? image,
    required bool hasImage,
    required String name,
    required double size,
    required double ring,
    required double outer,
    required File? file,
    required String? url,
  }) {
    Widget initialFace() {
      final initial = name.isNotEmpty ? name[0].toUpperCase() : 'A';
      return Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        color: MT.elevated,
        child: Text(initial,
            style: MT.display.copyWith(fontSize: size * 0.42, color: MT.text)),
      );
    }

    final Widget face = image == null
        ? initialFace()
        : Image(
            image: image,
            width: size,
            height: size,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => initialFace(),
          );

    final double badgeInset = outer * 0.146 - 17 + 2;

    return SizedBox(
      width: outer,
      height: outer,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: ArahPressable(
              onTap: () =>
                  _openAvatar(context, profileImage: file, photoUrl: url),
              borderRadius: BorderRadius.circular(999),
              semanticLabel:
                  hasImage ? 'View profile photo' : 'Add profile photo',
              child: Container(
                padding: EdgeInsets.all(ring),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: MT.card,
                  border: Border.all(
                      color: MT.champagne.withValues(alpha: 0.75), width: 1.3),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.28),
                      blurRadius: 22,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Hero(
                  tag: 'profile_photo',
                  child: ClipOval(child: face),
                ),
              ),
            ),
          ),
          Positioned(
            right: badgeInset,
            bottom: badgeInset,
            child: ArahPressable(
              onTap: () => _showPickerOptions(context),
              color: MT.elevated,
              borderRadius: BorderRadius.circular(999),
              side: BorderSide(color: MT.champagne.withValues(alpha: 0.65)),
              semanticLabel: 'Change profile photo',
              child: const SizedBox(
                width: 34,
                height: 34,
                child: Icon(Icons.photo_camera_outlined,
                    size: 16, color: MT.champagne),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════
// Small presentational widgets (private to this screen)
// ═══════════════════════════════════════════════════════════════════════

/// Fade + slight rise on first build, staggered by [index]. Instant under
/// reduced motion.
class _Reveal extends StatelessWidget {
  final int index;
  final Widget child;
  const _Reveal({required this.index, required this.child});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: arahDuration(context, 320 + index.clamp(0, 6) * 60),
      curve: Curves.easeOutCubic,
      builder: (context, v, child) => Opacity(
        opacity: v,
        child: Transform.translate(
            offset: Offset(0, (1 - v) * 12), child: child),
      ),
      child: child,
    );
  }
}

/// Small champagne caption followed by a hairline that fills the row.
class _Section extends StatelessWidget {
  final String title;
  final Widget child;
  const _Section({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Row(
            children: [
              Text(
                title.toUpperCase(),
                style: MT.caption.copyWith(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.8,
                  color: MT.champagne,
                ),
              ),
              const SizedBox(width: 14),
              const Expanded(child: Divider(height: 1, color: MT.border)),
            ],
          ),
        ),
        child,
      ],
    );
  }
}

/// Small glass pill on the cover to add or change the cover photo.
class _CoverButton extends StatelessWidget {
  final bool hasCover;
  final bool busy;
  final VoidCallback onTap;
  const _CoverButton(
      {required this.hasCover, required this.busy, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return ArahPressable(
      onTap: busy ? null : onTap,
      color: MT.bg.withValues(alpha: 0.55),
      borderRadius: BorderRadius.circular(999),
      side: BorderSide(color: MT.text.withValues(alpha: 0.2)),
      semanticLabel: hasCover ? 'Edit cover photo' : 'Add cover photo',
      child: SizedBox(
        height: 36,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (busy)
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 1.8),
                )
              else
                const Icon(Icons.photo_camera_outlined,
                    size: 16, color: MT.text),
              const SizedBox(width: 7),
              Text(hasCover ? 'Edit cover' : 'Add cover',
                  style: MT.label.copyWith(fontSize: 12.5)),
            ],
          ),
        ),
      ),
    );
  }
}

class _CapsuleSegment {
  final IconData icon;
  final String label;
  final bool accent;
  const _CapsuleSegment(this.icon, this.label, {this.accent = false});
}

/// One tidy capsule holding role · age · country, split by hairlines.
/// Segments shrink with ellipsis, so it never overflows on narrow screens.
class _InfoCapsule extends StatelessWidget {
  final List<_CapsuleSegment> segments;
  const _InfoCapsule({required this.segments});

  @override
  Widget build(BuildContext context) {
    final cells = <Widget>[];
    for (var i = 0; i < segments.length; i++) {
      final seg = segments[i];
      if (i > 0) {
        cells.add(Container(
          width: 1,
          height: 16,
          margin: const EdgeInsets.symmetric(horizontal: 12),
          color: MT.border,
        ));
      }
      final color = seg.accent ? MT.champagne : MT.textSecondary;
      cells.add(Flexible(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(seg.icon, size: 16, color: color),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                seg.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: MT.label.copyWith(
                  fontSize: 13,
                  fontWeight: seg.accent ? FontWeight.w600 : FontWeight.w500,
                  color: seg.accent ? MT.champagne : MT.text,
                ),
              ),
            ),
          ],
        ),
      ));
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      decoration: BoxDecoration(
        color: MT.card.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: MT.border),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: cells),
    );
  }
}

class _StatData {
  final String value;
  final String label;
  final bool star;
  final VoidCallback? onTap;
  const _StatData(
      {required this.value, required this.label, this.star = false, this.onTap});
}

/// Headline numbers in one open band between two hairlines.
class _StatsBand extends StatelessWidget {
  final List<_StatData> items;
  const _StatsBand({required this.items});

  @override
  Widget build(BuildContext context) {
    final cells = <Widget>[];
    for (var i = 0; i < items.length; i++) {
      if (i > 0) cells.add(const VerticalDivider(width: 1, color: MT.border));
      cells.add(Expanded(child: _StatCell(data: items[i])));
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [MT.elevated.withValues(alpha: 0.45), MT.card.withValues(alpha: 0.15)],
        ),
        border: const Border.symmetric(
          horizontal: BorderSide(color: MT.border),
        ),
      ),
      child: IntrinsicHeight(child: Row(children: cells)),
    );
  }
}

class _StatCell extends StatelessWidget {
  final _StatData data;
  const _StatCell({required this.data});

  @override
  Widget build(BuildContext context) {
    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 20),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (data.star) ...[
                const Icon(Icons.star_rounded, size: 20, color: MT.champagne),
                const SizedBox(width: 3),
              ],
              Flexible(
                child: Text(
                  data.value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: MT.display.copyWith(fontSize: 28),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            data.label.toUpperCase(),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: MT.caption.copyWith(
                fontSize: 10.5, letterSpacing: 1.1, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
    if (data.onTap == null) return content;
    return Semantics(
      button: true,
      label: '${data.value} ${data.label}. Open orders',
      excludeSemantics: true,
      child: InkWell(onTap: data.onTap, child: content),
    );
  }
}

class _LedgerData {
  final String label;
  final String value;
  const _LedgerData(this.label, this.value);
}

/// Label on the left, value on the right, hairline between rows.
class _Ledger extends StatelessWidget {
  final List<_LedgerData> rows;
  const _Ledger({required this.rows});

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];
    for (var i = 0; i < rows.length; i++) {
      if (i > 0) children.add(const Divider(height: 1, color: MT.border));
      children.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 15),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(rows[i].label, style: MT.caption.copyWith(fontSize: 13.5)),
              const SizedBox(width: 20),
              Expanded(
                child: Text(
                  rows[i].value,
                  textAlign: TextAlign.right,
                  style: MT.label.copyWith(fontSize: 14.5, height: 1.4),
                ),
              ),
            ],
          ),
        ),
      );
    }
    return Column(children: children);
  }
}

class _LinkData {
  final IconData icon;
  final String title;
  final String url;
  const _LinkData(this.icon, this.title, this.url);
}

class _LinkList extends StatelessWidget {
  final List<_LinkData> links;
  final String Function(String) display;
  final Future<void> Function(String) onOpen;
  const _LinkList(
      {required this.links, required this.display, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];
    for (var i = 0; i < links.length; i++) {
      if (i > 0) children.add(const Divider(height: 1, color: MT.border));
      final l = links[i];
      final shown = display(l.url);
      children.add(
        Semantics(
          button: true,
          label: '${l.title}, $shown',
          excludeSemantics: true,
          child: InkWell(
            onTap: () => onOpen(l.url),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 15),
              child: Row(
                children: [
                  Icon(l.icon, size: 20, color: MT.sage),
                  const SizedBox(width: 14),
                  Text(l.title, style: MT.label.copyWith(fontSize: 14.5)),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Text(
                      shown,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.right,
                      style: MT.caption,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Icon(Icons.north_east_rounded,
                      size: 16, color: MT.textSecondary),
                ],
              ),
            ),
          ),
        ),
      );
    }
    return Column(children: children);
  }
}

class _SkillChip extends StatelessWidget {
  final String label;
  const _SkillChip({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: MT.champagne.withValues(alpha: 0.35)),
      ),
      child: Text(label, style: MT.label.copyWith(fontSize: 13)),
    );
  }
}

class _CompletionRow extends StatelessWidget {
  final double progress;
  final List<String> missing;
  final VoidCallback onTap;
  const _CompletionRow(
      {required this.progress, required this.missing, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final pct = (progress * 100).round();
    final hint = missing.isEmpty
        ? 'Add links and a photo to finish your profile'
        : 'Add: ${missing.take(3).join(', ')}';
    return ArahPressable(
      onTap: onTap,
      borderRadius: BorderRadius.circular(MT.radiusCard),
      side: const BorderSide(color: MT.border),
      semanticLabel: 'Profile $pct percent complete. $hint',
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text('Profile $pct% complete',
                      style: MT.label.copyWith(fontSize: 14)),
                ),
                Text('Continue',
                    style: MT.caption.copyWith(color: MT.champagne)),
                const SizedBox(width: 2),
                const Icon(Icons.chevron_right_rounded,
                    size: 18, color: MT.champagne),
              ],
            ),
            const SizedBox(height: 12),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: progress.clamp(0.0, 1.0)),
              duration: arahDuration(context, 700),
              curve: Curves.easeOutCubic,
              builder: (context, v, _) => ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: v,
                  minHeight: 3,
                  backgroundColor: MT.border,
                  valueColor: const AlwaysStoppedAnimation<Color>(MT.champagne),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(hint, style: MT.caption),
          ],
        ),
      ),
    );
  }
}

class _SheetTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _SheetTile(
      {required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      leading: Icon(icon, color: MT.sage),
      title: Text(label, style: MT.label.copyWith(fontSize: 15)),
      onTap: onTap,
    );
  }
}