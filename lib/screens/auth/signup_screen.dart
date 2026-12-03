import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:country_picker/country_picker.dart';
import '../../app/brand/arah_logo.dart';
import '../../app/theme/midnight_teal.dart';
import '../../app/widgets/brand/arah_motion.dart';
import '../../app/widgets/brand/arah_ui.dart';
import '../../services/auth_service.dart';
import '../../provider/user_provider.dart';
import '../onboarding/profile_setup_screen.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _confirmPassCtrl = TextEditingController();

  final _authService = FirebaseAuthService();


  bool _isLoading = false;
  String? _errorMessage;

  Country? _selectedCountry;
  bool _isEmailValid = false;
  PasswordStrength _passwordStrength = const PasswordStrength();

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _confirmPassCtrl.dispose();
    super.dispose();
  }

  Future<void> _signUp() async {
    if (!_formKey.currentState!.validate()) {
      // The button is pinned below the form, so bring the first problem
      // field into view.
      arahScrollToFirstError(_formKey.currentContext!);
      return;
    }
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final cred = await _authService.signUp(
        _emailCtrl.text.trim(),
        _passCtrl.text.trim(),
      );


      final prefs = await SharedPreferences.getInstance();
      final selectedRole = prefs.getString('selected_role') ?? 'Buyer';
      final countryName = _selectedCountry?.name ?? '';

      await prefs.setString('signup_name', _nameCtrl.text.trim());
      await prefs.setString('signup_email', _emailCtrl.text.trim());
      await prefs.setString('signup_uid', cred.user!.uid);
      await prefs.setString('signup_country', countryName);

      await context.read<UserProvider>().setupProfile(
        uid: cred.user!.uid,
        name: _nameCtrl.text.trim(),
        email: _emailCtrl.text.trim(),
        role: selectedRole,
        experienceLevel: 'Beginner',
        skills: [],
        country: countryName,
      );

      await showDialog(
        context: context,
        builder: (_) => Theme(
          data: MT.theme,
          child: AlertDialog(
          title: const Text('Verify your email'),
          content: const Text(
            'We sent a verification email to your inbox. Please verify your email before logging in.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('OK'),
            ),
          ],
        ),
        ),
      );

      if (!mounted) return;

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (_) => ProfileSetupScreen(role: selectedRole),
        ),
        (route) => false,
      );
    } on Exception catch (e) {
      setState(() {
        _errorMessage = _parseFirebaseError(e.toString());
        _isLoading = false;
      });
    }
  }

  String _parseFirebaseError(String error) {
    if (error.contains('email-already-in-use')) {
      return 'An account already exists with this email.';
    }
    if (error.contains('invalid-email')) {
      return 'Please enter a valid email address.';
    }
    if (error.contains('weak-password')) {
      return 'Password is too weak. Use at least 6 characters.';
    }
    return 'Sign up failed. Please try again.\n(Error: $error)';
  }

  void _openCountryPicker(FormFieldState<Country> fieldState) {
    showCountryPicker(
      context: context,
      showPhoneCode: false,
      countryListTheme: CountryListThemeData(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        bottomSheetHeight: MediaQuery.of(context).size.height * 0.75,
        backgroundColor: MT.card,
        textStyle: const TextStyle(
            fontFamily: MT.font, fontSize: 15, color: MT.text),
        searchTextStyle: const TextStyle(
            fontFamily: MT.font, fontSize: 15, color: MT.text),
        inputDecoration: InputDecoration(
          hintText: 'Search country',
          hintStyle: MT.body.copyWith(fontSize: 14),
          prefixIcon: const Icon(Icons.search, size: 20, color: MT.textSecondary),
          filled: true,
          fillColor: MT.bg,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(MT.radiusField),
            borderSide: const BorderSide(color: MT.border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(MT.radiusField),
            borderSide: const BorderSide(color: MT.border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(MT.radiusField),
            borderSide: const BorderSide(color: MT.champagne, width: 1.6),
          ),
        ),
      ),
      onSelect: (country) {
        setState(() => _selectedCountry = country);
        fieldState.didChange(country);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return ArahScaffold(
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(
            MT.pageHPadding, 8, MT.pageHPadding, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: IconButton(
                tooltip: 'Back',
                icon: const Icon(Icons.arrow_back_ios_new_rounded,
                    size: 20, color: MT.text),
                onPressed: () => Navigator.pop(context),
              ),
            ),
            const SizedBox(height: 4),
            const ArahLogo(
                layout: ArahLogoLayout.horizontal, symbolSize: 40),
            const SizedBox(height: 28),
            const Text('Create account', style: MT.display),
            const SizedBox(height: 8),
            const Text('Join Arah and start your journey', style: MT.body),
            const SizedBox(height: 28),
            Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ArahTextField(
                    controller: _nameCtrl,
                    label: 'Full name',
                    hint: 'Your name',
                    icon: Icons.person_outline_rounded,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.name],
                    validator: Validators.name,
                  ),
                  const SizedBox(height: 18),
                  ArahTextField(
                    controller: _emailCtrl,
                    label: 'Email',
                    hint: 'you@example.com',
                    icon: Icons.mail_outline_rounded,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.email],
                    onChanged: (val) {
                      setState(
                        () => _isEmailValid = Validators.isValidEmail(val),
                      );
                    },
                    validator: Validators.email,
                  ),
                  if (_emailCtrl.text.isNotEmpty)
                    _buildValidationRow('Valid email format', _isEmailValid),
                  const SizedBox(height: 18),
                  _buildCountryField(),
                  const SizedBox(height: 18),
                  ArahPasswordField(
                    controller: _passCtrl,
                    label: 'Password',
                    hint: 'Create a password',
                    textInputAction: TextInputAction.next,
                    // Keep the requirement rows under the field visible.
                    scrollPadding: const EdgeInsets.fromLTRB(20, 20, 20, 160),
                    onChanged: (val) {
                      setState(
                        () => _passwordStrength = PasswordStrength.evaluate(val),
                      );
                    },
                    validator: (v) {
                      if (v == null || v.isEmpty) return 'Enter a password';
                      if (!_passwordStrength.isValid) {
                        return 'Please meet all password requirements';
                      }
                      return null;
                    },
                  ),
                  if (_passCtrl.text.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    ..._passwordStrength.requirements.map(
                      (r) => _buildValidationRow(r.key, r.value),
                    ),
                  ],
                  const SizedBox(height: 18),
                  ArahPasswordField(
                    controller: _confirmPassCtrl,
                    label: 'Confirm password',
                    hint: 'Repeat your password',
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) {
                      if (!_isLoading) _signUp();
                    },
                    validator: (v) =>
                        Validators.confirmPassword(v, _passCtrl.text),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text('Already have an account?', style: MT.caption),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Sign in'),
                ),
              ],
            ),
          ],
        ),
            ),
          ),
          // Pinned above the keyboard, so the action (and any error from the
          // last attempt) never hides behind it.
          ArahStickyActionBar(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AnimatedSize(
                  duration: arahDuration(context, 200),
                  curve: Curves.easeOut,
                  alignment: Alignment.topCenter,
                  child: _errorMessage == null
                      ? const SizedBox(width: double.infinity)
                      : Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: ArahErrorBanner(message: _errorMessage!),
                        ),
                ),
                ArahPrimaryButton(
                  label: 'Create account',
                  loading: _isLoading,
                  onPressed: _isLoading ? null : _signUp,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildValidationRow(String text, bool isValid) {
    final color = isValid ? MT.sage : MT.textSecondary;
    return Padding(
      padding: const EdgeInsets.only(top: 6.0, left: 4.0),
      child: Row(
        children: [
          Icon(
            isValid ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
            color: color,
            size: 16,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: MT.caption.copyWith(
                color: color,
                fontWeight: isValid ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Required field, so it's wrapped in its own FormField to keep it
  /// participating in `_formKey.currentState!.validate()`.
  Widget _buildCountryField() {
    return FormField<Country>(
      initialValue: _selectedCountry,
      validator: (value) => value == null ? 'Please select your country' : null,
      builder: (fieldState) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.only(left: 2, bottom: 8),
              child: Text('Country', style: MT.label),
            ),
            InkWell(
              borderRadius: BorderRadius.circular(MT.radiusField),
              onTap: () => _openCountryPicker(fieldState),
              child: InputDecorator(
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.public_rounded, size: 20),
                  errorText: fieldState.errorText,
                  constraints: const BoxConstraints(minHeight: MT.fieldHeight),
                ),
                child: Row(
                  children: [
                    if (_selectedCountry != null) ...[
                      Text(_selectedCountry!.flagEmoji,
                          style: const TextStyle(fontSize: 18)),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _selectedCountry!.name,
                          style: const TextStyle(
                              fontFamily: MT.font, fontSize: 15, color: MT.text),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ] else
                      Expanded(
                        child: Text('Select your country',
                            style: MT.body.copyWith(fontSize: 14)),
                      ),
                    const Icon(Icons.keyboard_arrow_down_rounded,
                        color: MT.textSecondary),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Shared form-validation helpers, kept in this file so the screen is
/// fully self-contained. If a second screen ever needs these same
/// rules, move this class out to its own file at that point.
class Validators {
  Validators._();

  static final RegExp _emailPattern = RegExp(r'^[\w.-]+@([\w-]+\.)+[\w]{2,4}$');

  static bool isValidEmail(String value) =>
      _emailPattern.hasMatch(value.trim());

  static String? name(String? value) {
    if (value == null || value.trim().isEmpty) return 'Enter your name';
    if (value.trim().length < 2) return 'Name must be at least 2 characters';
    return null;
  }

  static String? email(String? value) {
    if (value == null || value.trim().isEmpty) return 'Enter your email';
    if (!isValidEmail(value)) return 'Enter a valid email address';
    return null;
  }

  static String? confirmPassword(String? value, String original) {
    if (value == null || value.isEmpty) return 'Confirm your password';
    if (value != original) return 'Passwords do not match';
    return null;
  }
}

/// Evaluates live password requirements as one immutable object instead
/// of four separate booleans — easier to extend (e.g. add a "special
/// character" rule) and easier to render as a list in the UI.
class PasswordStrength {
  final bool hasMinLength;
  final bool hasUppercase;
  final bool hasLowercase;
  final bool hasNumber;

  const PasswordStrength({
    this.hasMinLength = false,
    this.hasUppercase = false,
    this.hasLowercase = false,
    this.hasNumber = false,
  });

  factory PasswordStrength.evaluate(String value) => PasswordStrength(
    hasMinLength: value.length >= 8,
    hasUppercase: value.contains(RegExp(r'[A-Z]')),
    hasLowercase: value.contains(RegExp(r'[a-z]')),
    hasNumber: value.contains(RegExp(r'[0-9]')),
  );

  bool get isValid => hasMinLength && hasUppercase && hasLowercase && hasNumber;

  /// Label + met-status pairs, ready to be mapped into UI rows.
  List<MapEntry<String, bool>> get requirements => [
    MapEntry('At least 8 characters', hasMinLength),
    MapEntry('Contains an uppercase letter', hasUppercase),
    MapEntry('Contains a lowercase letter', hasLowercase),
    MapEntry('Contains a number', hasNumber),
  ];
}
