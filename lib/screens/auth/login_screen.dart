import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../app/brand/arah_logo.dart';
import '../../app/theme/midnight_teal.dart';
import '../../app/widgets/brand/arah_ui.dart';
import '../../services/auth_service.dart';
import '../../provider/user_provider.dart';
import '../../provider/home_provider.dart';
import '../../provider/order_provider.dart';
import '../../provider/notification_provider.dart';
import '../../utils/seller_rules.dart';
import '../home/home_screen.dart';
import '../home/seller_home_screen.dart';
import '../onboarding/profile_setup_screen.dart';
import 'signup_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  Future<void> _resendVerificationEmail() async {
  try {
    final user = _authService.currentUser;

    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please sign in again.'),
        ),
      );
      return;
    }

    await user.sendEmailVerification();

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Verification email sent successfully.'),
      ),
    );
  } catch (_) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Failed to send verification email.'),
      ),
    );
  }
}
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _obscure = true;
  bool _isLoading = false;
  String? _errorMessage;

  final _authService = FirebaseAuthService();

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
final cred = await _authService.signIn(
  _emailCtrl.text.trim(),
  _passCtrl.text,
);      await cred.user?.reload();

if (!(cred.user?.emailVerified ?? false)) {
  if (!mounted) return;

  setState(() {
    _errorMessage =
        'Please verify your email before signing in. Check your inbox.';
    _isLoading = false;
  });

  return;
}
      if (!mounted) return;

      final userProvider = context.read<UserProvider>();
      await userProvider.loadUser(cred.user!.uid);

      if (!mounted) return;

      // Single source of truth: whatever loadUser() just populated (or
      // didn't). Previously this screen ran its OWN separate Firestore
      // read (_firestoreService.getUserProfile) to decide "new vs
      // existing user" instead of trusting userProvider.user — that read
      // could disagree with loadUser()'s result, and worse, when it *did*
      // decide "new user", it navigated straight to ProfileSetupScreen
      // without ever creating a base profile document. That left
      // userProvider.user == null, and ProfileSetupScreen's Complete Setup
      // button calls completeRegistration(), which immediately throws
      // ("User is null") and never writes anything to Firestore — so the
      // user saw a failure/snackbar instead of a saved profile, and any
      // retry kept landing back on the same broken state.
      if (userProvider.user == null) {
        // Genuinely no profile document for this account yet. Create the
        // base profile first — exactly like SignupScreen does — so
        // completeRegistration() has a non-null user to update later.
        final prefs = await SharedPreferences.getInstance();
        final selectedRole = prefs.getString('selected_role') ?? 'Buyer';
        if (!mounted) return;

        await userProvider.setupProfile(
          uid: cred.user!.uid,
          name: cred.user?.displayName ?? '',
          email: cred.user?.email ?? _emailCtrl.text.trim(),
          role: selectedRole,
          experienceLevel: 'Beginner',
          skills: const [],
          country: '',
        );

        if (!mounted) return;
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(
            builder: (_) => ProfileSetupScreen(role: selectedRole),
          ),
          (route) => false,
        );
        return;
      }

      // Existing user: apply selected_role if coming from onboarding
      final prefs = await SharedPreferences.getInstance();
      final selectedRole = prefs.getString('selected_role');
      if (selectedRole != null) {
        final modeToSet = selectedRole == 'Seller' ? 'Seller' : 'Buyer';
        try {
          await userProvider.switchMode(modeToSet);
        } on SellerRestrictionException catch (e) {
          // Not allowed to sell (Buyer account, or outside the seller age
          // range): stay in the mode the account already has.
          debugPrint('Login mode switch refused: ${e.message}');
        }
        await prefs.remove('selected_role');
      }

      if (!mounted) return;

      // Seller/Both account that never captured a date of birth must finish
      // Profile Setup first so the seller age rule is applied.
      if (userProvider.needsAgeVerification) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(
            builder: (_) => ProfileSetupScreen(role: userProvider.role),
          ),
          (route) => false,
        );
        return;
      }

      // Subscribe providers
      context
          .read<NotificationProvider>()
          .listenNotifications(cred.user!.uid);
      final homeProvider = context.read<HomeProvider>();
      homeProvider.subscribeToOpenTasks(excludeUserId: cred.user!.uid);

      final orderProvider = context.read<OrderProvider>();
      final mode = userProvider.allowedMode;
      orderProvider.subscribeToOrders(cred.user!.uid, isSeller: mode == 'Seller');

      final currentMode = userProvider.allowedMode;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (_) => currentMode == 'Seller'
              ? const SellerHomeScreen()
              : const BuyerHomeScreen(),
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
    if (error.contains('user-not-found')) return 'No account found with this email.';
    if (error.contains('wrong-password') || error.contains('invalid-credential')) {
      return 'Incorrect email or password.';
    }
    if (error.contains('invalid-email')) return 'Please enter a valid email.';
    if (error.contains('too-many-requests')) return 'Too many attempts. Try again later.';
    return 'Sign in failed. Please try again.';
  }



Future<void> _showForgotPasswordDialog() async {
 
  final emailController = TextEditingController();

  await showDialog(
    context: context,
    builder: (context) => Theme(
      data: MT.theme,
      child: AlertDialog(
      title: const Text('Reset Password'),
      content: TextField(
        controller: emailController,
        keyboardType: TextInputType.emailAddress,
        style: const TextStyle(color: MT.text),
        decoration: const InputDecoration(
          hintText: 'Enter your email',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: MT.champagne,
            foregroundColor: MT.bg,
          ),
          onPressed: () async {
         try {
  await _authService.sendPasswordResetEmail(
    emailController.text.trim(),
  );

  if (!mounted) return;

  Navigator.pop(context);

  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(
      content: Text('Password reset email sent successfully.'),
    ),
  );
} catch (_) {
  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(
      content: Text('Failed to send reset email.'),
    ),
  );
}
          },
          child: const Text('Send'),
        ),
      ],
    ),
    ),
  );
}


  @override
  Widget build(BuildContext context) {
    return ArahScaffold(
      body: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(
            MT.pageHPadding, 32, MT.pageHPadding, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Center(child: ArahLogo(symbolSize: 60)),
            const SizedBox(height: 36),
            const Text('Welcome back', style: MT.display),
            const SizedBox(height: 8),
            const Text('Sign in to continue on Arah', style: MT.body),
            const SizedBox(height: 32),
            Form(
              key: _formKey,
              child: AutofillGroup(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ArahTextField(
                      controller: _emailCtrl,
                      label: 'Email',
                      hint: 'you@example.com',
                      icon: Icons.mail_outline_rounded,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.email],
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) return 'Enter your email';
                        if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w]{2,4}').hasMatch(v)) {
                          return 'Enter a valid email';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 18),
                    ArahPasswordField(
                      controller: _passCtrl,
                      label: 'Password',
                      hint: 'Enter your password',
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) {
                        if (!_isLoading) _signIn();
                      },
                      validator: (v) {
                        if (v == null || v.isEmpty) return 'Enter your password';
                        if (v.length < 6) return 'Password must be at least 6 characters';
                        return null;
                      },
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: _showForgotPasswordDialog,
                        child: const Text('Forgot password?',
                            style: TextStyle(color: MT.sage)),
                      ),
                    ),
                    if (_errorMessage != null) ...[
                      const SizedBox(height: 4),
                      ArahErrorBanner(message: _errorMessage!),
                      if (_errorMessage!.contains('verify your email'))
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: _resendVerificationEmail,
                            child: const Text('Resend verification email'),
                          ),
                        ),
                    ],
                    const SizedBox(height: 20),
                    ArahPrimaryButton(
                      label: 'Sign In',
                      loading: _isLoading,
                      onPressed: _isLoading ? null : _signIn,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text("Don't have an account?", style: MT.caption),
                TextButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const SignupScreen()),
                  ),
                  child: const Text('Sign up'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
