import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../app/brand/arah_logo.dart';
import '../../app/theme/midnight_teal.dart';
import '../../app/widgets/brand/arah_motion.dart';
import '../../app/widgets/brand/arah_ui.dart';
import '../../provider/user_provider.dart';
import '../../provider/home_provider.dart';
import '../../provider/order_provider.dart';
import '../../provider/notification_provider.dart';
import 'dart:io';
import 'package:image_picker/image_picker.dart';
import '../../utils/seller_rules.dart';
import '../home/home_screen.dart';
import '../home/seller_home_screen.dart';

/// Registration / Profile Setup screen.
///
/// Per the Sprint 2 agreement with Disha Sharma, this screen — and ONLY
/// this screen — collects:
///   • Username
///   • College Name
///   • Date of Birth  (one-time; never editable again — see UserProvider)
///   • Experience Level
///
/// Skills, bio, GitHub/LinkedIn/Portfolio links, etc. are NOT collected
/// here — those live in Edit Profile, reachable later from the Profile
/// screen. This keeps registration short and matches the agreed scope.
class ProfileSetupScreen extends StatefulWidget {
  final String role;
  const ProfileSetupScreen({super.key, this.role = 'Buyer'});

  @override
  State<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends State<ProfileSetupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _usernameCtrl = TextEditingController();
  final _collegeCtrl = TextEditingController();
  final _dobKey = GlobalKey(); // to scroll the DOB row into view on error

  DateTime? _dateOfBirth;
  String _experienceLevel = 'Beginner';
  bool _isSaving = false;

  File? _profileImage;
  final ImagePicker _picker = ImagePicker();

  /// The role that will actually be saved. Starts as the role chosen at
  /// onboarding; becomes 'Buyer' only if the user accepts the downgrade
  /// offered when they are not eligible to sell (see SellerRules).
  late String _role = widget.role;

  List<String> _skills = [];

  static const List<String> _availableSkills = [
    'Flutter', 'Web Development', 'UI/UX Design', 'Graphic Design',
    'Content Writing', 'Translation', 'Digital Marketing', 'Video Editing',
    'Data Entry', 'Mobile App Development', 'SEO', 'Photography',
  ];

  Future<void> _pickImage() async {
    final picked = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 75,
    );

    if (picked != null) {
      setState(() {
        _profileImage = File(picked.path);
      });
    }
  }

  static const List<String> _experienceLevels = [
    'Beginner',
    'Intermediate',
    'Advanced',
  ];

  @override
  void dispose() {
    _usernameCtrl.dispose();
    _collegeCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDateOfBirth() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(now.year - 18, now.month, now.day),
      firstDate: DateTime(now.year - 100),
      lastDate: now, // can't be born in the future
      helpText: 'Select your date of birth',
      builder: (ctx, child) => Theme(data: MT.theme, child: child!),
    );
    if (picked != null) {
      setState(() => _dateOfBirth = picked);
    }
  }
  /// Non-null when the chosen role is Seller/Both and the entered date of
  /// birth does not qualify. Used for the inline notice AND the submit check.
  SellerEligibility? get _sellerBlock {
    final dob = _dateOfBirth;
    if (dob == null || !SellerRules.isSellingRole(_role)) return null;
    final result = SellerRules.check(SellerRules.ageFrom(dob));
    return result == SellerEligibility.eligible ? null : result;
  }

  Future<bool?> _showNotEligibleDialog(SellerEligibility reason) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => Theme(
        data: MT.theme,
        child: AlertDialog(
          title: const Text('Seller account not available'),
          content: Text(
            '${SellerRules.explanation(reason)}\n\n'
            'Continue as a Buyer, or go back if you entered the wrong date.',
            style: MT.body.copyWith(height: 1.5),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Change date of birth',
                  style: TextStyle(color: MT.sage)),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: FilledButton.styleFrom(
                backgroundColor: MT.champagne,
                foregroundColor: MT.bg,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text('Continue as Buyer'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _completeSetup() async {
    if (_isSaving) return;
    if (!_formKey.currentState!.validate()) {
      // The button is pinned below the form: show the first problem field.
      arahScrollToFirstError(_formKey.currentContext!);
      return;
    }
    if (_dateOfBirth == null) {
      final dobContext = _dobKey.currentContext;
      if (dobContext != null) {
        Scrollable.ensureVisible(dobContext,
            alignment: 0.3,
            duration: arahDuration(context, 250),
            curve: Curves.easeOut);
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select your date of birth.')),
      );
      return;
    }

    // Seller age rule (15–23). Not eligible → explain, and only continue
    // if the user accepts becoming a Buyer. UserProvider.completeRegistration
    // enforces the same rule again, so this can't be skipped.
    String? roleOverride;
    final block = _sellerBlock;
    if (block != null) {
      final continueAsBuyer = await _showNotEligibleDialog(block);
      if (continueAsBuyer != true || !mounted) return;
      roleOverride = 'Buyer';
      setState(() => _role = 'Buyer');
    }

    setState(() => _isSaving = true);
    // Root-level messenger: stays valid after we navigate away below.
    final messenger = ScaffoldMessenger.of(context);

    try {
      final userProvider = context.read<UserProvider>();
      final uid = userProvider.uid;

      if (uid.isEmpty) {
        throw Exception('Not authenticated. Please sign in again.');
      }

      // The ONLY call site in the app allowed to set username, collegeName,
      // and dateOfBirth. dateOfBirth becomes permanent once this succeeds.
      await userProvider.completeRegistration(
        username: _usernameCtrl.text.trim(),
        collegeName: _collegeCtrl.text.trim(),
        dateOfBirth: _dateOfBirth!,
        experienceLevel: _experienceLevel,
        skills: _skills,
        role: roleOverride,
        profileImage: _profileImage,
      );

      if (!mounted) return;

      final homeProvider = context.read<HomeProvider>();
      homeProvider.subscribeToOpenTasks(excludeUserId: uid);
      context.read<NotificationProvider>().listenNotifications(uid);

      final orderProvider = context.read<OrderProvider>();
      final mode = userProvider.currentMode;
      orderProvider.subscribeToOrders(uid, isSeller: mode == 'Seller');

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (_) => mode == 'Seller'
              ? const SellerHomeScreen()
              : const BuyerHomeScreen(),
        ),
        (route) => false,
      );
    } catch (e) {
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: Text('Setup failed: ${e.toString().replaceFirst('Exception: ', '')}'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  String _formatDate(DateTime d) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${d.day} ${months[d.month - 1]} ${d.year}';
  }

  @override
  Widget build(BuildContext context) {
    final isSeller = SellerRules.isSellingRole(_role);
    return ArahScaffold(
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(
            MT.pageHPadding, 20, MT.pageHPadding, 28),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Reveal(
                index: 0,
                child: Row(
                  children: [
                    const ArahSymbol(size: 34),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: MT.card,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: MT.border),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                              isSeller
                                  ? Icons.auto_awesome_outlined
                                  : Icons.assignment_outlined,
                              size: 14,
                              color: MT.champagne),
                          const SizedBox(width: 6),
                          Text(_role,
                              style: MT.label.copyWith(
                                  color: MT.champagne, fontSize: 12.5)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),
              _Reveal(
                index: 1,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    Text('Set up your profile', style: MT.display),
                    SizedBox(height: 8),
                    Text(
                      'Just a few details to get you started on Arah.',
                      style: MT.body,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),
              _Reveal(index: 2, child: _avatarPicker()),
              const SizedBox(height: 28),
              _Reveal(
                index: 3,
                child: _SectionCard(
                  title: 'About you',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ArahTextField(
                        controller: _usernameCtrl,
                        label: 'Username',
                        hint: 'e.g. jordan_dev',
                        icon: Icons.alternate_email_rounded,
                        textInputAction: TextInputAction.next,
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) {
                            return 'Enter a username';
                          }
                          if (v.trim().length < 3) {
                            return 'Username must be at least 3 characters';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 18),
                      ArahTextField(
                        controller: _collegeCtrl,
                        label: 'College name',
                        hint: 'e.g. XYZ University',
                        icon: Icons.school_outlined,
                        textInputAction: TextInputAction.done,
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Enter your college name'
                            : null,
                      ),
                      const SizedBox(height: 18),
                      _dobField(),
                      if (_sellerBlock != null) ...[
                        const SizedBox(height: 14),
                        _sellerNotice(_sellerBlock!),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              _Reveal(
                index: 4,
                child: _SectionCard(
                  title: 'Skills',
                  subtitle: 'Optional — pick what you do best.',
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _availableSkills.map((skill) {
                      final isSelected = _skills.contains(skill);
                      return _SkillChip(
                        label: skill,
                        selected: isSelected,
                        onTap: () => setState(() {
                          if (isSelected) {
                            _skills.remove(skill);
                          } else {
                            _skills.add(skill);
                          }
                        }),
                      );
                    }).toList(),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              _Reveal(
                index: 5,
                child: _SectionCard(
                  title: 'Experience level',
                  child: Row(
                    children: [
                      for (var i = 0; i < _experienceLevels.length; i++) ...[
                        if (i > 0) const SizedBox(width: 8),
                        Expanded(
                          child: _LevelTile(
                            label: _experienceLevels[i],
                            bars: i + 1,
                            selected: _experienceLevel == _experienceLevels[i],
                            onTap: () => setState(
                                () => _experienceLevel = _experienceLevels[i]),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
            ),
          ),
          // Pinned above the keyboard so the action is always reachable.
          ArahStickyActionBar(
            child: ArahPrimaryButton(
              label: 'Complete setup',
              icon: Icons.arrow_forward_rounded,
              loading: _isSaving,
              onPressed: _isSaving ? null : _completeSetup,
            ),
          ),
        ],
      ),
    );
  }

  Widget _avatarPicker() {
    return Center(
      child: Semantics(
        button: true,
        label: 'Add profile photo',
        child: GestureDetector(
          onTap: _pickImage,
          child: Column(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 104,
                    height: 104,
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: MT.champagne, width: 1.6),
                    ),
                    child: CircleAvatar(
                      backgroundColor: MT.card,
                      backgroundImage: _profileImage != null
                          ? FileImage(_profileImage!)
                          : null,
                      child: _profileImage == null
                          ? const Icon(Icons.person_outline_rounded,
                              size: 42, color: MT.textSecondary)
                          : null,
                    ),
                  ),
                  Positioned(
                    right: 0,
                    bottom: 2,
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: MT.champagne,
                        shape: BoxShape.circle,
                        border: Border.all(color: MT.bg, width: 3),
                      ),
                      child: const Icon(Icons.camera_alt_rounded,
                          size: 15, color: MT.bg),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(_profileImage == null ? 'Add a photo' : 'Change photo',
                  style: MT.caption.copyWith(color: MT.sage)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _dobField() {
    final has = _dateOfBirth != null;
    return Column(
      key: _dobKey,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 8),
          child: Row(
            children: [
              const Text('Date of birth', style: MT.label),
              const Spacer(),
              const Icon(Icons.lock_outline_rounded,
                  size: 13, color: MT.textSecondary),
              const SizedBox(width: 4),
              Text('Cannot be changed later', style: MT.caption),
            ],
          ),
        ),
        InkWell(
          borderRadius: BorderRadius.circular(MT.radiusField),
          onTap: _pickDateOfBirth,
          child: InputDecorator(
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.cake_outlined, size: 20),
              constraints: BoxConstraints(minHeight: MT.fieldHeight),
            ),
            child: Text(
              has ? _formatDate(_dateOfBirth!) : 'Select date of birth',
              style: has
                  ? const TextStyle(
                      fontFamily: MT.font, fontSize: 15, color: MT.text)
                  : MT.body.copyWith(fontSize: 14),
            ),
          ),
        ),
      ],
    );
  }

  Widget _sellerNotice(SellerEligibility reason) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: MT.champagne.withOpacity(0.10),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: MT.champagne.withOpacity(0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline_rounded, size: 18, color: MT.champagne),
          const SizedBox(width: 10),
          Expanded(
            child: Text(SellerRules.explanation(reason),
                style: MT.caption.copyWith(color: MT.text, height: 1.45)),
          ),
        ],
      ),
    );
  }
}

/// Gentle staggered entrance (fade + small rise). Skipped when the OS asks
/// for reduced motion.
class _Reveal extends StatelessWidget {
  final int index;
  final Widget child;
  const _Reveal({required this.index, required this.child});

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 380 + index * 70),
      curve: Curves.easeOutCubic,
      builder: (context, v, c) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, (1 - v) * 14), child: c),
      ),
      child: child,
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget child;
  const _SectionCard({required this.title, this.subtitle, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: MT.card.withOpacity(0.55),
        borderRadius: BorderRadius.circular(MT.radiusCard),
        border: Border.all(color: MT.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: MT.title.copyWith(fontSize: 16)),
          if (subtitle != null) ...[
            const SizedBox(height: 2),
            Text(subtitle!, style: MT.caption),
          ],
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}

class _SkillChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _SkillChip(
      {required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            color: selected ? MT.champagne : MT.bg.withOpacity(0.5),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: selected ? MT.champagne : MT.border),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontFamily: MT.font,
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: selected ? MT.bg : MT.text,
            ),
          ),
        ),
      ),
    );
  }
}

class _LevelTile extends StatelessWidget {
  final String label;
  final int bars; // 1..3 growth bars
  final bool selected;
  final VoidCallback onTap;
  const _LevelTile({
    required this.label,
    required this.bars,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: selected ? MT.elevated : MT.bg.withOpacity(0.5),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
                color: selected ? MT.champagne : MT.border,
                width: selected ? 1.6 : 1),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: List.generate(3, (i) {
                  return Container(
                    width: 6,
                    height: 8.0 + i * 5,
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    decoration: BoxDecoration(
                      color: i < bars
                          ? (selected ? MT.champagne : MT.sage)
                          : MT.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 8),
              Text(
                label,
                style: TextStyle(
                  fontFamily: MT.font,
                  fontSize: 12.5,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: selected ? MT.text : MT.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
