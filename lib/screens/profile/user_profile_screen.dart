import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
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

/// ARAH Profile screen — Midnight Teal redesign.
///
/// UI only. Every value comes from the existing [UserProvider] /
/// [OrderProvider] / the user's `ratings` subcollection, and a section is
/// rendered only when it has something real to show:
///
///   1. Header   — avatar, name, @username, role, age · country, Edit Profile
///   2. About    — bio
///   3. Details  — college, experience level
///   4. Skills
///   5. Overview — completed / active orders, rating, trust score,
///                 response rate, avg. completion time (system-generated)
///   6. Links    — portfolio, GitHub, LinkedIn
///   7. Reviews
///
/// Settings stays in the top bar. Editing, photo upload, image viewer and
/// bottom-nav routing are the existing flows, unchanged.
class UserProfileScreen extends StatefulWidget {
  final bool isSeller;
  const UserProfileScreen({super.key, this.isSeller = false});

  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen> {
  static const int _reviewPreviewCount = 3;
  static const double _hPad = 24;

  bool _showAllReviews = false;

  // Cached so rebuilds (provider updates) don't open a new Firestore
  // listener every time.
  String? _streamUid;
  Stream<QuerySnapshot<Map<String, dynamic>>>? _ratingsStream;

  Stream<QuerySnapshot<Map<String, dynamic>>> _ratingsFor(String uid) {
    if (_ratingsStream == null || _streamUid != uid) {
      _streamUid = uid;
      _ratingsStream = FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('ratings')
          .orderBy('createdAt', descending: true)
          .snapshots();
    }
    return _ratingsStream!;
  }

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

  void _showPickerOptions(BuildContext context) {
    final userProvider = context.read<UserProvider>();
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
                _SheetTile(
                  icon: Icons.photo_library_outlined,
                  label: 'Photo gallery',
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    userProvider.pickAndUploadImage(ImageSource.gallery);
                  },
                ),
                _SheetTile(
                  icon: Icons.photo_camera_outlined,
                  label: 'Camera',
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    userProvider.pickAndUploadImage(ImageSource.camera);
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

  String _formatDate(dynamic ts) {
    if (ts is! Timestamp) return '';
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    final d = ts.toDate();
    return '${months[d.month - 1]} ${d.day}, ${d.year}';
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

    final stats = <_StatData>[
      _StatData(value: '${p.tasksCompleted}', label: 'Completed'),
      _StatData(
        value: '$activeOrders',
        label: 'Active orders',
        onTap: () => _goToOrders(context),
      ),
      if (p.ratingCount > 0)
        _StatData(
          value: p.avgRating.toStringAsFixed(1),
          label: p.ratingCount == 1 ? '1 rating' : '${p.ratingCount} ratings',
          star: true,
        ),
      if (p.trustScore > 0)
        _StatData(value: '${p.trustScore}', label: 'Trust score'),
      if (p.responseRate != null)
        _StatData(
            value: _formatResponseRate(p.responseRate!),
            label: 'Response rate'),
      if (p.avgCompletionTimeMinutes != null)
        _StatData(
            value: _formatCompletionTime(p.avgCompletionTimeMinutes!),
            label: 'Avg. completion'),
    ];

    final missing = p.missingProfileFields;
    final showCompletion = p.profileCompletion < 1.0;

    final sections = <Widget>[
      if (bio.isNotEmpty)
        _Section(
          title: 'About',
          child: Text(bio, style: MT.body.copyWith(height: 1.6)),
        ),
      if (college.isNotEmpty || experience.isNotEmpty)
        _Section(
          title: 'Details',
          child: _GroupCard(children: [
            if (college.isNotEmpty)
              _InfoRow(
                  icon: Icons.school_outlined, label: 'College', value: college),
            if (experience.isNotEmpty)
              _InfoRow(
                  icon: Icons.trending_up_rounded,
                  label: 'Experience',
                  value: experience),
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
      _Section(
        title: 'Overview',
        trailing: p.isLoadingStats
            ? const SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : null,
        child: _StatsCard(items: stats),
      ),
      if (showCompletion)
        _CompletionRow(
          progress: p.profileCompletion,
          missing: missing,
          onTap: () => _goToEditProfile(context),
        ),
      if (links.isNotEmpty)
        _Section(
          title: 'Links',
          child: _GroupCard(children: [
            for (final l in links)
              _LinkRow(
                data: l,
                display: _prettyUrl(l.url),
                onTap: () => _openLink(l.url),
              ),
          ]),
        ),
      if (p.uid.isNotEmpty) _buildReviews(p.uid),
    ];

    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(0, -1.1),
          radius: 1.0,
          colors: [Color(0xFF0F3A3D), MT.bg],
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: MT.champagne,
          backgroundColor: MT.elevated,
          onRefresh: () => context.read<UserProvider>().loadStats(),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: arahDuration(context, 320),
              curve: Curves.easeOut,
              builder: (context, v, child) => Opacity(
                opacity: v,
                child: Transform.translate(
                    offset: Offset(0, (1 - v) * 8), child: child),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildTopBar(context),
                  _buildHeader(context, p),
                  for (final s in sections)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(_hPad, 28, _hPad, 0),
                      child: s,
                    ),
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(_hPad, 8, 12, 0),
      child: Row(
        children: [
          Expanded(child: Text('Profile', style: MT.title)),
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(CupertinoIcons.gear_alt,
                color: MT.textSecondary, size: 22),
            onPressed: () => _goToSettings(context),
          ),
        ],
      ),
    );
  }

  // ─── Header ────────────────────────────────────────────────────────────

  Widget _buildHeader(BuildContext context, UserProvider p) {
    final name = p.name.trim();
    final username = p.username.trim();
    final displayName =
        name.isNotEmpty ? name : (username.isNotEmpty ? username : 'Your name');
    final age = p.age;
    final country = p.country.trim();

    return Padding(
      padding: const EdgeInsets.fromLTRB(_hPad, 16, _hPad, 0),
      child: Column(
        children: [
          _buildAvatar(context, p, displayName),
          const SizedBox(height: 16),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  displayName,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: MT.display.copyWith(fontSize: 24),
                ),
              ),
              // Earned badge — existing rule (UserProvider.showVerifiedBadge).
              if (p.showVerifiedBadge) ...[
                const SizedBox(width: 6),
                const Icon(Icons.verified_rounded, color: MT.sage, size: 20),
              ],
            ],
          ),
          if (username.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text('@$username', style: MT.caption.copyWith(fontSize: 13.5)),
          ],
          const SizedBox(height: 12),
          _Pill(label: _roleLabel(p.role)),
          if (age != null || country.isNotEmpty) ...[
            const SizedBox(height: 12),
            _buildMeta(age, country),
          ],
          const SizedBox(height: 20),
          _EditButton(onTap: () => _goToEditProfile(context)),
        ],
      ),
    );
  }

  Widget _buildMeta(int? age, String country) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (age != null) Text('Age $age', style: MT.caption),
        if (age != null && country.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text('·', style: MT.caption),
          ),
        if (country.isNotEmpty)
          Flexible(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.location_on_outlined,
                    size: 14, color: MT.textSecondary),
                const SizedBox(width: 3),
                Flexible(
                  child: Text(country,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: MT.caption),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildAvatar(BuildContext context, UserProvider p, String name) {
    const double size = 96;
    final file = p.profileImageFile;
    final url = p.photoUrl;
    final hasImage = file != null || (url != null && url.isNotEmpty);

    Widget fallback() {
      final initial = name.isNotEmpty ? name[0].toUpperCase() : 'A';
      return Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        color: MT.elevated,
        child: Text(initial,
            style: MT.display.copyWith(fontSize: 38, color: MT.text)),
      );
    }

    final Widget face = !hasImage
        ? fallback()
        : Image(
            image: file != null
                ? FileImage(file) as ImageProvider
                : NetworkImage(url!),
            width: size,
            height: size,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => fallback(),
          );

    return Semantics(
      button: true,
      label: hasImage ? 'View profile photo' : 'Add profile photo',
      child: GestureDetector(
        onTap: () =>
            _openAvatar(context, profileImage: file, photoUrl: url),
        child: SizedBox(
          width: size + 14,
          height: size + 14,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                      color: MT.champagne.withOpacity(0.55), width: 1.5),
                ),
                child: Hero(
                  tag: 'profile_photo',
                  child: ClipOval(child: face),
                ),
              ),
              Positioned(
                right: 0,
                bottom: 2,
                child: GestureDetector(
                  onTap: () => _showPickerOptions(context),
                  child: Semantics(
                    button: true,
                    label: 'Change profile photo',
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: MT.elevated,
                        shape: BoxShape.circle,
                        border: Border.all(color: MT.bg, width: 2),
                      ),
                      child: const Icon(Icons.photo_camera_outlined,
                          size: 15, color: MT.sage),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ─── Reviews ───────────────────────────────────────────────────────────

  Widget _buildReviews(String uid) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _ratingsFor(uid),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _Section(
            title: 'Reviews',
            child: Text('Unable to load reviews.', style: MT.caption),
          );
        }
        if (!snapshot.hasData) return const SizedBox.shrink();

        final reviews = snapshot.data!.docs.map((d) => d.data()).where((d) {
          final rating = (d['rating'] as num?)?.toDouble() ?? 0;
          final text = (d['reviewText'] as String? ?? '').trim();
          return rating > 0 || text.isNotEmpty;
        }).toList();
        if (reviews.isEmpty) return const SizedBox.shrink();

        final visible = _showAllReviews
            ? reviews
            : reviews.take(_reviewPreviewCount).toList();
        final canToggle = reviews.length > _reviewPreviewCount;

        return _Section(
          title: 'Reviews',
          trailing: Text('${reviews.length}', style: MT.caption),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _GroupCard(children: [
                for (final r in visible)
                  _ReviewRow(
                    rating: (r['rating'] as num?)?.toDouble() ?? 0,
                    text: (r['reviewText'] as String? ?? '').trim(),
                    date: _formatDate(r['createdAt']),
                  ),
              ]),
              if (canToggle)
                Align(
                  alignment: Alignment.center,
                  child: TextButton(
                    onPressed: () =>
                        setState(() => _showAllReviews = !_showAllReviews),
                    child: Text(_showAllReviews
                        ? 'Show fewer'
                        : 'Show all ${reviews.length}'),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════
// Small presentational widgets (private to this screen)
// ═══════════════════════════════════════════════════════════════════════

class _Section extends StatelessWidget {
  final String title;
  final Widget child;
  final Widget? trailing;
  const _Section({required this.title, required this.child, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 12, left: 2),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  title.toUpperCase(),
                  style: MT.caption.copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.1,
                  ),
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
        ),
        child,
      ],
    );
  }
}

/// One card holding several rows separated by hairlines.
class _GroupCard extends StatelessWidget {
  final List<Widget> children;
  const _GroupCard({required this.children});

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) rows.add(const Divider(height: 1, color: MT.border));
      rows.add(children[i]);
    }
    return Container(
      decoration: BoxDecoration(
        color: MT.card,
        borderRadius: BorderRadius.circular(MT.radiusCard),
        border: Border.all(color: MT.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: rows),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _InfoRow(
      {required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Icon(icon, size: 20, color: MT.sage),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: MT.caption),
                const SizedBox(height: 2),
                Text(value,
                    style: MT.label.copyWith(fontSize: 14.5, height: 1.35)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LinkData {
  final IconData icon;
  final String title;
  final String url;
  const _LinkData(this.icon, this.title, this.url);
}

class _LinkRow extends StatelessWidget {
  final _LinkData data;
  final String display;
  final VoidCallback onTap;
  const _LinkRow(
      {required this.data, required this.display, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Icon(data.icon, size: 20, color: MT.sage),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(data.title,
                      style: MT.label.copyWith(fontSize: 14.5)),
                  const SizedBox(height: 2),
                  Text(display,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: MT.caption),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Icon(Icons.north_east_rounded,
                size: 18, color: MT.textSecondary),
          ],
        ),
      ),
    );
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
        color: MT.card,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: MT.border),
      ),
      child: Text(label, style: MT.label.copyWith(fontSize: 13)),
    );
  }
}

class _Pill extends StatelessWidget {
  final String label;
  const _Pill({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: MT.elevated,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: MT.label.copyWith(
            fontSize: 12.5, color: MT.sage, fontWeight: FontWeight.w600),
      ),
    );
  }
}

class _EditButton extends StatelessWidget {
  final VoidCallback onTap;
  const _EditButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return ArahPressable(
      onTap: onTap,
      color: MT.elevated,
      borderRadius: BorderRadius.circular(MT.radiusButton),
      side: BorderSide(color: MT.champagne.withOpacity(0.45)),
      semanticLabel: 'Edit profile',
      child: SizedBox(
        height: 48,
        width: double.infinity,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.edit_outlined, size: 18, color: MT.champagne),
            const SizedBox(width: 8),
            Text('Edit profile',
                style: MT.button.copyWith(fontSize: 15, color: MT.champagne)),
          ],
        ),
      ),
    );
  }
}

class _StatData {
  final String value;
  final String label;
  final bool star;
  final VoidCallback? onTap;
  const _StatData(
      {required this.value,
      required this.label,
      this.star = false,
      this.onTap});
}

/// All overview numbers in one card, two per row. Items are built only from
/// values that really exist, so the grid grows/shrinks with the data.
class _StatsCard extends StatelessWidget {
  final List<_StatData> items;
  const _StatsCard({required this.items});

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < items.length; i += 2) {
      final a = items[i];
      final b = i + 1 < items.length ? items[i + 1] : null;
      if (rows.isNotEmpty) rows.add(const Divider(height: 1, color: MT.border));
      rows.add(IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: _StatTile(data: a)),
            if (b != null) ...[
              const VerticalDivider(width: 1, color: MT.border),
              Expanded(child: _StatTile(data: b)),
            ] else
              const Expanded(child: SizedBox.shrink()),
          ],
        ),
      ));
    }
    return Container(
      decoration: BoxDecoration(
        color: MT.card,
        borderRadius: BorderRadius.circular(MT.radiusCard),
        border: Border.all(color: MT.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: rows),
    );
  }
}

class _StatTile extends StatelessWidget {
  final _StatData data;
  const _StatTile({required this.data});

  @override
  Widget build(BuildContext context) {
    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (data.star) ...[
                const Icon(Icons.star_rounded, size: 20, color: MT.champagne),
                const SizedBox(width: 4),
              ],
              Flexible(
                child: Text(
                  data.value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: MT.title.copyWith(fontSize: 22),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(data.label, style: MT.caption),
        ],
      ),
    );
    if (data.onTap == null) return content;
    return InkWell(onTap: data.onTap, child: content);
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
      color: MT.card,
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
                const Icon(Icons.chevron_right_rounded,
                    size: 20, color: MT.textSecondary),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: progress.clamp(0.0, 1.0),
                minHeight: 4,
                backgroundColor: MT.border,
                valueColor: const AlwaysStoppedAnimation<Color>(MT.sage),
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

class _ReviewRow extends StatelessWidget {
  final double rating;
  final String text;
  final String date;
  const _ReviewRow(
      {required this.rating, required this.text, required this.date});

  @override
  Widget build(BuildContext context) {
    final full = rating.round().clamp(0, 5);
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (rating > 0)
                Semantics(
                  label: '${rating.toStringAsFixed(1)} out of 5 stars',
                  excludeSemantics: true,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = 0; i < 5; i++)
                        Icon(
                          i < full
                              ? Icons.star_rounded
                              : Icons.star_outline_rounded,
                          size: 16,
                          color: i < full ? MT.champagne : MT.border,
                        ),
                    ],
                  ),
                ),
              const Spacer(),
              if (date.isNotEmpty) Text(date, style: MT.caption),
            ],
          ),
          if (text.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(text, style: MT.body.copyWith(fontSize: 14, height: 1.55)),
          ],
        ],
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
