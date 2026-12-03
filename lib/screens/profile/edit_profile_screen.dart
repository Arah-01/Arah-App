// ============================================================================
// ARAH — Edit Profile Screen (Midnight Teal redesign)
// ----------------------------------------------------------------------------
// Per the agreement with Disha Sharma, this screen edits EXACTLY these
// fields and no others:
//   Username · Bio · College · Skills · GitHub · LinkedIn · Portfolio
//
// Explicitly NOT here (by design, not oversight):
//   • Date of Birth     — set once at registration, never editable again.
//   • Experience Level  — collected at registration; not part of the
//                          agreed Edit Profile scope.
//   • Trust Score / Response Rate / Tasks Completed / Reviews / Verification
//     — system-generated, never a form field anywhere in the app.
//
// Data flow (unchanged by the redesign):
//   • Fields are seeded from [UserProvider] and written back ONLY through
//     `UserProvider.updateProfile(...)`.
//   • The photo is picked + uploaded by `UserProvider.pickAndUploadImage`,
//     which saves it immediately and independently of "Save changes".
// ============================================================================
import 'dart:io';

import 'package:arah_app/provider/user_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../app/theme/midnight_teal.dart';
import '../../app/widgets/brand/arah_motion.dart';
import '../../app/widgets/brand/arah_ui.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  static const int _bioMaxLength = 250;
  static const int _customSkillMaxLength = 30;

  /// Predefined skills shown before "Show all" is tapped.
  static const int _collapsedSkillCount = 10;

  /// Keeps error toasts above the pinned Save bar instead of on top of it.
  static const double _toastBottomMargin = MT.buttonHeight + 36;

  static const List<String> _predefinedSkills = [
    'Flutter',
    'Dart',
    'Firebase',
    'Android Development',
    'iOS Development',
    'Mobile Development',
    'Web Development',
    'React',
    'JavaScript',
    'UI/UX Design',
    'Figma',
    'Graphic Design',
    'Content Writing',
    'Digital Marketing',
    'Data Analysis',
    'Machine Learning',
    'Artificial Intelligence',
    'Python',
    'Java',
    'C++',
    'SQL',
    'Git/GitHub',
    'Backend Development',
    'Node.js',
    'Project Management',
    'Video Editing',
    'Photography',
  ];

  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _usernameController;
  late final TextEditingController _bioController;
  late final TextEditingController _collegeController;
  late final TextEditingController _githubController;
  late final TextEditingController _linkedinController;
  late final TextEditingController _portfolioController;
  late final TextEditingController _skillInputController;

  List<String> _skills = [];
  bool _showOtherSkillInput = false;
  bool _showAllSkills = false;

  bool _isSaving = false;
  bool _isUploadingImage = false;

  /// Snapshot of the form as loaded, used to detect unsaved changes.
  late final String _initialSignature;
  late String _lastSignature;

  @override
  void initState() {
    super.initState();
    _initializeFromProvider();
  }

  void _initializeFromProvider() {
    final provider = context.read<UserProvider>();

    _usernameController = TextEditingController(text: provider.username);
    _bioController = TextEditingController(text: provider.bio);
    _collegeController = TextEditingController(text: provider.collegeName);
    _githubController = TextEditingController(text: provider.githubUrl);
    _linkedinController = TextEditingController(text: provider.linkedinUrl);
    _portfolioController = TextEditingController(text: provider.portfolioUrl);
    _skillInputController = TextEditingController();

    _skills = List<String>.from(provider.skills);

    _initialSignature = _signature();
    _lastSignature = _initialSignature;

    for (final c in [
      _usernameController,
      _bioController,
      _collegeController,
      _githubController,
      _linkedinController,
      _portfolioController,
    ]) {
      c.addListener(_onFieldChanged);
    }
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _bioController.dispose();
    _collegeController.dispose();
    _githubController.dispose();
    _linkedinController.dispose();
    _portfolioController.dispose();
    _skillInputController.dispose();
    super.dispose();
  }

  // ─── Derived state ────────────────────────────────────────────────────────

  String _signature() => [
        _usernameController.text.trim(),
        _collegeController.text.trim(),
        _bioController.text.trim(),
        _githubController.text.trim(),
        _linkedinController.text.trim(),
        _portfolioController.text.trim(),
        ([..._skills]..sort()).join('\u0001'),
      ].join('\u0000');

  bool get _isDirty => _signature() != _initialSignature;

  /// Rebuilds only when something the UI depends on (unsaved-changes state,
  /// profile completion) can have changed — not on every cursor move.
  void _onFieldChanged() {
    final signature = _signature();
    if (signature == _lastSignature) return;
    _lastSignature = signature;
    if (mounted) setState(() {});
  }

  double _profileCompletion(UserProvider provider) {
    final hasPhoto = provider.profileImageFile != null ||
        (provider.photoUrl?.isNotEmpty ?? false);
    final checks = <bool>[
      hasPhoto,
      _bioController.text.trim().isNotEmpty,
      _collegeController.text.trim().isNotEmpty,
      _skills.isNotEmpty,
      _githubController.text.trim().isNotEmpty ||
          _linkedinController.text.trim().isNotEmpty ||
          _portfolioController.text.trim().isNotEmpty,
    ];
    final completed = checks.where((c) => c).length;
    return completed / checks.length;
  }

  // ─── Photo ────────────────────────────────────────────────────────────────

  Future<void> _handleEditPhoto() async {
    if (_isUploadingImage || _isSaving) return;

    final provider = context.read<UserProvider>();
    final fileBefore = provider.profileImageFile?.path;
    final urlBefore = provider.photoUrl;

    setState(() => _isUploadingImage = true);
    try {
      await provider.pickAndUploadImage(ImageSource.gallery);

      // The provider logs upload errors instead of throwing them, so a
      // failure is detected from the outcome: a new picture was chosen
      // (local file changed) but no new URL was stored.
      final fileAfter = provider.profileImageFile?.path;
      final pickedNew = fileAfter != null && fileAfter != fileBefore;
      final uploaded = provider.photoUrl != urlBefore;
      if (!mounted || !pickedNew) return;
      if (uploaded) {
        _showFeedback('Profile photo updated.');
      } else {
        _showFeedback(
          'Could not upload your photo. Check your connection and try again.',
          isError: true,
        );
      }
    } catch (_) {
      if (mounted) {
        _showFeedback(
          'Could not upload your photo. Check your connection and try again.',
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _isUploadingImage = false);
    }
  }

  // ─── Skills ───────────────────────────────────────────────────────────────

  void _toggleSkill(String skill) {
    setState(() {
      if (_skills.contains(skill)) {
        _skills.remove(skill);
      } else {
        _skills.add(skill);
      }
    });
    _onFieldChanged();
  }

  void _toggleOtherSkillInput() {
    setState(() => _showOtherSkillInput = !_showOtherSkillInput);
  }

  void _addCustomSkill(String rawValue) {
    final value = rawValue.trim();
    if (value.isEmpty) return;
    if (_skills.any((s) => s.toLowerCase() == value.toLowerCase())) {
      _skillInputController.clear();
      setState(() => _showOtherSkillInput = false);
      return;
    }
    setState(() {
      _skills.add(value);
      _skillInputController.clear();
      _showOtherSkillInput = false;
    });
    _onFieldChanged();
  }

  // ─── Validation ───────────────────────────────────────────────────────────

  /// Optional field. When filled it must be a full http(s) link with a real
  /// host (a bare domain such as https://example.com is valid).
  String? _validateUrl(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return null;
    final uri = Uri.tryParse(text);
    final isValid = uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.contains('.');
    return isValid ? null : 'Enter a full link starting with https://';
  }

  String? _validateUsername(String? value) {
    if (value == null || value.trim().isEmpty) return 'Enter a username';
    if (value.trim().length < 3) {
      return 'Username must be at least 3 characters';
    }
    return null;
  }

  String? _validateCollege(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Enter your college name';
    }
    return null;
  }

  // ─── Save / leave ─────────────────────────────────────────────────────────

  Future<void> _handleSave() async {
    if (_isSaving) return; // guards against double taps / repeated requests

    final form = _formKey.currentState;
    if (form == null || !form.validate()) {
      arahScrollToFirstError(_formKey.currentContext!);
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() => _isSaving = true);

    try {
      // Only the 7 agreed fields are ever sent from this screen.
      await context.read<UserProvider>().updateProfile(
            username: _usernameController.text.trim(),
            bio: _bioController.text.trim(),
            collegeName: _collegeController.text.trim(),
            skills: _skills,
            githubUrl: _githubController.text.trim(),
            linkedinUrl: _linkedinController.text.trim(),
            portfolioUrl: _portfolioController.text.trim(),
          );

      if (!mounted) return;
      // _isSaving stays true on success so the button cannot be tapped again
      // while the screen is animating away.
      _showFeedback('Profile updated successfully.');
      Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      _showFeedback(
        'Something went wrong while saving. Please try again.',
        isError: true,
      );
    }
  }

  Future<void> _confirmDiscard() async {
    final discard = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Discard changes?'),
        content: const Text(
          'You have unsaved changes. If you leave now, they will be lost.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Keep editing'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: MT.error),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    if (discard == true && mounted) Navigator.of(context).pop();
  }

  void _showFeedback(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(
                isError
                    ? Icons.error_outline_rounded
                    : Icons.check_circle_outline_rounded,
                size: 20,
                color: isError ? MT.error : MT.champagne,
              ),
              const SizedBox(width: 12),
              Expanded(child: Text(message)),
            ],
          ),
          behavior: SnackBarBehavior.floating,
          margin: isError
              ? const EdgeInsets.fromLTRB(
                  MT.pageHPadding,
                  0,
                  MT.pageHPadding,
                  _toastBottomMargin,
                )
              : null,
          duration: Duration(seconds: isError ? 5 : 3),
        ),
      );
  }

  // ─── UI ───────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<UserProvider>();

    return PopScope(
      canPop: !_isDirty && !_isSaving,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || _isSaving) return;
        _confirmDiscard();
      },
      child: ArahScaffold(
        body: Column(
          children: [
            _EditProfileHeader(
              onBack: _isSaving ? null : () => Navigator.maybePop(context),
            ),
            Expanded(
              child: SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(
                  MT.pageHPadding,
                  MT.s8,
                  MT.pageHPadding,
                  MT.s32,
                ),
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: Form(
                      key: _formKey,
                      autovalidateMode: AutovalidateMode.onUserInteraction,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _AvatarEditor(
                            photoFile: provider.profileImageFile,
                            photoUrl: provider.photoUrl,
                            name: provider.name,
                            isVerified: provider.isVerified,
                            isUploading: _isUploadingImage,
                            completion: _profileCompletion(provider),
                            onTap: (_isUploadingImage || _isSaving)
                                ? null
                                : _handleEditPhoto,
                          ),
                          const SizedBox(height: 36),
                          _buildPersonalSection(),
                          const SizedBox(height: 36),
                          _buildProfessionalSection(),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            // Pinned above the keyboard: always reachable, never covers a field.
            ArahStickyActionBar(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: ArahPrimaryButton(
                    label: 'Save changes',
                    loading: _isSaving,
                    onPressed: _isSaving ? null : _handleSave,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPersonalSection() {
    final enabled = !_isSaving;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SectionHeader(
          title: 'Personal information',
          subtitle: 'How others see you on ARAH.',
        ),
        ArahTextField(
          controller: _usernameController,
          label: 'Username',
          hint: 'e.g. jordan_dev',
          icon: Icons.alternate_email_rounded,
          enabled: enabled,
          keyboardType: TextInputType.text,
          textInputAction: TextInputAction.next,
          autocorrect: false,
          validator: _validateUsername,
        ),
        const SizedBox(height: 20),
        ArahTextField(
          controller: _collegeController,
          label: 'College',
          hint: 'e.g. XYZ University',
          icon: Icons.school_outlined,
          enabled: enabled,
          keyboardType: TextInputType.text,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          validator: _validateCollege,
        ),
        const SizedBox(height: 20),
        ArahTextField(
          controller: _bioController,
          label: 'Bio',
          hint: 'Tell clients about your experience and expertise…',
          enabled: enabled,
          keyboardType: TextInputType.multiline,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.newline,
          minLines: 4,
          maxLines: 6,
          maxLength: _bioMaxLength,
        ),
      ],
    );
  }

  Widget _buildProfessionalSection() {
    final enabled = !_isSaving;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionHeader(
          title: 'Professional information',
          subtitle: _skills.isEmpty
              ? 'Pick what you do best and add links to your work.'
              : '${_skills.length} '
                  '${_skills.length == 1 ? 'skill' : 'skills'} selected',
        ),
        IgnorePointer(
          ignoring: !enabled,
          child: _SkillsPicker(
            predefined: _predefinedSkills,
            selected: _skills,
            collapsedCount: _collapsedSkillCount,
            showAll: _showAllSkills,
            showCustomInput: _showOtherSkillInput,
            customController: _skillInputController,
            customMaxLength: _customSkillMaxLength,
            onToggleSkill: _toggleSkill,
            onToggleShowAll: () =>
                setState(() => _showAllSkills = !_showAllSkills),
            onToggleCustomInput: _toggleOtherSkillInput,
            onAddCustom: _addCustomSkill,
          ),
        ),
        const SizedBox(height: 28),
        ArahTextField(
          controller: _githubController,
          label: 'GitHub',
          hint: 'https://github.com/username',
          icon: Icons.code_rounded,
          enabled: enabled,
          keyboardType: TextInputType.url,
          textInputAction: TextInputAction.next,
          autocorrect: false,
          validator: _validateUrl,
        ),
        const SizedBox(height: 20),
        ArahTextField(
          controller: _linkedinController,
          label: 'LinkedIn',
          hint: 'https://linkedin.com/in/yourname',
          icon: Icons.business_center_outlined,
          enabled: enabled,
          keyboardType: TextInputType.url,
          textInputAction: TextInputAction.next,
          autocorrect: false,
          validator: _validateUrl,
        ),
        const SizedBox(height: 20),
        ArahTextField(
          controller: _portfolioController,
          label: 'Portfolio',
          hint: 'https://yourportfolio.com',
          icon: Icons.language_rounded,
          enabled: enabled,
          keyboardType: TextInputType.url,
          textInputAction: TextInputAction.done,
          autocorrect: false,
          validator: _validateUrl,
        ),
      ],
    );
  }
}

// =============================================================================
// HEADER
// =============================================================================

class _EditProfileHeader extends StatelessWidget {
  const _EditProfileHeader({required this.onBack});

  final VoidCallback? onBack;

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
            onPressed: onBack,
          ),
          const SizedBox(width: MT.s4),
          Semantics(
            header: true,
            child: const Text(
              'Edit profile',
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

// =============================================================================
// SECTION HEADER — quiet champagne overline instead of a card
// =============================================================================

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: MT.s16 + MT.s4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              title.toUpperCase(),
              style: MT.label.copyWith(
                color: MT.champagne,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                letterSpacing: 1.3,
              ),
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: MT.s4),
            AnimatedSwitcher(
              duration: arahDuration(context, 180),
              child: Text(
                subtitle!,
                key: ValueKey(subtitle),
                style: MT.caption,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// =============================================================================
// PROFILE PHOTO
// =============================================================================

class _AvatarEditor extends StatelessWidget {
  const _AvatarEditor({
    required this.photoFile,
    required this.photoUrl,
    required this.name,
    required this.isVerified,
    required this.isUploading,
    required this.completion,
    required this.onTap,
  });

  static const double _size = 124;

  final File? photoFile;
  final String? photoUrl;
  final String name;
  final bool isVerified;
  final bool isUploading;
  final double completion;
  final VoidCallback? onTap;

  Widget _placeholder() => const ColoredBox(
        color: MT.card,
        child: Center(
          child: Icon(
            Icons.person_outline_rounded,
            size: 52,
            color: MT.textSecondary,
          ),
        ),
      );

  Widget _image() {
    final file = photoFile;
    if (file != null) {
      return Image.file(
        file,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (context, error, stackTrace) => _placeholder(),
      );
    }
    final url = photoUrl;
    if (url != null && url.isNotEmpty) {
      return Image.network(
        url,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (context, error, stackTrace) => _placeholder(),
      );
    }
    return _placeholder();
  }

  @override
  Widget build(BuildContext context) {
    final percent = (completion * 100).round();

    return Column(
      children: [
        Semantics(
          button: true,
          label: 'Change profile photo',
          excludeSemantics: true,
          onTap: onTap,
          child: SizedBox(
            width: _size,
            height: _size,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: MT.champagne.withValues(alpha: 0.75),
                        width: 1.5,
                      ),
                    ),
                    child: ClipOval(
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          _image(),
                          AnimatedSwitcher(
                            duration: arahDuration(context, 200),
                            child: isUploading
                                ? ColoredBox(
                                    key: const ValueKey('uploading'),
                                    color: MT.bg.withValues(alpha: 0.65),
                                    child: const Center(
                                      child: SizedBox(
                                        width: 28,
                                        height: 28,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.4,
                                        ),
                                      ),
                                    ),
                                  )
                                : const SizedBox.expand(
                                    key: ValueKey('idle'),
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: Material(
                    type: MaterialType.transparency,
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: onTap,
                    ),
                  ),
                ),
                Positioned(
                  right: 2,
                  bottom: 4,
                  child: IgnorePointer(
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: MT.champagne,
                        shape: BoxShape.circle,
                        border: Border.all(color: MT.bg, width: 3),
                      ),
                      child: const Icon(
                        Icons.camera_alt_rounded,
                        size: 16,
                        color: MT.bg,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: MT.s16),
        if (name.isNotEmpty)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  name,
                  style: MT.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (isVerified) ...[
                const SizedBox(width: 6),
                const Icon(
                  Icons.verified_rounded,
                  size: 18,
                  color: MT.champagne,
                ),
              ],
            ],
          ),
        TextButton(
          onPressed: onTap,
          child: Text(isUploading ? 'Uploading…' : 'Change photo'),
        ),
        const Text(
          'Your photo is saved as soon as you choose it.',
          style: MT.caption,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: MT.s16),
        Text('Profile $percent% complete', style: MT.caption),
        const SizedBox(height: MT.s8),
        ClipRRect(
          borderRadius: BorderRadius.circular(2),
          child: SizedBox(
            width: 140,
            height: 4,
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(end: completion),
              duration: arahDuration(context, 300),
              curve: Curves.easeOut,
              builder: (context, value, _) => LinearProgressIndicator(
                value: value,
                minHeight: 4,
                backgroundColor: MT.border,
                color: MT.champagne,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// =============================================================================
// SKILLS
// =============================================================================

class _SkillsPicker extends StatelessWidget {
  const _SkillsPicker({
    required this.predefined,
    required this.selected,
    required this.collapsedCount,
    required this.showAll,
    required this.showCustomInput,
    required this.customController,
    required this.customMaxLength,
    required this.onToggleSkill,
    required this.onToggleShowAll,
    required this.onToggleCustomInput,
    required this.onAddCustom,
  });

  final List<String> predefined;
  final List<String> selected;
  final int collapsedCount;
  final bool showAll;
  final bool showCustomInput;
  final TextEditingController customController;
  final int customMaxLength;
  final ValueChanged<String> onToggleSkill;
  final VoidCallback onToggleShowAll;
  final VoidCallback onToggleCustomInput;
  final ValueChanged<String> onAddCustom;

  @override
  Widget build(BuildContext context) {
    // Collapsed view keeps every selected skill visible, so nothing the user
    // chose is ever hidden behind "Show all".
    final visiblePredefined = <String>[
      for (var i = 0; i < predefined.length; i++)
        if (showAll || i < collapsedCount || selected.contains(predefined[i]))
          predefined[i],
    ];
    final custom = selected.where((s) => !predefined.contains(s)).toList();
    final canCollapse = predefined.length > collapsedCount;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Padding(
          padding: EdgeInsets.only(left: 2, bottom: MT.s8),
          child: Text('Skills', style: MT.label),
        ),
        AnimatedSize(
          duration: arahDuration(context, 220),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: Wrap(
            // ArahChoicePill already carries an 8px right margin.
            runSpacing: MT.s8,
            children: [
              for (final skill in [...visiblePredefined, ...custom])
                ArahChoicePill(
                  label: skill,
                  selected: selected.contains(skill),
                  onTap: () => onToggleSkill(skill),
                  leading: selected.contains(skill)
                      ? const Icon(
                          Icons.check_rounded,
                          size: 15,
                          color: MT.champagne,
                        )
                      : null,
                ),
              ArahChoicePill(
                label: 'Add your own',
                selected: showCustomInput,
                onTap: onToggleCustomInput,
                leading: const Icon(
                  Icons.add_rounded,
                  size: 16,
                  color: MT.textSecondary,
                ),
              ),
            ],
          ),
        ),
        if (canCollapse)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: onToggleShowAll,
              icon: Icon(
                showAll
                    ? Icons.expand_less_rounded
                    : Icons.expand_more_rounded,
                size: 20,
              ),
              label: Text(
                showAll ? 'Show fewer' : 'Show all ${predefined.length}',
              ),
            ),
          ),
        AnimatedSize(
          duration: arahDuration(context, 200),
          curve: Curves.easeOut,
          alignment: Alignment.topCenter,
          child: showCustomInput
              ? Padding(
                  padding: const EdgeInsets.only(top: MT.s8),
                  child: ArahTextField(
                    controller: customController,
                    label: 'Your skill',
                    hint: 'e.g. Video Editing',
                    autofocus: true,
                    textInputAction: TextInputAction.done,
                    textCapitalization: TextCapitalization.words,
                    inputFormatters: [
                      LengthLimitingTextInputFormatter(customMaxLength),
                    ],
                    onSubmitted: onAddCustom,
                    suffixIcon: IconButton(
                      tooltip: 'Add skill',
                      icon: const Icon(Icons.check_circle_rounded),
                      color: MT.champagne,
                      onPressed: () => onAddCustom(customController.text),
                    ),
                  ),
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}