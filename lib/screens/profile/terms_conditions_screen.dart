import 'package:flutter/material.dart';
import 'legal_document_view.dart';

class TermsConditionsScreen extends StatelessWidget {
  const TermsConditionsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const LegalDocumentView(
      title: 'Terms & Conditions',
      intro: 'Welcome to Arah.\n\n'
          'By using Arah, you agree to follow these terms and conditions.',
      sections: [
        LegalSection(
          'User Accounts',
          'Users must provide accurate information and are responsible for '
              'their account activities.',
        ),
        LegalSection(
          'Platform Usage',
          'Arah provides a platform that connects buyers and sellers. Users '
              'should communicate and work responsibly.',
        ),
        LegalSection(
          'Prohibited Activities',
          "Users must not use the platform for illegal activities or misuse "
              "other users' information.",
        ),
        LegalSection(
          'Transactions',
          'Users are responsible for agreements and interactions made '
              'through the platform.',
        ),
        LegalSection(
          'Updates',
          'These terms may be updated in the future as Arah grows.',
        ),
      ],
      version: 'Version 1.0',
    );
  }
}
