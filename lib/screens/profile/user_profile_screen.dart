import 'dart:io';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../app/widgets/long_term_eligibility_card.dart';
import '../orders/order_phase_widgets.dart' show PreviewNotice;
import '../../app/theme/midnight_scope.dart';
import '../../app/theme/midnight_teal.dart';
import '../../app/widgets/bottom_nav_bar.dart';
import '../../app/widgets/brand/arah_motion.dart';
import '../../models/rating_feedback_model.dart';
import '../../provider/order_provider.dart';
import '../../provider/user_provider.dart';
import '../../models/user_model.dart';
import '../../services/firestore_service.dart';
import '../../services/user_stats_service.dart';
import '../chat/chat_screen.dart';
import '../../utils/seller_rules.dart';
import '../orders/my_orders_screen.dart';
import 'edit_profile_screen.dart';
import 'profile_image_viewer.dart';
import 'settings_screen.dart';
import 'widgets/proofprint_widgets.dart';

enum _ProfileTab { projects, reviews, about }

/// ARAH Profile — Proofprint design.
///
/// Layout (top to bottom), matching the approved reference:
///   header (orbiting avatar, name, @handle, bio line, role/level chips)
///   → "Your Proofprint" card (Trust Score seal · feedback · completed tasks)
///   → "Your Skills" card → "Growth Journey" card
///   → Projects / Reviews / About tabs
///   → pinned action bar (My Orders · Edit Profile) above the bottom nav.
///
/// All values come from [UserProvider] / [OrderProvider]; nothing is mocked.
class UserProfileScreen extends StatefulWidget {
  final bool isSeller;

  /// null → the signed-in user's own (editable) profile.
  /// non-null → that member's profile, read-only. Data is loaded with this
  /// user's id, never the signed-in user's.
  final UserModel? user;
  const UserProfileScreen({super.key, this.isSeller = false, this.user});

  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen> {
  static const double _hPad = 20;
  static const double _maxWidth = 640;
  static const List<int> _milestones = [1, 5, 10, 25];

  _ProfileTab _tab = _ProfileTab.projects;
  final GlobalKey _tabsKey = GlobalKey();

  // Only used when viewing another member.
  UserModel? _other;
  List<RatingFeedback> _otherFeedback = const [];
  bool _otherLoadingFeedback = false;
  bool _otherFeedbackFailed = false;
  bool _otherFeedbackLoaded = false;
  bool _openingChat = false;

  /// True when this screen shows someone else's profile (read-only).
  bool get _readOnly {
    final u = widget.user;
    if (u == null) return false;
    final me = context.read<UserProvider>().uid;
    return me.isEmpty || me != u.id;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_readOnly) {
        _reload();
        return;
      }
      final provider = context.read<UserProvider>();
      provider.loadStats();
      provider.loadFeedback();
    });
  }

  Future<void> _reload() {
    if (_readOnly) {
      return Future.wait([_refreshOther(), _loadOtherFeedback()]);
    }
    final provider = context.read<UserProvider>();
    return Future.wait([provider.loadStats(), provider.loadFeedback()]);
  }

  /// Replaces the (possibly partial) search-result model with the member's
  /// current document, fetched by THEIR id.
  Future<void> _refreshOther() async {
    final id = widget.user?.id;
    if (id == null) return;
    try {
      final fresh = await FirestoreService().getUserProfile(id);
      if (!mounted || fresh == null) return;
      setState(() => _other = fresh);
    } catch (_) {
      // Keep showing the search-result data.
    }
  }

  Future<void> _loadOtherFeedback() async {
    final id = widget.user?.id;
    if (id == null) return;
    setState(() {
      _otherLoadingFeedback = true;
      _otherFeedbackFailed = false;
    });
    try {
      final items = await UserStatsService().fetchFeedback(id);
      if (!mounted) return;
      setState(() {
        _otherFeedback = items;
        _otherFeedbackLoaded = true;
        _otherLoadingFeedback = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _otherFeedbackFailed = true;
        _otherFeedbackLoaded = true;
        _otherLoadingFeedback = false;
      });
    }
  }

  Future<void> _openChat() async {
    final other = _other ?? widget.user;
    if (_openingChat || other == null) return;
    final myUid = context.read<UserProvider>().uid;
    if (myUid.isEmpty) return;
    setState(() => _openingChat = true);
    try {
      final chatId =
          await FirestoreService().createOrGetChatRoom(myUid, other.id);
      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChatScreen(
            chatId: chatId,
            otherUserId: other.id,
            otherUserName: other.name,
            isBuyer: !widget.isSeller,
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      _snack(context, 'Could not open the chat');
    } finally {
      if (mounted) setState(() => _openingChat = false);
    }
  }

  /// One snapshot of whose profile is on screen. Everything below reads this
  /// instead of reaching into UserProvider directly.
  _PV _view(UserProvider up) {
    if (!_readOnly) {
      return _PV(
        name: up.name,
        username: up.username,
        bio: up.bio,
        role: up.role,
        experienceLevel: up.experienceLevel,
        sellerCategory: up.sellerCategory,
        collegeName: up.collegeName,
        country: up.country,
        portfolioUrl: up.portfolioUrl,
        githubUrl: up.githubUrl,
        linkedinUrl: up.linkedinUrl,
        isLongTermPaused: up.isLongTermPaused,
        showVerifiedBadge: up.showVerifiedBadge,
        isLoadingStats: up.isLoadingStats,
        statsFailed: up.statsFailed,
        isUploadingCover: up.isUploadingCover,
        isPublic: true,
        photoUrl: up.photoUrl,
        coverUrl: up.coverUrl,
        profileImageFile: up.profileImageFile,
        coverImageFile: up.coverImageFile,
        tasksCompleted: up.tasksCompleted,
        trustScore: up.trustScore,
        ratingCount: up.ratingCount,
        avgRating: up.avgRating,
        skills: up.skills,
        age: up.age,
        responseRate: up.responseRate,
        avgCompletionTimeMinutes: up.avgCompletionTimeMinutes,
        feedback: up.feedback,
        feedbackLoaded: up.feedbackLoaded,
        isLoadingFeedback: up.isLoadingFeedback,
        feedbackFailed: up.feedbackFailed,
        profileCompletion: up.profileCompletion,
        missingProfileFields: up.missingProfileFields,
        loadStats: () => up.loadStats(),
        loadFeedback: () => up.loadFeedback(),
      );
    }
    final u = _other ?? widget.user!;
    return _PV(
      name: u.name,
      username: u.username,
      bio: u.bio,
      role: u.role,
      experienceLevel: u.experienceLevel,
      sellerCategory: u.sellerCategory,
      collegeName: u.collegeName,
      country: u.country,
      portfolioUrl: u.portfolioUrl,
      githubUrl: u.githubUrl,
      linkedinUrl: u.linkedinUrl,
      isLongTermPaused: u.isLongTermPaused,
      showVerifiedBadge: u.username.isNotEmpty &&
          u.bio.isNotEmpty &&
          u.skills.isNotEmpty &&
          u.githubUrl.isNotEmpty,
      isLoadingStats: false,
      statsFailed: false,
      isUploadingCover: false,
      isPublic: u.isProfilePublic,
      photoUrl: u.photoUrl,
      coverUrl: u.coverUrl,
      profileImageFile: null,
      coverImageFile: null,
      tasksCompleted: u.tasksCompleted,
      trustScore: u.trustScore,
      ratingCount: u.ratingCount,
      avgRating: u.avgRating,
      skills: u.skills,
      age: null, // private: never shown on someone else's profile
      responseRate: u.responseRate,
      avgCompletionTimeMinutes: null,
      feedback: _otherFeedback,
      feedbackLoaded: _otherFeedbackLoaded,
      isLoadingFeedback: _otherLoadingFeedback,
      feedbackFailed: _otherFeedbackFailed,
      profileCompletion: 1.0,
      missingProfileFields: const [],
      loadStats: _refreshOther,
      loadFeedback: _loadOtherFeedback,
    );
  }

  // ─── Actions ───────────────────────────────────────────────────────────

  void _goToEditProfile(BuildContext context) {
    if (_readOnly) return;
    Navigator.push(
        context, MaterialPageRoute(builder: (_) => const EditProfileScreen()));
  }

  void _goToSettings(BuildContext context) {
    if (_readOnly) return;
    Navigator.push(
        context, MaterialPageRoute(builder: (_) => const SettingsScreen()));
  }

  void _goToOrders(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
          builder: (_) => MyOrdersScreen(isSeller: widget.isSeller)),
    );
  }

  void _snack(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: MT.elevated,
        behavior: SnackBarBehavior.floating,
        content: Text(message,
            style: MT.body.copyWith(color: MT.text, fontSize: 14)),
      ),
    );
  }

  /// Share: copies the user's @handle so it can be pasted anywhere.
  Future<void> _shareHandle(BuildContext context, _PV p) async {
    final username = p.username.trim();
    final text = username.isNotEmpty ? '@$username' : p.name.trim();
    if (text.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: text));
    if (!context.mounted) return;
    _snack(context, 'Copied $text');
  }

  void _selectTab(_ProfileTab tab, {bool scrollTo = false}) {
    setState(() => _tab = tab);
    if (!scrollTo) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _tabsKey.currentContext;
      if (ctx == null) return;
      Scrollable.ensureVisible(
        ctx,
        alignment: 0.04,
        duration: arahDuration(ctx, 380),
        curve: Curves.easeOutCubic,
      );
    });
  }

  void _showPickerOptions(BuildContext context, {bool cover = false}) {
    if (_readOnly) return;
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
                if (!cover)
                  _SheetTile(
                    icon: Icons.landscape_outlined,
                    label: 'Change cover photo',
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      _showPickerOptions(context, cover: true);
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
      if (!_readOnly) _showPickerOptions(context);
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ProfileImageViewer(
          profileImage: profileImage,
          photoUrl: photoUrl,
          onChangePhoto:
              _readOnly ? null : () => _showPickerOptions(context),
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
      _snack(context, 'Could not open link');
    }
  }

  /// Trust Score details ("View Details"). Real values only.
  void _showTrustSheet(_PV p) {
    final ro = _readOnly;
    final hasActivity = p.tasksCompleted > 0 || p.ratingCount > 0;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: MT.card,
      showDragHandle: true,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Trust Score', style: MT.title),
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      hasActivity ? '${p.trustScore}' : '—',
                      style: MT.display.copyWith(
                          fontSize: 44, color: MT.champagne, height: 1),
                    ),
                    const SizedBox(width: 6),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text('/ 100', style: MT.caption),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  hasActivity
                      ? (ro
                          ? 'Trust Score grows with the ratings received and '
                              'the tasks completed on ARAH.'
                          : 'Your Trust Score grows with the ratings you '
                              'receive and the tasks you complete on ARAH.')
                      : (ro
                          ? 'No completed tasks or ratings yet.'
                          : 'Everyone starts at the beginning. Your first '
                              'completed task starts your Proofprint — then '
                              'every rating and task builds it.'),
                  style: MT.body.copyWith(height: 1.6),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Calculated in the app from completed orders and ratings. '
                  'It is not server-verified.',
                  style: MT.caption,
                ),
                if (p.isLongTermPaused) ...[
                  const SizedBox(height: 12),
                  const PreviewNotice(
                    message: 'Long-term status is recorded as paused.',
                  ),
                ],
                if (!ro) const LongTermEligibilityCard(),
                const SizedBox(height: 18),
                const Divider(height: 1, color: MT.border),
                _SheetRow(
                  label: 'Average rating',
                  value: p.ratingCount > 0
                      ? '${p.avgRating.toStringAsFixed(1)} · '
                          '${p.ratingCount} ${p.ratingCount == 1 ? 'review' : 'reviews'}'
                      : 'No reviews yet',
                ),
                const Divider(height: 1, color: MT.border),
                _SheetRow(
                  label: 'Completed tasks',
                  value: '${p.tasksCompleted}',
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: MT.champagne,
                      side: BorderSide(
                          color: MT.champagne.withValues(alpha: 0.5)),
                      shape: RoundedRectangleBorder(
                          borderRadius:
                              BorderRadius.circular(MT.radiusButton)),
                    ),
                    onPressed: () {
                      Navigator.of(sheetContext).pop();
                      _selectTab(_ProfileTab.reviews, scrollTo: true);
                    },
                    child: Text(ro ? 'See reviews' : 'See my reviews'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ─── Formatting helpers ────────────────────────────────────────────────

  String _formatCompletionTime(double minutes) {
    if (minutes < 60) return '${minutes.round()}m';
    final hours = minutes / 60;
    if (hours < 24) return '${hours.toStringAsFixed(hours < 10 ? 1 : 0)}h';
    return '${(hours / 24).toStringAsFixed(1)}d';
  }

  String _formatDate(DateTime d) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${d.day} ${months[d.month - 1]} ${d.year}';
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
          bottomNavigationBar: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Builder(builder: _buildActionBar),
              if (!_readOnly)
                ArahBottomNavBar(
                  currentIndex: 3,
                  isSeller: widget.isSeller,
                  midnight: true,
                ),
            ],
          ),
          body: Builder(builder: _buildBody),
        ),
      ),
    );
  }

  /// Pinned Message button, shown only on someone else's profile, where it
  /// opens (or creates) the chat with them. On your own profile nothing is
  /// built, so it takes no space.
  Widget _buildActionBar(BuildContext context) {
    if (!_readOnly) return const SizedBox.shrink();
    final bar = Container(
      color: MT.bg,
      padding: const EdgeInsets.fromLTRB(_hPad, 10, _hPad, 10),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _maxWidth),
          child: ArahPressable(
            onTap: _openChat,
            color: MT.champagne,
            borderRadius: BorderRadius.circular(999),
            semanticLabel: 'Message',
            child: SizedBox(
              height: 48,
              width: double.infinity,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (_openingChat)
                    const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: MT.bg),
                    )
                  else
                    const Icon(Icons.chat_bubble_outline_rounded,
                        size: 20, color: MT.bg),
                  const SizedBox(width: 10),
                  Text('Message',
                      style: MT.label.copyWith(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: MT.bg)),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    // Standalone (no bottom nav under it) → keep clear of the home indicator.
    return SafeArea(top: false, child: bar);
  }

  Widget _buildBody(BuildContext context) {
    final up = context.watch<UserProvider>();
    final orders = context.watch<OrderProvider>();
    final p = _view(up);

    final skills = p.skills.where((s) => s.trim().isNotEmpty).toList();
    final w = MediaQuery.sizeOf(context).width;
    final sealSize = ((w - _hPad * 2 - 32) * 0.31).clamp(88.0, 106.0);

    final sections = <Widget>[
      _buildProofprintCard(context, p, sealSize),
      _buildSkills(context, skills),
      _buildGrowthCard(context, p.tasksCompleted),
      _buildTabs(context, p, orders),
    ];

    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(0, -0.85),
          radius: 1.15,
          colors: [MT.bgGlow, MT.bg],
        ),
      ),
      child: RefreshIndicator(
        color: MT.champagne,
        backgroundColor: MT.elevated,
        onRefresh: _reload,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Reveal(index: 0, child: _buildHeader(context, p)),
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: _maxWidth),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < sections.length; i++)
                        _Reveal(
                          index: i + 1,
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(
                                _hPad, i == 0 ? 4 : 14, _hPad, 0),
                            child: sections[i],
                          ),
                        ),
                      SizedBox(
                          height: 28),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ─── Header ────────────────────────────────────────────────────────────

  Widget _buildHeader(BuildContext context, _PV p) {
    final name = p.name.trim();
    final username = p.username.trim();
    final displayName =
        name.isNotEmpty
            ? name
            : (username.isNotEmpty
                ? username
                : (_readOnly ? 'ARAH member' : 'Your name'));
    final bio = p.bio.trim();
    final experience = p.experienceLevel.trim();
    final isSellingRole = SellerRules.isSellingRole(p.role);

    final topInset = MediaQuery.paddingOf(context).top;
    final w = MediaQuery.sizeOf(context).width;
    final double avatarSize = (w * 0.23).clamp(78.0, 96.0);
    const double ring = 4;
    final double avatarOuter = avatarSize + ring * 2 + 2.6;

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

    final isLong = p.sellerCategory.toLowerCase().contains('long');
    final sellerLabel = !isSellingRole
        ? null
        : '${isLong ? 'Long-term' : 'Short-term'} seller'
            '${isLong && p.isLongTermPaused ? ' · Paused' : ''}';

    return Stack(
      children: [
        if (cover != null)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: topInset + 230,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Opacity(
                  opacity: 0.4,
                  child: Image(
                    image: cover,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                  ),
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.3),
                        Colors.transparent,
                        MT.bg,
                      ],
                      stops: const [0.0, 0.35, 1.0],
                    ),
                  ),
                ),
              ],
            ),
          ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(height: topInset),
            SizedBox(height: 56, child: _buildTopBar(context, p)),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: _maxWidth),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(_hPad - 14, 0, _hPad, 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      OrbitAvatar(
                        avatarOuter: avatarOuter,
                        completed: p.tasksCompleted,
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
                      const SizedBox(width: 4),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    displayName,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: MT.display.copyWith(fontSize: 23),
                                  ),
                                ),
                                if (p.showVerifiedBadge) ...[
                                  const SizedBox(width: 6),
                                  const Icon(Icons.verified_rounded,
                                      color: MT.sage, size: 21),
                                ],
                              ],
                            ),
                            if (username.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Text('@$username',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: MT.caption.copyWith(fontSize: 13)),
                              ),
                            const SizedBox(height: 6),
                            if (bio.isNotEmpty || !_readOnly)
                              GestureDetector(
                                onTap: bio.isEmpty
                                    ? () => _goToEditProfile(context)
                                    : null,
                                child: Text(
                                  bio.isNotEmpty
                                      ? '$bio  ✦'
                                      : 'Add a one-line bio  ✦',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: MT.body.copyWith(
                                    fontSize: 12.5,
                                    height: 1.4,
                                    fontStyle: FontStyle.italic,
                                    color: MT.champagne,
                                  ),
                                ),
                              ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Flexible(
                                  child: _Pill(
                                    icon: Icons.shopping_bag_outlined,
                                    label: _roleLabel(p.role),
                                  ),
                                ),
                                if (experience.isNotEmpty) ...[
                                  const SizedBox(width: 8),
                                  Flexible(
                                    child: _Pill(
                                      icon: Icons.spa_outlined,
                                      label: experience,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            if (sellerLabel != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Row(
                                  children: [
                                    const Icon(Icons.schedule_rounded,
                                        size: 13, color: MT.champagne),
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Text(
                                        sellerLabel,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: MT.caption.copyWith(
                                            fontSize: 12,
                                            color: MT.champagne),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// Back (when there is somewhere to go back to) · Settings · Share.
  Widget _buildTopBar(BuildContext context, _PV p) {
    Widget icon(IconData data, String label, VoidCallback onTap) {
      return Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Icon(data, color: MT.text, size: 24),
          ),
        ),
      );
    }

    final canPop = Navigator.of(context).canPop();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: _hPad - 10),
      child: Row(
        children: [
          if (canPop)
            icon(Icons.arrow_back_rounded, 'Back',
                () => Navigator.of(context).maybePop()),
          AnimatedOpacity(
            opacity: (p.isLoadingStats ||
                    p.isUploadingCover ||
                    p.isLoadingFeedback)
                ? 1
                : 0,
            duration: arahDuration(context, 200),
            child: const Padding(
              padding: EdgeInsets.only(left: 10),
              child: SizedBox(
                width: 12,
                height: 12,
                child: CircularProgressIndicator(strokeWidth: 1.8),
              ),
            ),
          ),
          const Spacer(),
          if (!_readOnly)
            icon(CupertinoIcons.gear_alt, 'Settings',
                () => _goToSettings(context)),
          icon(CupertinoIcons.share, 'Share profile',
              () => _shareHandle(context, p)),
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

    const double cam = 28;
    final double badgeInset = outer * 0.146 - cam / 2 + 2;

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
                      color: MT.champagne.withValues(alpha: 0.8), width: 1.4),
                  boxShadow: [
                    BoxShadow(
                      color: MT.champagne.withValues(alpha: 0.18),
                      blurRadius: 18,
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
          if (!_readOnly)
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
                width: cam,
                height: cam,
                child: Icon(Icons.photo_camera_outlined,
                    size: 14, color: MT.champagne),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ─── Your Proofprint ───────────────────────────────────────────────────

  Widget _buildProofprintCard(
      BuildContext context, _PV p, double sealSize) {
    final tasks = p.tasksCompleted;
    final hasScore = p.trustScore > 0;
    final VoidCallback sealTap = (p.statsFailed && !hasScore)
        ? () => p.loadStats()
        : () => _showTrustSheet(p);

    return _GlassCard(
      radius: 24,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _CardHeader(
            icon: Icons.fingerprint_rounded,
            title: _readOnly ? 'Proofprint' : 'Your Proofprint',
            sparkle: true,
            actionLabel: 'View Details',
            onAction: () => _showTrustSheet(p),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              ProofprintSeal(
                score: p.trustScore,
                completed: tasks,
                loading: p.isLoadingStats,
                failed: p.statsFailed,
                size: sealSize,
                onTap: sealTap,
              ),
              Expanded(
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: _StatBlock(
                          icon: p.ratingCount > 0
                              ? Icons.star_rounded
                              : Icons.star_outline_rounded,
                          iconColor: MT.champagne,
                          value: p.ratingCount > 0
                              ? p.avgRating.toStringAsFixed(1)
                              : 'New',
                          caption: p.ratingCount > 0
                              ? 'Feedback\n(${p.ratingCount} ${p.ratingCount == 1 ? 'review' : 'reviews'})'
                              : 'Feedback\n(no reviews yet)',
                          semantic: p.ratingCount > 0
                              ? 'Feedback ${p.avgRating.toStringAsFixed(1)} from ${p.ratingCount} reviews. Tap to read.'
                              : 'No feedback yet. Tap to open reviews.',
                          onTap: () =>
                              _selectTab(_ProfileTab.reviews, scrollTo: true),
                        ),
                      ),
                      VerticalDivider(
                        width: 1,
                        thickness: 1,
                        indent: 14,
                        endIndent: 14,
                        color: MT.sage.withValues(alpha: 0.3),
                      ),
                      Expanded(
                        child: _StatBlock(
                          icon: Icons.check_circle_outline_rounded,
                          iconColor: MT.sage,
                          value: tasks.toString().padLeft(2, '0'),
                          caption: 'Completed\nTasks',
                          semantic:
                              '$tasks completed tasks. Tap to see projects.',
                          onTap: () =>
                              _selectTab(_ProfileTab.projects, scrollTo: true),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ─── Your Skills ───────────────────────────────────────────────────────

  Widget _buildSkills(BuildContext context, List<String> skills) {
    if (_readOnly) return _SkillsCard(skills: skills);
    return _SkillsCard(
      skills: skills,
      actionLabel: skills.isEmpty ? 'Add' : 'Edit',
      onAction: () => _goToEditProfile(context),
      onEmptyTap: () => _goToEditProfile(context),
    );
  }

  // ─── Growth Journey ────────────────────────────────────────────────────

  Widget _buildGrowthCard(BuildContext context, int tasks) =>
      _GrowthCardView(tasks: tasks);

  // ─── Tabs ──────────────────────────────────────────────────────────────

  /// About for another member: always shown. Private details stay hidden
  /// when their profile isn't public, with a clear note instead.
  Widget _buildAboutReadOnly(_PV p) {
    final bio = p.bio.trim();
    final public = p.isPublic;
    final college = p.collegeName.trim();
    final experience = p.experienceLevel.trim();
    final country = p.country.trim();
    final rows = <_LedgerData>[
      if (public && college.isNotEmpty) _LedgerData('College', college),
      if (experience.isNotEmpty) _LedgerData('Experience', experience),
      if (public && country.isNotEmpty) _LedgerData('Country', country),
      if (p.responseRate != null)
        _LedgerData('Response rate', _formatResponseRate(p.responseRate!)),
    ];
    final links = <_LinkData>[
      if (public && p.portfolioUrl.trim().isNotEmpty)
        _LinkData(Icons.language_rounded, 'Portfolio', p.portfolioUrl.trim()),
      if (public && p.githubUrl.trim().isNotEmpty)
        _LinkData(Icons.code_rounded, 'GitHub', p.githubUrl.trim()),
      if (public && p.linkedinUrl.trim().isNotEmpty)
        _LinkData(
            Icons.business_center_outlined, 'LinkedIn', p.linkedinUrl.trim()),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (bio.isNotEmpty)
          Text(bio, style: MT.body.copyWith(height: 1.65))
        else
          Text('This member hasn\'t added a bio yet.', style: MT.caption),
        if (rows.isNotEmpty) ...[
          const SizedBox(height: 14),
          _Ledger(rows: rows),
        ],
        if (links.isNotEmpty) ...[
          const SizedBox(height: 8),
          _LinkList(links: links, display: _prettyUrl, onOpen: _openLink),
        ],
        if (rows.isEmpty && links.isEmpty && public) ...[
          const SizedBox(height: 10),
          Text('No other details shared yet.', style: MT.caption),
        ],
        if (!public) ...[
          const SizedBox(height: 14),
          Row(
            children: [
              const Icon(Icons.lock_outline_rounded,
                  size: 16, color: MT.textSecondary),
              const SizedBox(width: 8),
              Expanded(
                child: Text('This member keeps their other details private.',
                    style: MT.caption),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildTabs(BuildContext context, _PV p, OrderProvider orders) {
    final ro = _readOnly;
    final Widget content;
    switch (_tab) {
      case _ProfileTab.projects:
        content = ro
            ? _MemberProjectsPanel(completed: p.tasksCompleted)
            : _ProjectsTab(
          completed: [
            for (final o in orders.completedOrders)
              if (o.isCompleted) o
          ],
          activeCount: orders.activeOrders.length,
          loading: orders.isLoading,
          failed: orders.hasError,
          onOpenOrders: () => _goToOrders(context),
        );
        break;
      case _ProfileTab.reviews:
        content = _FeedbackList(
          items: p.feedback,
          loaded: p.feedbackLoaded,
          loading: p.isLoadingFeedback,
          failed: p.feedbackFailed,
          onRetry: p.loadFeedback,
          formatDate: _formatDate,
          emptyText: ro
              ? 'No reviews yet. Ratings and reviews from completed '
                  'orders will appear here.'
              : null,
        );
        break;
      case _ProfileTab.about:
        if (ro) {
          content = _buildAboutReadOnly(p);
          break;
        }
        final college = p.collegeName.trim();
        final experience = p.experienceLevel.trim();
        final country = p.country.trim();
        final age = p.age;
        final bio = p.bio.trim();
        final links = <_LinkData>[
          if (p.portfolioUrl.trim().isNotEmpty)
            _LinkData(Icons.language_rounded, 'Portfolio', p.portfolioUrl.trim()),
          if (p.githubUrl.trim().isNotEmpty)
            _LinkData(Icons.code_rounded, 'GitHub', p.githubUrl.trim()),
          if (p.linkedinUrl.trim().isNotEmpty)
            _LinkData(Icons.business_center_outlined, 'LinkedIn',
                p.linkedinUrl.trim()),
        ];
        final rows = <_LedgerData>[
          if (college.isNotEmpty) _LedgerData('College', college),
          if (experience.isNotEmpty) _LedgerData('Experience', experience),
          if (age != null) _LedgerData('Age', '$age'),
          if (country.isNotEmpty) _LedgerData('Country', country),
          if (p.responseRate != null)
            _LedgerData('Response rate', _formatResponseRate(p.responseRate!)),
          if (p.avgCompletionTimeMinutes != null)
            _LedgerData('Avg. completion',
                _formatCompletionTime(p.avgCompletionTimeMinutes!)),
        ];
        content = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (p.profileCompletion < 1.0) ...[
              _CompletionRow(
                progress: p.profileCompletion,
                missing: p.missingProfileFields,
                onTap: () => _goToEditProfile(context),
              ),
              const SizedBox(height: 16),
            ],
            if (bio.isNotEmpty)
              Text(bio, style: MT.body.copyWith(height: 1.65))
            else
              GestureDetector(
                onTap: () => _goToEditProfile(context),
                child: Text(
                  'Tell people who you are — add a short bio.',
                  style: MT.body.copyWith(color: MT.champagne),
                ),
              ),
            if (rows.isNotEmpty) ...[
              const SizedBox(height: 14),
              _Ledger(rows: rows),
            ],
            if (links.isNotEmpty) ...[
              const SizedBox(height: 8),
              _LinkList(links: links, display: _prettyUrl, onOpen: _openLink),
            ],
          ],
        );
        break;
    }

    return Column(
      key: _tabsKey,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _TabBar(current: _tab, onSelect: (t) => _selectTab(t)),
        const SizedBox(height: 16),
        AnimatedSwitcher(
          duration: arahDuration(context, 220),
          child: KeyedSubtree(key: ValueKey(_tab), child: content),
        ),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════
// New presentational widgets
// ═══════════════════════════════════════════════════════════════════════

/// Frosted teal card with a fine light border — the reference's panel style.
class _GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final double radius;
  const _GlassCard({
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(16, 14, 16, 14),
    this.radius = 26,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: MT.sage.withValues(alpha: 0.28)),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            MT.elevated.withValues(alpha: 0.55),
            MT.card.withValues(alpha: 0.35),
          ],
        ),
      ),
      child: child,
    );
  }
}

class _CardHeader extends StatelessWidget {
  final IconData icon;
  final String title;
  final bool sparkle;
  final bool dense;
  final String? actionLabel;
  final VoidCallback? onAction;
  const _CardHeader({
    required this.icon,
    required this.title,
    this.sparkle = false,
    this.dense = false,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: dense ? 18 : 20, color: MT.champagne),
        SizedBox(width: dense ? 8 : 10),
        Flexible(
          child: Text(title,
              style: MT.label.copyWith(fontSize: dense ? 13.5 : 14.5)),
        ),
        if (sparkle) ...[
          const SizedBox(width: 6),
          const Icon(Icons.auto_awesome_rounded,
              size: 14, color: MT.champagne),
        ],
        const Spacer(),
        if (actionLabel != null)
          InkWell(
            onTap: onAction,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 4, vertical: dense ? 2 : 3),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(actionLabel!,
                      style: MT.caption.copyWith(
                          fontSize: dense ? 12 : 12.5, color: MT.text)),
                  const SizedBox(width: 4),
                  Icon(Icons.arrow_forward_rounded,
                      size: dense ? 14 : 15, color: MT.text),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _StatBlock extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String value;
  final String caption;
  final String semantic;
  final VoidCallback onTap;
  const _StatBlock({
    required this.icon,
    required this.iconColor,
    required this.value,
    required this.caption,
    required this.semantic,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semantic,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 19, color: iconColor),
                  const SizedBox(width: 6),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(value,
                          style: MT.display.copyWith(fontSize: 20)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                caption,
                textAlign: TextAlign.center,
                style: MT.caption.copyWith(fontSize: 11.5, height: 1.3),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TabBar extends StatelessWidget {
  final _ProfileTab current;
  final ValueChanged<_ProfileTab> onSelect;
  final List<_ProfileTab> tabs;
  const _TabBar({
    required this.current,
    required this.onSelect,
    this.tabs = _ProfileTab.values,
  });

  @override
  Widget build(BuildContext context) {
    const labels = {
      _ProfileTab.projects: 'Projects',
      _ProfileTab.reviews: 'Reviews',
      _ProfileTab.about: 'About',
    };
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: MT.card.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: MT.sage.withValues(alpha: 0.28)),
      ),
      child: Row(
        children: [
          for (final t in tabs)
            Expanded(
              child: Semantics(
                button: true,
                selected: t == current,
                label: labels[t],
                excludeSemantics: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onSelect(t),
                  child: AnimatedContainer(
                    duration: arahDuration(context, 200),
                    height: 42,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: t == current ? MT.champagne : Colors.transparent,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      labels[t]!,
                      style: MT.label.copyWith(
                        fontSize: 14,
                        fontWeight:
                            t == current ? FontWeight.w600 : FontWeight.w500,
                        color: t == current ? MT.bg : MT.text,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Completed orders as a row of thumbnail tiles (real data).
class _ProjectsTab extends StatelessWidget {
  final List<OrderModel> completed;
  final int activeCount;
  final bool loading;
  final bool failed;
  final VoidCallback onOpenOrders;
  const _ProjectsTab({
    required this.completed,
    required this.activeCount,
    required this.loading,
    required this.failed,
    required this.onOpenOrders,
  });

  @override
  Widget build(BuildContext context) {
    Widget body;
    if (completed.isEmpty && loading) {
      body = const SizedBox(
        height: 96,
        child: Center(
          child: SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 1.8)),
        ),
      );
    } else if (completed.isEmpty && failed) {
      body = SizedBox(
        height: 96,
        child: Row(
          children: [
            const Icon(Icons.error_outline, size: 18, color: MT.error),
            const SizedBox(width: 10),
            Expanded(
                child: Text('Couldn\'t load your projects.', style: MT.caption)),
            InkWell(
              onTap: onOpenOrders,
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Text('Open orders',
                    style: MT.label
                        .copyWith(fontSize: 13.5, color: MT.champagne)),
              ),
            ),
          ],
        ),
      );
    } else if (completed.isEmpty) {
      body = Container(
        height: 96,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: MT.champagne.withValues(alpha: 0.28)),
        ),
        child: Row(
          children: [
            const Icon(Icons.eco_outlined, color: MT.champagne, size: 24),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Your first project will land here. Every completed task '
                'becomes part of your story.',
                style: MT.caption.copyWith(fontSize: 13, height: 1.5),
              ),
            ),
          ],
        ),
      );
    } else {
      final shown = completed.take(10).toList();
      body = SizedBox(
        height: 112,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: shown.length,
          separatorBuilder: (_, __) => const SizedBox(width: 10),
          itemBuilder: (_, i) => _ProjectTile(order: shown[i]),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        body,
        const SizedBox(height: 12),
        InkWell(
          onTap: onOpenOrders,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                const Icon(Icons.receipt_long_outlined,
                    size: 18, color: MT.sage),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    activeCount > 0
                        ? 'My orders · $activeCount active'
                        : 'My orders',
                    style: MT.label.copyWith(fontSize: 13.5),
                  ),
                ),
                const Icon(Icons.chevron_right_rounded,
                    size: 20, color: MT.champagne),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ProjectTile extends StatelessWidget {
  final OrderModel order;
  const _ProjectTile({required this.order});

  @override
  Widget build(BuildContext context) {
    final title = order.title.trim().isNotEmpty ? order.title : 'Completed task';
    return Semantics(
      label: 'Completed project: $title',
      excludeSemantics: true,
      child: Container(
        width: 128,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: MT.sage.withValues(alpha: 0.28)),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [MT.elevated, MT.card],
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.check_circle_outline_rounded,
                size: 20, color: MT.sage),
            const Spacer(),
            Text(
              title,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: MT.label.copyWith(fontSize: 12.5, height: 1.3),
            ),
          ],
        ),
      ),
    );
  }
}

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

class _Pill extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool accent;
  const _Pill({required this.icon, required this.label, this.accent = false});

  @override
  Widget build(BuildContext context) {
    final color = accent ? MT.champagne : MT.sage;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: MT.card.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Flexible(
            child: Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: MT.label.copyWith(fontSize: 12)),
          ),
        ],
      ),
    );
  }
}

class _SkillChip extends StatelessWidget {
  final String label;
  final bool muted;
  final bool small;
  const _SkillChip({
    required this.label,
    this.muted = false,
    this.small = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: small
          ? const EdgeInsets.symmetric(horizontal: 10, vertical: 4)
          : const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
            color: MT.champagne.withValues(alpha: muted ? 0.2 : 0.35)),
      ),
      child: Text(label,
          style: MT.label.copyWith(
              fontSize: small ? 11.5 : 13,
              color: muted ? MT.textSecondary : MT.text)),
    );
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

class _FeedbackList extends StatelessWidget {
  final List<RatingFeedback> items;
  final bool loaded;
  final bool loading;
  final bool failed;
  final Future<void> Function() onRetry;
  final String Function(DateTime) formatDate;
  final String? emptyText;
  const _FeedbackList({
    required this.items,
    required this.loaded,
    required this.loading,
    required this.failed,
    required this.onRetry,
    required this.formatDate,
    this.emptyText,
  });

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      if (!loaded || loading) {
        return const Padding(
          padding: EdgeInsets.symmetric(vertical: 18),
          child: Center(
            child: SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 1.8),
            ),
          ),
        );
      }
      if (failed) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              const Icon(Icons.error_outline, size: 18, color: MT.error),
              const SizedBox(width: 10),
              Expanded(
                child: Text('Couldn\'t load feedback.', style: MT.caption),
              ),
              InkWell(
                onTap: onRetry,
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: Text('Retry',
                      style: MT.label
                          .copyWith(fontSize: 13.5, color: MT.champagne)),
                ),
              ),
            ],
          ),
        );
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.star_outline_rounded,
              color: MT.champagne, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              emptyText ??
                  'Your first review is on its way. Ratings and reviews '
                      'from completed orders will appear here.',
              style: MT.caption.copyWith(fontSize: 13, height: 1.6),
            ),
          ),
        ],
      );
    }

    final children = <Widget>[];
    for (var i = 0; i < items.length; i++) {
      if (i > 0) children.add(const Divider(height: 1, color: MT.border));
      children.add(_FeedbackTile(item: items[i], formatDate: formatDate));
    }
    return Column(children: children);
  }
}

class _FeedbackTile extends StatelessWidget {
  final RatingFeedback item;
  final String Function(DateTime) formatDate;
  const _FeedbackTile({required this.item, required this.formatDate});

  @override
  Widget build(BuildContext context) {
    final who = item.raterName.isNotEmpty ? item.raterName : 'ARAH member';
    final date = item.createdAt == null ? '' : formatDate(item.createdAt!);
    final filled = item.rating.round().clamp(0, 5);

    return Semantics(
      label: '${item.rating.toStringAsFixed(1)} out of 5 stars from $who'
          '${date.isEmpty ? '' : ', $date'}.'
          '${item.hasText ? ' ${item.reviewText}' : ''}',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                for (var s = 0; s < 5; s++)
                  Icon(
                    s < filled ? Icons.star_rounded : Icons.star_outline_rounded,
                    size: 16,
                    color: s < filled
                        ? MT.champagne
                        : MT.textSecondary.withValues(alpha: 0.5),
                  ),
                const SizedBox(width: 8),
                Text(item.rating.toStringAsFixed(1),
                    style: MT.label.copyWith(fontSize: 13)),
                const Spacer(),
                if (date.isNotEmpty)
                  Text(date, style: MT.caption.copyWith(fontSize: 12)),
              ],
            ),
            if (item.hasText) ...[
              const SizedBox(height: 8),
              Text(item.reviewText, style: MT.body.copyWith(height: 1.55)),
            ],
            const SizedBox(height: 6),
            Text(who, style: MT.caption.copyWith(fontSize: 12.5)),
          ],
        ),
      ),
    );
  }
}

class _LedgerData {
  final String label;
  final String value;
  const _LedgerData(this.label, this.value);
}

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
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Row(
            children: [
              Text(rows[i].label, style: MT.caption.copyWith(fontSize: 13.5)),
              const SizedBox(width: 20),
              Expanded(
                child: Text(
                  rows[i].value,
                  textAlign: TextAlign.right,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: MT.label.copyWith(fontSize: 14.5),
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

class _SheetRow extends StatelessWidget {
  final String label;
  final String value;
  const _SheetRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        children: [
          Text(label, style: MT.caption.copyWith(fontSize: 13.5)),
          const SizedBox(width: 20),
          Expanded(
            child: Text(value,
                textAlign: TextAlign.right,
                style: MT.label.copyWith(fontSize: 14.5)),
          ),
        ],
      ),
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
    final lit = (progress.clamp(0.0, 1.0) * 10).round();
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
            Row(
              children: [
                for (var i = 0; i < 10; i++) ...[
                  if (i > 0) const SizedBox(width: 6),
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i < lit ? MT.champagne : Colors.transparent,
                      border: Border.all(
                          color: i < lit
                              ? MT.champagne
                              : MT.sage.withValues(alpha: 0.4)),
                    ),
                  ),
                ],
              ],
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

/// Growth Journey card (shared by the own and public profiles). Driven only
/// by the real completed-task count.
class _GrowthCardView extends StatelessWidget {
  final int tasks;
  const _GrowthCardView({required this.tasks});

  static const List<int> _milestones = [1, 5, 10, 25];

  @override
  Widget build(BuildContext context) {
    final nextIdx = _milestones.indexWhere((m) => tasks < m);
    final done = nextIdx == -1;
    final next = done ? _milestones.last : _milestones[nextIdx];
    final progress = done ? 1.0 : (tasks / next).clamp(0.0, 1.0).toDouble();
    final pct = (progress * 100).round();

    final text = done
        ? 'Every milestone reached. Keep it up!'
        : 'Next milestone: $next successful '
            '${next == 1 ? 'project' : 'projects'}';

    return _GlassCard(
      radius: 24,
      child: Semantics(
        label: 'Growth journey. $text. $pct percent.',
        excludeSemantics: true,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.trending_up_rounded,
                          size: 20, color: MT.champagne),
                      const SizedBox(width: 10),
                      Flexible(
                        child: Text('Growth Journey',
                            style: MT.label.copyWith(fontSize: 14.5)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(text,
                      style: MT.caption.copyWith(fontSize: 12.5, height: 1.4)),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0, end: progress),
                          duration: arahDuration(context, 700),
                          curve: Curves.easeOutCubic,
                          builder: (context, v, _) => ClipRRect(
                            borderRadius: BorderRadius.circular(99),
                            child: LinearProgressIndicator(
                              value: v,
                              minHeight: 6,
                              backgroundColor: MT.sage.withValues(alpha: 0.18),
                              valueColor: const AlwaysStoppedAnimation<Color>(
                                  MT.champagne),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text('$pct%', style: MT.label.copyWith(fontSize: 13.5)),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            GrowthPlant(tasks: tasks),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════
// Another member's profile
// ═══════════════════════════════════════════════════════════════════════

/// Opens [UserProfileScreen] for another member (read-only). There is no
/// separate profile implementation: same screen, same sections, same design.
class OtherUserProfileScreen extends StatelessWidget {
  final UserModel user;
  final bool isSeller;
  const OtherUserProfileScreen({
    super.key,
    required this.user,
    this.isSeller = false,
  });

  @override
  Widget build(BuildContext context) =>
      UserProfileScreen(isSeller: isSeller, user: user);
}

/// Projects tab on someone else's profile. Their individual orders are
/// private, so only the real completed-task count is shown.
class _MemberProjectsPanel extends StatelessWidget {
  final int completed;
  const _MemberProjectsPanel({required this.completed});

  @override
  Widget build(BuildContext context) {
    final text = completed > 0
        ? '$completed completed ${completed == 1 ? 'project' : 'projects'}. '
            'Order details are private to the member.'
        : 'No completed projects yet.';
    return Container(
      height: 96,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: MT.champagne.withValues(alpha: 0.28)),
      ),
      child: Row(
        children: [
          Icon(
              completed > 0
                  ? Icons.check_circle_outline_rounded
                  : Icons.eco_outlined,
              color: completed > 0 ? MT.sage : MT.champagne,
              size: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Text(text,
                style: MT.caption.copyWith(fontSize: 13, height: 1.5)),
          ),
        ],
      ),
    );
  }
}

/// Snapshot of the profile on screen (own or another member's).
class _PV {
  final String name, username, bio, role, experienceLevel, sellerCategory;
  final String collegeName, country, portfolioUrl, githubUrl, linkedinUrl;
  final bool isLongTermPaused, showVerifiedBadge, isLoadingStats, statsFailed;
  final bool isUploadingCover, isPublic;
  final String? photoUrl, coverUrl;
  final File? profileImageFile, coverImageFile;
  final int tasksCompleted, trustScore, ratingCount;
  final double avgRating;
  final List<String> skills;
  final int? age;
  final double? responseRate, avgCompletionTimeMinutes;
  final List<RatingFeedback> feedback;
  final bool feedbackLoaded, isLoadingFeedback, feedbackFailed;
  final double profileCompletion;
  final List<String> missingProfileFields;
  final Future<void> Function() loadStats, loadFeedback;

  const _PV({
    required this.name,
    required this.username,
    required this.bio,
    required this.role,
    required this.experienceLevel,
    required this.sellerCategory,
    required this.collegeName,
    required this.country,
    required this.portfolioUrl,
    required this.githubUrl,
    required this.linkedinUrl,
    required this.isLongTermPaused,
    required this.showVerifiedBadge,
    required this.isLoadingStats,
    required this.statsFailed,
    required this.isUploadingCover,
    required this.isPublic,
    required this.photoUrl,
    required this.coverUrl,
    required this.profileImageFile,
    required this.coverImageFile,
    required this.tasksCompleted,
    required this.trustScore,
    required this.ratingCount,
    required this.avgRating,
    required this.skills,
    required this.age,
    required this.responseRate,
    required this.avgCompletionTimeMinutes,
    required this.feedback,
    required this.feedbackLoaded,
    required this.isLoadingFeedback,
    required this.feedbackFailed,
    required this.profileCompletion,
    required this.missingProfileFields,
    required this.loadStats,
    required this.loadFeedback,
  });
}

/// Skills card: one row of readable chips that scrolls sideways when there
/// are many skills. Full width (same margins as every other card) but lighter
/// than the Proofprint card: smaller radius, tighter padding, dense header.
class _SkillsCard extends StatelessWidget {
  final List<String> skills;
  final String? actionLabel;
  final VoidCallback? onAction;
  final VoidCallback? onEmptyTap;
  const _SkillsCard({
    required this.skills,
    this.actionLabel,
    this.onAction,
    this.onEmptyTap,
  });

  @override
  Widget build(BuildContext context) {
    return _GlassCard(
      radius: 22,
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _CardHeader(
            icon: Icons.bar_chart_rounded,
            title: 'Skills',
            dense: true,
            actionLabel: actionLabel,
            onAction: onAction,
          ),
          const SizedBox(height: 10),
          if (skills.isEmpty)
            GestureDetector(
              onTap: onEmptyTap,
              child: Text(
                onEmptyTap != null
                    ? 'Add the skills you bring — they help buyers find you.'
                    : 'No skills added yet.',
                style: MT.caption.copyWith(fontSize: 12.5, height: 1.4),
              ),
            )
          else
            SizedBox(
              height: 36,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                itemCount: skills.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) => _SkillChip(label: skills[i]),
              ),
            ),
        ],
      ),
    );
  }
}