import 'package:flutter/material.dart';
import 'legal_document_view.dart';

class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const LegalDocumentView(
      title: 'Privacy Policy',
      intro: 'Arah respects your privacy and is committed to protecting '
          'your personal information.',
      sections: [
        LegalSection(
          'Information We Collect',
          'We collect information you provide when creating an account, '
              'completing your profile, posting tasks, communicating with '
              'other users, and using our services.',
        ),
        LegalSection(
          'How We Use Information',
          'Your information is used to provide and improve Arah services, '
              'connect buyers and sellers, and maintain a secure platform.',
        ),
        LegalSection(
          'Data Security',
          'We take reasonable measures to protect your information and keep '
              'your data secure.',
        ),
        LegalSection(
          'User Responsibility',
          'Users are responsible for keeping their account information '
              'accurate and secure.',
        ),
        LegalSection(
          'Changes To This Policy',
          'This Privacy Policy may be updated from time to time. Users will '
              'be informed of important changes.',
        ),
      ],
      version: 'Version 1.0',
    );
  }
}
