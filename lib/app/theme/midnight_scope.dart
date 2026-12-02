import 'package:flutter/material.dart';
import 'app_theme.dart';
import 'midnight_teal.dart';

/// Midnight Teal for the Home phase.
///
/// [MT.theme] was built for the pre-Home screens (Splash, Onboarding, Auth,
/// Setup). Home still shares widgets with not-yet-redesigned screens — the
/// Filters sheet reads `AppTheme.colorsOf(context)` and `theme.cardColor`,
/// bottom sheets read `bottomSheetTheme` — so on its own [MT.theme] would
/// leave those widgets falling back to the light AppTheme colours.
///
/// [MTScope.theme] is [MT.theme] plus exactly those bridges. It is now the
/// single application theme (set on MaterialApp in main.dart); there is no
/// light/dark switching any more. Screens that still wrap themselves in it
/// are simply redundant, not wrong.
class MTScope {
  MTScope._();

  static final ThemeData theme = MT.theme.copyWith(
    cardColor: MT.card,
    iconTheme: const IconThemeData(color: MT.text, size: 24),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: MT.card,
      modalBackgroundColor: MT.card,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: MT.border,
    ),
    extensions: const <ThemeExtension<dynamic>>[_colors],
  );

  /// Maps the semantic tokens shared widgets read via
  /// `AppTheme.colorsOf(context)` onto the Midnight Teal palette.
  static const AppColors _colors = AppColors(
    background: MT.bg,
    surface: MT.card,
    card: MT.card,
    mainText: MT.text,
    secondaryText: MT.textSecondary,
    border: MT.border,
    searchBackground: MT.card,
    chipBackground: MT.card,
    chipSelectedBackground: MT.elevated,
    chipSelectedText: MT.text,
    chipText: MT.text,
    success: MT.sage,
    successBackground: Color(0x249CB8B2),
    error: MT.error,
    errorBackground: MT.errorBg,
    warning: MT.champagne,
    warningBackground: Color(0x24CBB99D),
    info: MT.sage,
    shadow: Color(0x66000000),
  );
}
