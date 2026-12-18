import 'package:flutter/material.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_ui/jitan_ui.dart';

import 'terminal_styles.dart';

/// Every screen of the tablet: the wordmark, where this is, the language, and
/// [child] in the room that's left. Only what someone at the tablet needs: an
/// online dot says nothing while everything works.
///
/// Drawn for a screen 1280 × 800 (Figma `1747:2`) and scaled as a whole to
/// the tablet, so the words are as large on every tablet as they were drawn.
class TerminalPage extends StatelessWidget {
  const TerminalPage({
    super.key,
    required this.place,
    required this.child,
    required this.languages,
    required this.languageCode,
    required this.onLanguage,
    this.dark = false,
  });

  final String place;
  final Widget child;

  /// code → name; a language menu shows only when there is a choice.
  final Map<String, String> languages;
  final String languageCode;
  final ValueChanged<String> onLanguage;

  /// A result: the screen goes dark while it shows.
  final bool dark;

  static const designSize = Size(1280, 800);

  @override
  Widget build(BuildContext context) => Scaffold(
    // The screen is scaled as a whole: the keyboard takes room inside it
    // instead of shrinking everything.
    resizeToAvoidBottomInset: false,
    body: AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      color: dark ? JitanColors.ink : JitanColors.warmWhite,
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final scale = (constraints.maxWidth / designSize.width) < (constraints.maxHeight / designSize.height)
                ? constraints.maxWidth / designSize.width
                : constraints.maxHeight / designSize.height;
            if (scale <= 0 || !scale.isFinite) return const SizedBox.shrink();
            return FittedBox(
              child: SizedBox(
                width: constraints.maxWidth / scale,
                height: constraints.maxHeight / scale,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(56, 36, 56, 0),
                      child: Row(
                        children: [
                          JitanWordmark(style: JitanMobileTextStyles.logo.copyWith(fontSize: 28)),
                          const Spacer(),
                          Text(
                            place,
                            style: TerminalStyles.small.copyWith(
                              color: dark ? JitanColors.surface.withValues(alpha: 0.7) : JitanColors.inkMuted,
                            ),
                          ),
                          const SizedBox(width: 24),
                          _language(context),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom / scale),
                        child: child,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    ),
  );

  Widget _language(BuildContext context) {
    final current = context.t(CommonTextKeys.languageName(languageCode));
    final label = Text(
      current,
      style: TerminalStyles.small.copyWith(color: dark ? JitanColors.surface : JitanColors.ink, fontWeight: FontWeight.w500),
    );
    if (languages.length < 2) return label;
    final menu = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        label,
        // A choice: "English ▾" (Figma `1747:3`).
        const SizedBox(width: 2),
        Icon(Icons.arrow_drop_down, size: 22, color: dark ? JitanColors.surface : JitanColors.ink),
      ],
    );
    return PopupMenuButton<String>(
      onSelected: onLanguage,
      color: JitanColors.surface,
      tooltip: current,
      itemBuilder: (_) => [
        for (final MapEntry(key: code, value: name) in languages.entries) PopupMenuItem(value: code, child: Text(name)),
      ],
      child: menu,
    );
  }
}
