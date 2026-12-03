// TEMPORARY DEV-ONLY ENTRY POINT — safe to delete (see main.dart, marked
// "PREVIEW"). Active ONLY when the app is run with:
//   flutter run --dart-define=ARAH_PREVIEW=setup
// Normal builds never reach this file's code path.
//
// It does not create data or fake anything: it reuses the signed-in
// Firebase session and loads the existing profile exactly like the real
// _UserLoader does (read-only), then shows the real ProfileSetupScreen.
// Its own Save action (completeRegistration -> real Home) is untouched.
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app/widgets/brand/arah_ui.dart';
import '../provider/user_provider.dart';
import '../screens/onboarding/profile_setup_screen.dart';

class SetupPreviewGate extends StatefulWidget {
  const SetupPreviewGate({super.key});

  @override
  State<SetupPreviewGate> createState() => _SetupPreviewGateState();
}

class _SetupPreviewGateState extends State<SetupPreviewGate> {
  late final Future<String> _role = _load();

  Future<String> _load() async {
    final userProvider = context.read<UserProvider>();
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      try {
        await userProvider.loadUser(user.uid); // read-only
      } catch (e) {
        debugPrint('SetupPreviewGate: loadUser failed: $e');
      }
    }
    return userProvider.role;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String>(
      future: _role,
      builder: (context, snap) {
        if (!snap.hasData) return const ArahLoadingView();
        if (FirebaseAuth.instance.currentUser == null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!context.mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text(
                  'Preview: not signed in. UI only — saving will fail until you sign in once via the normal flow.'),
              duration: Duration(seconds: 6),
            ));
          });
        }
        return ProfileSetupScreen(role: snap.data!);
      },
    );
  }
}
