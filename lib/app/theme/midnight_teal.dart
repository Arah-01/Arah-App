import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;

/// -----------------------------------------------------------------------
/// MidnightTeal — ARAH's new visual identity (Phase 1: pre-Home screens).
/// -----------------------------------------------------------------------
/// Single source of truth for the Midnight Teal palette, type scale, radii,
/// spacing and control sizes. It is deliberately SEPARATE from [AppTheme]
/// so the not-yet-redesigned sections (Home, Orders, Chat, Profile...) keep
/// working unchanged. Pre-Home screens opt in through [ArahScaffold], which
/// wraps them in [MidnightTeal.theme]. When the later phases start, these
/// tokens can be folded into AppTheme.
/// -----------------------------------------------------------------------
class MT {
  MT._();

  // Palette
  static const Color bg = Color(0xFF092D30);
  static const Color bgGlow = Color(0xFF0F3A3D); // top-of-screen gradient tint
  static const Color card = Color(0xFF123D3E);
  static const Color elevated = Color(0xFF1B5050);
  static const Color champagne = Color(0xFFCBB99D);
  static const Color sage = Color(0xFF9CB8B2);
  static const Color text = Color(0xFFE4EDE8);
  static const Color textSecondary = Color(0xFFA8BCB6);
  static const Color border = Color(0xFF254B49);

  // Semantic (soft coral keeps >5:1 contrast on card/bg; no pure red).
  static const Color error = Color(0xFFEE9A90);
  static const Color errorBg = Color(0x24EE9A90);
  static const Color success = sage;

  // Radii
  static const double radiusField = 16;
  static const double radiusButton = 16;
  static const double radiusCard = 20;

  // Sizes
  static const double buttonHeight = 54;
  static const double fieldHeight = 56;
  static const double pageHPadding = 24;

  // Spacing scale
  static const double s4 = 4, s8 = 8, s12 = 12, s16 = 16, s24 = 24, s32 = 32;

  // Typography (Poppins is already bundled by the app)
  static const String font = 'Poppins';
  static const TextStyle display = TextStyle(
    fontFamily: font, fontSize: 30, fontWeight: FontWeight.w600,
    height: 1.2, letterSpacing: -0.5, color: text,
  );
  static const TextStyle title = TextStyle(
    fontFamily: font, fontSize: 18, fontWeight: FontWeight.w600,
    height: 1.3, color: text,
  );
  static const TextStyle body = TextStyle(
    fontFamily: font, fontSize: 15, fontWeight: FontWeight.w400,
    height: 1.5, color: textSecondary,
  );
  static const TextStyle label = TextStyle(
    fontFamily: font, fontSize: 13, fontWeight: FontWeight.w500,
    height: 1.3, letterSpacing: 0.2, color: text,
  );
  static const TextStyle caption = TextStyle(
    fontFamily: font, fontSize: 12.5, fontWeight: FontWeight.w400,
    height: 1.4, color: textSecondary,
  );
  static const TextStyle button = TextStyle(
    fontFamily: font, fontSize: 16, fontWeight: FontWeight.w600, height: 1.2,
  );

  /// Scoped dark theme applied to every Midnight Teal screen, its dialogs
  /// and snackbars. Does not touch AppTheme.
  static ThemeData get theme {
    final scheme = ColorScheme.dark(
      primary: champagne,
      onPrimary: bg,
      secondary: sage,
      onSecondary: bg,
      surface: card,
      onSurface: text,
      onSurfaceVariant: textSecondary,
      outline: border,
      outlineVariant: border,
      error: error,
      onError: bg,
    );
    OutlineInputBorder b(Color c, [double w = 1]) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusField),
          borderSide: BorderSide(color: c, width: w),
        );
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      fontFamily: font,
      colorScheme: scheme,
      scaffoldBackgroundColor: bg,
      canvasColor: bg,
      dividerColor: border,
      splashColor: champagne.withOpacity(0.08),
      highlightColor: Colors.transparent,
      textTheme: const TextTheme(
        headlineLarge: display,
        titleLarge: title,
        bodyLarge: TextStyle(fontFamily: font, fontSize: 16, color: text),
        bodyMedium: body,
        bodySmall: caption,
        labelLarge: label,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: card,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        hintStyle: body.copyWith(fontSize: 14),
        errorStyle: caption.copyWith(color: error),
        prefixIconColor: textSecondary,
        suffixIconColor: textSecondary,
        border: b(border),
        enabledBorder: b(border),
        focusedBorder: b(champagne, 1.6),
        errorBorder: b(error),
        focusedErrorBorder: b(error, 1.6),
        disabledBorder: b(border.withOpacity(0.5)),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: champagne,
        selectionColor: champagne.withOpacity(0.3),
        selectionHandleColor: champagne,
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: champagne,
          textStyle: const TextStyle(
              fontFamily: font, fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: card,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: title,
        contentTextStyle: body,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: border),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: elevated,
        contentTextStyle: const TextStyle(
            fontFamily: font, fontSize: 14, color: text),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14)),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: champagne),
    );
  }

  static const SystemUiOverlayStyle overlay = SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    statusBarBrightness: Brightness.dark,
    systemNavigationBarColor: bg,
    systemNavigationBarIconBrightness: Brightness.light,
  );
}
