import 'package:flutter/material.dart';
import '../../app/theme/midnight_teal.dart';
import '../../app/widgets/brand/arah_motion.dart';
import '../../app/widgets/brand/arah_settings.dart';
import '../../app/widgets/brand/arah_ui.dart';

class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _formKey = GlobalKey<FormState>();

  final currentPasswordController = TextEditingController();
  final newPasswordController = TextEditingController();
  final confirmPasswordController = TextEditingController();

  @override
  void dispose() {
    currentPasswordController.dispose();
    newPasswordController.dispose();
    confirmPasswordController.dispose();
    super.dispose();
  }

  void updatePassword() {
    if (!_formKey.currentState!.validate()) {
      arahScrollToFirstError(_formKey.currentContext!);
      return;
    }

    if (newPasswordController.text != confirmPasswordController.text) {
      arahShowToast(
        context,
        "Passwords don't match",
        isError: true,
        abovePinnedBar: true,
      );
      return;
    }

    // Firebase update password will be here

    arahShowToast(
      context,
      'Password updated successfully',
      abovePinnedBar: true,
    );
  }

  String? _validatePassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Required';
    }
    if (value.length < 6) {
      return 'Minimum 6 characters';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return ArahScaffold(
      body: Column(
        children: [
          const ArahSettingsHeader(title: 'Change Password'),
          Expanded(
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(
                MT.pageHPadding,
                MT.s16,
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
                        Text(
                          'Keep your account secure',
                          style: MT.display.copyWith(fontSize: 26),
                        ),
                        const SizedBox(height: MT.s8),
                        const Text(
                          'Choose a strong password and don’t share it '
                          'with anyone.',
                          style: MT.body,
                        ),
                        const SizedBox(height: 28),
                        ArahPasswordField(
                          controller: currentPasswordController,
                          label: 'Current Password',
                          hint: 'Enter your current password',
                          textInputAction: TextInputAction.next,
                          validator: _validatePassword,
                        ),
                        const SizedBox(height: 28),
                        ArahPasswordField(
                          controller: newPasswordController,
                          label: 'New Password',
                          hint: 'Enter your new password',
                          textInputAction: TextInputAction.next,
                          validator: _validatePassword,
                          onChanged: (_) => setState(() {}),
                          scrollPadding: const EdgeInsets.only(bottom: 120),
                        ),
                        const SizedBox(height: MT.s12),
                        _StrengthMeter(length: newPasswordController.text.length),
                        const SizedBox(height: 20),
                        ArahPasswordField(
                          controller: confirmPasswordController,
                          label: 'Confirm New Password',
                          hint: 'Re-enter your new password',
                          textInputAction: TextInputAction.done,
                          validator: _validatePassword,
                          onSubmitted: (_) => updatePassword(),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          ArahStickyActionBar(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: ArahPrimaryButton(
                  label: 'Update Password',
                  onPressed: updatePassword,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Strength bar + the minimum-length requirement, which ticks off live.
/// Levels are unchanged: under 6 characters is Weak, under 10 Medium,
/// otherwise Strong.
class _StrengthMeter extends StatelessWidget {
  const _StrengthMeter({required this.length});

  final int length;

  @override
  Widget build(BuildContext context) {
    final met = length >= 6;
    final (label, color) = length < 6
        ? ('Weak', MT.error)
        : length < 10
            ? ('Medium', MT.champagne)
            : ('Strong', MT.sage);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: TweenAnimationBuilder<double>(
                  tween: Tween<double>(end: (length / 12).clamp(0.0, 1.0)),
                  duration: arahDuration(context, 250),
                  curve: Curves.easeOut,
                  builder: (context, value, _) => LinearProgressIndicator(
                    value: value,
                    minHeight: 5,
                    backgroundColor: MT.border,
                    color: color,
                  ),
                ),
              ),
            ),
            const SizedBox(width: MT.s12),
            SizedBox(
              width: 56,
              child: Text(
                length == 0 ? '' : label,
                textAlign: TextAlign.end,
                style: MT.label.copyWith(color: color),
              ),
            ),
          ],
        ),
        const SizedBox(height: MT.s12),
        Row(
          children: [
            AnimatedSwitcher(
              duration: arahDuration(context, 180),
              child: Icon(
                met
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                key: ValueKey(met),
                size: 18,
                color: met ? MT.champagne : MT.textSecondary,
              ),
            ),
            const SizedBox(width: MT.s8),
            const Expanded(
              child: Text(
                'Password must be at least 6 characters long.',
                style: MT.caption,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
