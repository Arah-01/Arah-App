import 'package:flutter/material.dart';
import '../../app/theme/midnight_teal.dart';
import '../../app/widgets/brand/arah_settings.dart';
import '../../app/widgets/brand/arah_ui.dart';

/// One numbered clause of a legal document.
class LegalSection {
  final String heading;
  final String body;
  const LegalSection(this.heading, this.body);
}

/// Shared reading layout for the Privacy Policy and Terms & Conditions.
///
/// Built for comfortable long-form reading: a narrow measure, generous line
/// height, numbered clauses with a quiet champagne index and no cards.
class LegalDocumentView extends StatelessWidget {
  final String title;
  final String intro;
  final List<LegalSection> sections;
  final String version;

  const LegalDocumentView({
    super.key,
    required this.title,
    required this.intro,
    required this.sections,
    required this.version,
  });

  static const TextStyle _bodyStyle = TextStyle(
    fontFamily: MT.font,
    fontSize: 15,
    height: 1.65,
    color: MT.textSecondary,
  );

  @override
  Widget build(BuildContext context) {
    return ArahScaffold(
      body: Column(
        children: [
          ArahSettingsHeader(title: title),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                MT.pageHPadding,
                MT.s8,
                MT.pageHPadding,
                MT.s32 + MT.s16,
              ),
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        intro,
                        style: _bodyStyle.copyWith(
                          fontSize: 16.5,
                          color: MT.text,
                        ),
                      ),
                      const SizedBox(height: 28),
                      for (var i = 0; i < sections.length; i++) ...[
                        _Clause(index: i + 1, section: sections[i]),
                        const SizedBox(height: 28),
                      ],
                      const Divider(height: 1, thickness: 1, color: MT.border),
                      const SizedBox(height: MT.s16),
                      Text(version, style: MT.caption),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Clause extends StatelessWidget {
  const _Clause({required this.index, required this.section});

  final int index;
  final LegalSection section;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 36,
            child: ExcludeSemantics(
              child: Text(
                index.toString().padLeft(2, '0'),
                style: MT.label.copyWith(
                  color: MT.champagne,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.6,
                ),
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    section.heading,
                    style: MT.title.copyWith(fontSize: 16.5),
                  ),
                ),
                const SizedBox(height: MT.s8),
                Text(section.body, style: LegalDocumentView._bodyStyle),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
