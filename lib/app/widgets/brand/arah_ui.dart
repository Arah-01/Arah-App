import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/midnight_teal.dart';
import '../../brand/arah_logo.dart';
import 'arah_motion.dart';
/// Midnight Teal design-system components for the pre-Home flow.
/// All colors / radii / sizes come from [MT]; screens never hardcode them.

/// Common page: scoped Midnight Teal theme, status-bar style, soft top glow
/// and a safe, keyboard-friendly body.
class ArahScaffold extends StatelessWidget {
  final Widget body;
  final bool safeArea;
  const ArahScaffold({super.key, required this.body, this.safeArea = true});

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: MT.theme,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: MT.overlay,
        child: Scaffold(
          backgroundColor: MT.bg,
          body: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(0, -1.1),
                radius: 1.0,
                colors: [MT.bgGlow, MT.bg],
              ),
            ),
            child: safeArea ? SafeArea(child: body) : body,
          ),
        ),
      ),
    );
  }
}

enum _Variant { primary, secondary, outlined }

class _ArahButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final IconData? icon;
  final _Variant variant;
  const _ArahButton({
    required this.label,
    required this.onPressed,
    required this.loading,
    required this.icon,
    required this.variant,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !loading;
    final Color fg;
    final Color bgc;
    BorderSide side = BorderSide.none;
    switch (variant) {
      case _Variant.primary:
        fg = MT.bg;
        bgc = MT.champagne;
        break;
      case _Variant.secondary:
        fg = MT.text;
        bgc = MT.elevated;
        break;
      case _Variant.outlined:
        fg = MT.sage;
        bgc = Colors.transparent;
        side = const BorderSide(color: MT.border, width: 1.4);
        break;
    }
    final style = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(Size.fromHeight(MT.buttonHeight)),
      elevation: const WidgetStatePropertyAll(0),
      shape: WidgetStatePropertyAll(RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(MT.radiusButton),
        side: side,
      )),
      textStyle: const WidgetStatePropertyAll(MT.button),
      backgroundColor: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.disabled) && !loading
              ? (variant == _Variant.primary
                  ? MT.champagne.withOpacity(0.28)
                  : bgc.withOpacity(0.5))
              : bgc),
      foregroundColor: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.disabled) && !loading
              ? fg.withOpacity(variant == _Variant.primary ? 0.6 : 0.45)
              : fg),
      overlayColor: WidgetStatePropertyAll(fg.withOpacity(0.08)),
    );
    final child = loading
        ? SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2.4, color: fg),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[Icon(icon, size: 20), const SizedBox(width: 8)],
              Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
            ],
          );
    return SizedBox(
      width: double.infinity,
      height: MT.buttonHeight,
      child: variant == _Variant.outlined
          ? OutlinedButton(
              onPressed: enabled ? onPressed : (loading ? () {} : null),
              style: style,
              child: child)
          : FilledButton(
              // While loading keep the button visually "on" but inert.
              onPressed: enabled ? onPressed : (loading ? () {} : null),
              style: style,
              child: child),
    );
  }
}

class ArahPrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final IconData? icon;
  const ArahPrimaryButton(
      {super.key, required this.label, this.onPressed, this.loading = false, this.icon});
  @override
  Widget build(BuildContext context) => _ArahButton(
      label: label, onPressed: onPressed, loading: loading, icon: icon,
      variant: _Variant.primary);
}

class ArahSecondaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final IconData? icon;
  const ArahSecondaryButton(
      {super.key, required this.label, this.onPressed, this.loading = false, this.icon});
  @override
  Widget build(BuildContext context) => _ArahButton(
      label: label, onPressed: onPressed, loading: loading, icon: icon,
      variant: _Variant.secondary);
}

class ArahOutlinedButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final IconData? icon;
  const ArahOutlinedButton(
      {super.key, required this.label, this.onPressed, this.loading = false, this.icon});
  @override
  Widget build(BuildContext context) => _ArahButton(
      label: label, onPressed: onPressed, loading: loading, icon: icon,
      variant: _Variant.outlined);
}

/// Text input with a clearly visible label above the field.
/// Validators / controllers are supplied by the screen unchanged.
class ArahTextField extends StatelessWidget {
  final TextEditingController? controller;
  final String label;
  final String? hint;
  final IconData? icon;
  final bool obscure;
  final Widget? suffixIcon;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final String? Function(String?)? validator;
  final void Function(String)? onChanged;
  final void Function(String)? onSubmitted;
  final Iterable<String>? autofillHints;
  final bool enabled;

  /// Extra room kept around the field when the keyboard opens and the page
  /// scrolls it into view. Use a large bottom value on fields that show
  /// helper rows underneath (e.g. password requirements).
  final EdgeInsets? scrollPadding;

  /// Optional multi-line / length / input behaviour. All default to the
  /// previous single-line behaviour, so existing screens are unaffected.
  final int? maxLines;
  final int? minLines;
  final int? maxLength;
  final List<TextInputFormatter>? inputFormatters;
  final TextCapitalization textCapitalization;
  final bool autocorrect;
  final bool autofocus;
  const ArahTextField({
    super.key,
    this.controller,
    required this.label,
    this.hint,
    this.icon,
    this.obscure = false,
    this.suffixIcon,
    this.keyboardType,
    this.textInputAction,
    this.validator,
    this.onChanged,
    this.onSubmitted,
    this.autofillHints,
    this.enabled = true,
    this.scrollPadding,
    this.maxLines = 1,
    this.minLines,
    this.maxLength,
    this.inputFormatters,
    this.textCapitalization = TextCapitalization.none,
    this.autocorrect = true,
    this.autofocus = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 8),
          child: Text(label, style: MT.label),
        ),
        TextFormField(
          scrollPadding: scrollPadding ?? const EdgeInsets.all(20.0),
          controller: controller,
          enabled: enabled,
          obscureText: obscure,
          keyboardType: keyboardType,
          textInputAction: textInputAction,
          validator: validator,
          onChanged: onChanged,
          onFieldSubmitted: onSubmitted,
          autofillHints: autofillHints,
          // A password field is always single-line (Flutter asserts on this).
          maxLines: obscure ? 1 : maxLines,
          minLines: obscure ? null : minLines,
          maxLength: maxLength,
          inputFormatters: inputFormatters,
          textCapitalization: textCapitalization,
          autocorrect: autocorrect,
          autofocus: autofocus,
          cursorColor: MT.champagne,
          style: const TextStyle(
              fontFamily: MT.font, fontSize: 15, color: MT.text),
          decoration: InputDecoration(
            hintText: hint,
            prefixIcon: icon == null ? null : Icon(icon, size: 20),
            suffixIcon: suffixIcon,
            counterStyle: MT.caption,
            constraints: const BoxConstraints(minHeight: MT.fieldHeight),
          ),
        ),
      ],
    );
  }
}

/// Password input with its own show/hide toggle.
class ArahPasswordField extends StatefulWidget {
  final TextEditingController? controller;
  final String label;
  final String? hint;
  final TextInputAction? textInputAction;
  final String? Function(String?)? validator;
  final void Function(String)? onChanged;
  final void Function(String)? onSubmitted;
  final EdgeInsets? scrollPadding;
  const ArahPasswordField({
    super.key,
    this.controller,
    this.label = 'Password',
    this.hint,
    this.textInputAction,
    this.validator,
    this.onChanged,
    this.onSubmitted,
    this.scrollPadding,
  });

  @override
  State<ArahPasswordField> createState() => _ArahPasswordFieldState();
}

class _ArahPasswordFieldState extends State<ArahPasswordField> {
  bool _obscure = true;
  @override
  Widget build(BuildContext context) {
    return ArahTextField(
      controller: widget.controller,
      label: widget.label,
      hint: widget.hint,
      icon: Icons.lock_outline_rounded,
      obscure: _obscure,
      textInputAction: widget.textInputAction,
      validator: widget.validator,
      onChanged: widget.onChanged,
      onSubmitted: widget.onSubmitted,
      scrollPadding: widget.scrollPadding,
      autofillHints: const [AutofillHints.password],
      suffixIcon: IconButton(
        tooltip: _obscure ? 'Show password' : 'Hide password',
        icon: Icon(_obscure
            ? Icons.visibility_off_outlined
            : Icons.visibility_outlined),
        onPressed: () => setState(() => _obscure = !_obscure),
      ),
    );
  }
}

/// Social sign-in button (not wired anywhere: the app has no social auth).
class ArahSocialButton extends StatelessWidget {
  final String label;
  final Widget leading;
  final VoidCallback? onPressed;
  const ArahSocialButton(
      {super.key, required this.label, required this.leading, this.onPressed});
  @override
  Widget build(BuildContext context) => ArahOutlinedButton(
      label: label, onPressed: onPressed);
}

/// Step / page progress dots. Active dot stretches into a champagne pill.
class ArahProgressIndicator extends StatelessWidget {
  final int count;
  final int index;
  const ArahProgressIndicator({super.key, required this.count, required this.index});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Step ${index + 1} of $count',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(count, (i) {
          final active = i == index;
          return AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOut,
            margin: const EdgeInsets.symmetric(horizontal: 3),
            width: active ? 24 : 8,
            height: 8,
            decoration: BoxDecoration(
              color: active ? MT.champagne : MT.border,
              borderRadius: BorderRadius.circular(4),
            ),
          );
        }),
      ),
    );
  }
}

/// Inline error banner.
class ArahErrorBanner extends StatelessWidget {
  final String message;
  const ArahErrorBanner({super.key, required this.message});
  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: MT.errorBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: MT.error.withOpacity(0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.error_outline_rounded, color: MT.error, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(message,
                style: MT.caption.copyWith(color: MT.error, fontSize: 13)),
          ),
        ],
      ),
    );
  }
}

/// Full-screen branded loading state (calm pulse of the symbol, no spinner).
class ArahLoadingView extends StatefulWidget {
  const ArahLoadingView({super.key});
  @override
  State<ArahLoadingView> createState() => _ArahLoadingViewState();
}

class _ArahLoadingViewState extends State<ArahLoadingView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1400));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.stop();
      _c.value = 1;
    } else if (!_c.isAnimating) {
      _c.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ArahScaffold(
      body: Center(
        child: FadeTransition(
          opacity: Tween(begin: 0.45, end: 1.0)
              .animate(CurvedAnimation(parent: _c, curve: Curves.easeInOut)),
          child: const ArahSymbol(size: 64),
        ),
      ),
    );
  }
}

/// Full-screen branded error state with retry.
class ArahErrorView extends StatelessWidget {
  final String title;
  final String message;
  final VoidCallback onRetry;
  const ArahErrorView({
    super.key,
    required this.title,
    required this.message,
    required this.onRetry,
  });
  @override
  Widget build(BuildContext context) {
    return ArahScaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off_rounded, size: 44, color: MT.sage),
              const SizedBox(height: 16),
              Text(title, style: MT.title, textAlign: TextAlign.center),
              const SizedBox(height: 8),
              Text(message, style: MT.body, textAlign: TextAlign.center),
              const SizedBox(height: 24),
              SizedBox(
                  width: 200,
                  child: ArahPrimaryButton(label: 'Retry', onPressed: onRetry)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Selectable pill for categories and filters (promoted from Buyer Home's
/// private `_Pill`, so Buyer and Seller Home share one look).
///
/// Selected = elevated fill, sage border, brighter bolder label. Fill, border
/// and label cross-fade over 160ms (instant under reduced motion).
/// [leading] / [trailing] are optional small widgets (icon, clear button).
class ArahChoicePill extends StatelessWidget {
  final String label;
  final bool selected;
  final bool compact;
  final VoidCallback onTap;
  final Widget? leading;
  final Widget? trailing;

  const ArahChoicePill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.compact = false,
    this.leading,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final fg = selected ? MT.text : MT.textSecondary;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        excludeSemantics: true,
        child: Material(
          animationDuration: arahDuration(context, 160),
          color: selected ? MT.elevated : Colors.transparent,
          shape: StadiumBorder(
            side: BorderSide(
              color: selected ? MT.sage.withValues(alpha: 0.55) : MT.border,
            ),
          ),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: onTap,
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 14 : 18,
                vertical: compact ? 8 : 11,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (leading != null) ...[leading!, const SizedBox(width: 6)],
                  AnimatedDefaultTextStyle(
                    duration: arahDuration(context, 160),
                    style: MT.label.copyWith(
                      fontSize: compact ? 12.5 : 13.5,
                      fontWeight:
                          selected ? FontWeight.w600 : FontWeight.w500,
                      color: fg,
                    ),
                    child: Text(label),
                  ),
                  if (trailing != null) ...[
                    const SizedBox(width: 6),
                    trailing!,
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Centered icon + title + message + one or more actions. Used for the
/// empty / error states of the home feeds (promoted from Buyer Home's
/// private `_CenteredState`, now with a list of actions).
class ArahStateView extends StatelessWidget {
  final Widget icon;
  final String title;
  final String message;
  final List<Widget> actions;

  const ArahStateView({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actions = const [],
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 24, 32, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          icon,
          const SizedBox(height: 16),
          Text(title, style: MT.title, textAlign: TextAlign.center),
          const SizedBox(height: 8),
          Text(message, style: MT.body, textAlign: TextAlign.center),
          if (actions.isNotEmpty) const SizedBox(height: 24),
          for (var i = 0; i < actions.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 260),
              child: actions[i],
            ),
          ],
        ],
      ),
    );
  }
}

/// Bottom action area for forms. Place it as the LAST child of a Column
/// inside the Scaffold body, under an Expanded scroll view:
///
///     Column(children: [Expanded(child: SingleChildScrollView(...)),
///                       ArahStickyActionBar(child: ArahPrimaryButton(...))])
///
/// The Scaffold shrinks its body when the keyboard opens, so the bar rides
/// directly above the keyboard and the scroll view above it shrinks too:
/// the button is always visible and never covers a field.
class ArahStickyActionBar extends StatelessWidget {
  final Widget child;
  const ArahStickyActionBar({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: MT.bg,
        border: Border(top: BorderSide(color: MT.border)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
            MT.pageHPadding, 12, MT.pageHPadding, 12),
        child: child,
      ),
    );
  }
}

/// "Nothing matches" state for a search / filtered task feed (Buyer and
/// Seller Home). Offers only the actions that apply to what is narrowing the
/// list:
///  - search text active  -> "Try a broader search" (clears the text only)
///  - category / filters  -> "Clear filters" (keeps the search text)
///  - both                -> plus "Explore all tasks" (resets everything)
class ArahNoResultsState extends StatelessWidget {
  final bool hasSearch;

  /// Category, sub-category or Filters-sheet options are active.
  final bool hasFilters;
  final VoidCallback onBroadenSearch;
  final VoidCallback onClearFilters;
  final VoidCallback onExploreAll;

  const ArahNoResultsState({
    super.key,
    required this.hasSearch,
    required this.hasFilters,
    required this.onBroadenSearch,
    required this.onClearFilters,
    required this.onExploreAll,
  });

  @override
  Widget build(BuildContext context) {
    final actions = <Widget>[
      if (hasSearch)
        ArahPrimaryButton(
            label: 'Try a broader search',
            icon: Icons.search_rounded,
            onPressed: onBroadenSearch),
      if (hasFilters)
        _button(
            primary: !hasSearch,
            label: 'Clear filters',
            icon: Icons.filter_alt_off_outlined,
            onTap: onClearFilters),
      if (hasSearch && hasFilters)
        ArahOutlinedButton(
            label: 'Explore all tasks',
            icon: Icons.explore_outlined,
            onPressed: onExploreAll),
    ];
    return ArahStateView(
      icon: const ArahSymbol(size: 52, color: MT.elevated),
      title: 'Nothing matches yet',
      message: hasSearch
          ? 'No tasks match your search. Try fewer or different words.'
          : 'No tasks match these filters. Clear them to see more.',
      actions: actions.isEmpty
          ? [ArahPrimaryButton(label: 'Explore all tasks', onPressed: onExploreAll)]
          : actions,
    );
  }

  static Widget _button({
    required bool primary,
    required String label,
    required IconData icon,
    required VoidCallback onTap,
  }) =>
      primary
          ? ArahPrimaryButton(label: label, icon: icon, onPressed: onTap)
          : ArahOutlinedButton(label: label, icon: icon, onPressed: onTap);
}

/// After a failed `Form.validate()`: scrolls the first field that shows an
/// error into view. Needed when the submit button is pinned outside the
/// scroll area, because the user may be looking at a different part of the
/// form than the one that failed.
void arahScrollToFirstError(BuildContext formContext) {
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!formContext.mounted) return;
    FormFieldState<dynamic>? first;
    void visit(Element e) {
      if (first != null) return;
      if (e is StatefulElement) {
        final st = e.state;
        if (st is FormFieldState && st.hasError) {
          first = st;
          return;
        }
      }
      e.visitChildren(visit);
    }

    (formContext as Element).visitChildren(visit);
    final target = first;
    if (target == null || !target.context.mounted) return;
    Scrollable.ensureVisible(
      target.context,
      alignment: 0.15,
      duration: arahDuration(formContext, 250),
      curve: Curves.easeOut,
    );
  });
}