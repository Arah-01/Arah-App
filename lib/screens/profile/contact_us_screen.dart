import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../app/theme/midnight_teal.dart';
import '../../app/widgets/brand/arah_motion.dart';
import '../../app/widgets/brand/arah_settings.dart';
import '../../app/widgets/brand/arah_ui.dart';

class ContactUsScreen extends StatelessWidget {
  const ContactUsScreen({super.key});

  static const String _supportEmail = 'insidearah@gmail.com';
  static const String _linkedinCompanyUrl =
   'https://www.linkedin.com/company/arah-official/home/?viewAsMember=true';
  /// Launches [uri] directly instead of gating on `canLaunchUrl`, which
  /// returns false on Android 11+ / iOS unless the scheme is declared in the
  /// manifest / Info.plist, even when a handler exists. Any failure
  /// (false return or platform exception) shows a toast.
  Future<void> _launch(
    BuildContext context,
    Uri uri, {
    LaunchMode mode = LaunchMode.platformDefault,
    String errorMessage = "Couldn't open that link.",
  }) async {
    var launched = false;
    try {
      launched = await launchUrl(uri, mode: mode);
    } catch (_) {
      launched = false;
    }
    if (!launched && context.mounted) {
      arahShowToast(context, errorMessage, isError: true);
    }
  }

  Future<void> _openLink(BuildContext context, String url) =>
      _launch(context, Uri.parse(url));

  /// Opens a new compose screen addressed to the support email. The Uri is
  /// built with the constructor so the address is encoded correctly.
  /// No subject/body template exists in the project, so none is added.
Future<void> _openEmail(BuildContext context) async {
  final uri = Uri.https(
    'mail.google.com',
    '/mail/',
    {
      'view': 'cm',
      'to': _supportEmail,
    },
  );

  await _launch(
    context,
    uri,
    mode: LaunchMode.externalApplication,
    errorMessage: 'Could not open Gmail. Email: $_supportEmail',
  );
}

  @override
  Widget build(BuildContext context) {
    return ArahScaffold(
      body: Column(
        children: [
          const ArahSettingsHeader(title: 'Contact Us'),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                    MT.pageHPadding,
                    MT.s16,
                    MT.pageHPadding,
                    MT.s32,
                  ),
                  children: [
                    Text(
                      'We’d love to hear from you',
                      style: MT.display.copyWith(fontSize: 26),
                    ),
                    const SizedBox(height: MT.s8),
                    const Text(
                      'Reach the ARAH team through any of these channels.',
                      style: MT.body,
                    ),
                    const SizedBox(height: 28),
                    _ChannelTile(
                      icon: Icons.email_outlined,
                      title: 'Support Email',
                      subtitle: _supportEmail,
                      onTap: () => _openEmail(context),
                    ),
                    const SizedBox(height: MT.s12),
                    _ChannelTile(
                      icon: Icons.camera_alt_outlined,
                      title: 'Instagram',
                      subtitle: '@_arahco',
                      onTap: () =>
                          _openLink(context, 'https://instagram.com/_arahco'),
                    ),
                    const SizedBox(height: MT.s12),
                    _ChannelTile(
                      icon: Icons.work_outline,
                      title: 'LinkedIn',
                      subtitle: 'ARAH',
                      onTap: () => _openLink(context, _linkedinCompanyUrl),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One contact channel. A roomy tappable surface with an "opens elsewhere"
/// arrow, so it reads as a destination rather than a settings row.
class _ChannelTile extends StatelessWidget {
  const _ChannelTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ArahPressable(
      onTap: onTap,
      color: MT.card,
      side: const BorderSide(color: MT.border),
      borderRadius: BorderRadius.circular(MT.radiusCard),
      child: Padding(
        padding: const EdgeInsets.all(MT.s16 + MT.s4),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: const BoxDecoration(
                color: MT.elevated,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 24, color: MT.champagne),
            ),
            const SizedBox(width: MT.s16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontFamily: MT.font,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: MT.text,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(subtitle, style: MT.body.copyWith(fontSize: 14)),
                ],
              ),
            ),
            const SizedBox(width: MT.s8),
            const Icon(
              Icons.north_east_rounded,
              size: 18,
              color: MT.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}