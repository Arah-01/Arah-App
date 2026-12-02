import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../app/brand/arah_logo.dart';
import '../../app/theme/midnight_teal.dart';
import '../../app/widgets/brand/arah_ui.dart';
import '../auth/login_screen.dart';
import '../../utils/seller_rules.dart';

class RoleSelectionScreen extends StatefulWidget {
  const RoleSelectionScreen({super.key});

  @override
  State<RoleSelectionScreen> createState() => _RoleSelectionScreenState();
}

class _RoleSelectionScreenState extends State<RoleSelectionScreen> {
  int selectedRole = -1; // 0: Buyer, 1: Seller, 2: Both

  // Same content as before; the emoji placeholders are replaced by icons.
  final List<Map<String, Object>> roles = [
    {
      "title": "Buyer - Hire talent",
      "desc": "I want to post tasks and find skilled students.",
      "icon": Icons.assignment_outlined,
    },
    {
      "title": "Seller - Offer skills",
      "desc": "I want to offer my skills and find freelance tasks.",
      "icon": Icons.auto_awesome_outlined,
    },
    {
      "title": "Both",
      "desc": "I want to both hire and work.",
      "icon": Icons.swap_horiz_rounded,
    },
  ];

  Future<void> _continue() async {
    final roleTitle =
        (roles[selectedRole]["title"] as String).split(" - ")[0]; // Buyer/Seller/Both

    // Persist selected role so LoginScreen/SignupScreen can read it
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('selected_role', roleTitle);
    // Mark onboarding as seen so returning logged-out users go straight to
    // Login next time instead of being asked to pick a role again — see
    // AuthGate.
    await prefs.setBool('has_seen_onboarding', true);

    if (!mounted) return;
    // Flow: RoleSelection → Login → (Signup) → ProfileSetup → Home
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ArahScaffold(
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: MT.pageHPadding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 28),
            const Center(child: ArahLogo(symbolSize: 56)),
            const SizedBox(height: 32),
            const Text('Choose your workspace', style: MT.display),
            const SizedBox(height: 8),
            const Text(
              'How do you plan to use Arah? You can change this later.',
              style: MT.body,
            ),
            const SizedBox(height: 8),
            // Age isn't known yet at this stage (date of birth is collected
            // in Profile Setup, where the rule is actually enforced), so
            // just set the expectation up front.
            Text(SellerRules.generalNotice, style: MT.caption),
            const SizedBox(height: 24),
            Expanded(
              child: ListView.separated(
                physics: const BouncingScrollPhysics(),
                itemCount: roles.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final r = roles[index];
                  return _RoleCard(
                    title: r["title"] as String,
                    desc: r["desc"] as String,
                    icon: r["icon"] as IconData,
                    selected: selectedRole == index,
                    onTap: () => setState(() => selectedRole = index),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            ArahPrimaryButton(
              label: 'Continue',
              onPressed: selectedRole != -1 ? _continue : null,
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}

class _RoleCard extends StatelessWidget {
  final String title;
  final String desc;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  const _RoleCard({
    required this.title,
    required this.desc,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: '$title. $desc',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: selected ? MT.elevated : MT.card,
            borderRadius: BorderRadius.circular(MT.radiusCard),
            border: Border.all(
              color: selected ? MT.champagne : MT.border,
              width: selected ? 1.6 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: selected ? MT.champagne : MT.bg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon,
                    size: 22, color: selected ? MT.bg : MT.champagne),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: MT.title.copyWith(fontSize: 16)),
                    const SizedBox(height: 4),
                    Text(desc, style: MT.caption.copyWith(fontSize: 13)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              AnimatedOpacity(
                duration: const Duration(milliseconds: 200),
                opacity: selected ? 1 : 0,
                child: const Icon(Icons.check_circle_rounded,
                    color: MT.champagne, size: 22),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
