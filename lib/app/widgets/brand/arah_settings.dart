import 'package:flutter/material.dart';
import '../../theme/midnight_teal.dart';
import 'arah_motion.dart';

/// Midnight Teal building blocks shared by the Settings screens.
///
/// Promoted, unchanged in look, from the private widgets that used to live in
/// settings_screen.dart so that Settings and every screen it opens share one
/// header, one grouped-list style and one switch. Only Settings-area screens
/// use these.

/// Back button + page title, used at the top of every Settings screen.
class ArahSettingsHeader extends StatelessWidget {
  final String title;
  final VoidCallback? onBack;
  const ArahSettingsHeader({super.key, required this.title, this.onBack});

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
            onPressed: onBack ?? () => Navigator.maybePop(context),
          ),
          const SizedBox(width: MT.s4),
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: MT.font,
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                  color: MT.text,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Heading + one grouped card of rows, separated by inset hairlines.
class ArahSettingsSection extends StatelessWidget {
  final String title;
  final List<Widget> children;

  /// Heading colour. Sage by default; the danger zone passes [MT.error].
  final Color titleColor;

  /// Optional small explanation shown under the card.
  final String? footer;
  const ArahSettingsSection({
    super.key,
    required this.title,
    required this.children,
    this.titleColor = MT.sage,
    this.footer,
  });

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) {
        rows.add(const Padding(
          padding: EdgeInsets.only(left: 70),
          child: Divider(height: 1, thickness: 1, color: MT.border),
        ));
      }
      rows.add(children[i]);
    }

    return Padding(
      padding: const EdgeInsets.only(top: MT.s16, bottom: MT.s8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: MT.s8),
            child: Semantics(
              header: true,
              child: Text(
                title.toUpperCase(),
                style: MT.caption.copyWith(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.1,
                  color: titleColor,
                ),
              ),
            ),
          ),
          Material(
            color: MT.card,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(MT.radiusCard),
              side: const BorderSide(color: MT.border),
            ),
            child: Column(children: rows),
          ),
          if (footer != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, MT.s8, 4, 0),
              child: Text(footer!, style: MT.caption),
            ),
        ],
      ),
    );
  }
}

/// One settings row. Tappable rows get a ripple + a tiny press-in scale
/// (via [ArahPressable]); rows without [onTap] are plain information.
class ArahSettingsRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;

  /// Currently selected value, shown as a champagne pill (e.g. the role).
  final String? valueChip;

  /// Static value text for info rows (e.g. app version).
  final String? trailingText;

  /// Custom trailing control, e.g. an [ArahSwitch]. Replaces the chevron.
  final Widget? trailing;
  final bool destructive;

  const ArahSettingsRow({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.onTap,
    this.valueChip,
    this.trailingText,
    this.trailing,
    this.destructive = false,
  });

  @override
  Widget build(BuildContext context) {
    final tappable = onTap != null;
    final accent = destructive ? MT.error : MT.champagne;
    final titleColor = destructive ? MT.error : MT.text;

    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: MT.s16, vertical: 14),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color:
                  destructive ? MT.errorBg : MT.elevated.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 20, color: accent),
          ),
          const SizedBox(width: MT.s16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontFamily: MT.font,
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    height: 1.3,
                    color: titleColor,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(subtitle!, style: MT.caption),
                ],
              ],
            ),
          ),
          if (valueChip != null) ...[
            const SizedBox(width: MT.s8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: MT.champagne.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(20),
                border:
                    Border.all(color: MT.champagne.withValues(alpha: 0.45)),
              ),
              child: Text(
                valueChip!,
                style: MT.caption.copyWith(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: MT.champagne,
                ),
              ),
            ),
          ],
          if (trailingText != null) ...[
            const SizedBox(width: MT.s8),
            Text(trailingText!, style: MT.caption.copyWith(color: MT.sage)),
          ],
          if (trailing != null) ...[
            const SizedBox(width: MT.s8),
            trailing!,
          ] else if (tappable && !destructive) ...[
            const SizedBox(width: MT.s4),
            const Icon(Icons.chevron_right_rounded,
                size: 22, color: MT.textSecondary),
          ],
        ],
      ),
    );

    if (!tappable) return content;
    return ArahPressable(
      borderRadius: BorderRadius.zero,
      onTap: onTap,
      child: content,
    );
  }
}

/// Midnight Teal switch: champagne track when on, quiet outlined track when
/// off. The thumb stays high-contrast in both states.
class ArahSwitch extends StatelessWidget {
  final bool value;
  final ValueChanged<bool>? onChanged;
  const ArahSwitch({super.key, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Switch(
      value: value,
      onChanged: onChanged,
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? MT.bg
            : MT.textSecondary,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? MT.champagne
            : MT.card,
      ),
      trackOutlineColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? Colors.transparent
            : MT.border,
      ),
    );
  }
}

/// Floating toast with a state icon. Set [abovePinnedBar] on screens that
/// pin an action bar to the bottom so the toast never covers the button.
void arahShowToast(
  BuildContext context,
  String message, {
  bool isError = false,
  bool abovePinnedBar = false,
}) {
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
        margin: abovePinnedBar
            ? const EdgeInsets.fromLTRB(
                MT.pageHPadding,
                0,
                MT.pageHPadding,
                MT.buttonHeight + 36,
              )
            : null,
        duration: Duration(seconds: isError ? 5 : 3),
      ),
    );
}
