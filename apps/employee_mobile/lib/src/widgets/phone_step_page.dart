import 'package:flutter/material.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/employee_text_keys.dart';
import 'phone_widgets.dart';
import 'tablet_frame.dart';

/// The layout of the first-run screens: onboarding (Figma `1591:356`) and
/// sign-in and recovery (`1592:211`), 2026-11-13. The wordmark or a back
/// chevron with "n of 5" at the top, a title and a line under it, the
/// content, then the main button and a quiet link at the bottom. The same
/// calm style as Home.
class PhoneStepPage extends StatelessWidget {
  const PhoneStepPage({
    super.key,
    this.title,
    this.subtitle,
    this.onBack,
    this.showBack = false,
    this.step,
    this.large = false,
    this.contentGap = 24,
    this.fillsRoom = false,
    this.above,
    this.children = const [],
    this.note,
    this.action,
    this.link,
    this.bottomBar,
  });

  /// Onboarding's steps after the scan: "Is this you?" … "Set a password".
  static const stepCount = 5;

  /// `null` on a page whose message stands in the room ([PhoneCentredMessage]).
  final String? title;
  final String? subtitle;

  /// Shows the back chevron instead of the wordmark; `null` while busy.
  final VoidCallback? onBack;
  final bool showBack;

  /// "2 of 5" at the top right.
  final int? step;

  /// The bigger title of Welcome and Ready.
  final bool large;

  /// Between the subtitle and the content.
  final double contentGap;

  /// The content stretches to the main button: an [Expanded] child takes the
  /// room left (Welcome's picture). It never gets less than its own minimum
  /// height; then the page scrolls.
  final bool fillsRoom;

  /// Above the title: "Setup QR verified", or an error's icon.
  final Widget? above;
  final List<Widget> children;

  /// Above the main button: something wasn't saved.
  final Widget? note;
  final Widget? action;
  final Widget? link;

  /// The tab bar, on pages opened from a tab (Profile's pages).
  final Widget? bottomBar;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: JitanColors.warmWhite,
    body: SafeArea(
      child: TabletFrame(
        bar: bottomBar,
        compact: bottomBar == null,
        builder: (context, bar) => Padding(
          padding: const EdgeInsets.fromLTRB(24, 6, 24, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            // On a tablet the short column hugs its content, the button right
            // under it (Figma `1920:680`).
            mainAxisSize: _hugs(context) ? MainAxisSize.min : MainAxisSize.max,
            children: [
              Flexible(
                fit: _hugs(context) ? FlexFit.loose : FlexFit.tight,
                child: LayoutBuilder(
                  builder: (context, viewport) => SingleChildScrollView(
                    child: _fill(
                      viewport.maxHeight,
                      Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        height: 44,
                        child: Row(
                          children: [
                            if (showBack)
                              IconButton(
                                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                                onPressed: onBack,
                                padding: EdgeInsets.zero,
                                alignment: Alignment.centerLeft,
                                constraints: const BoxConstraints.tightFor(width: 44, height: 44),
                                icon: const PhoneBackIcon(),
                              )
                            else
                              const JitanWordmark(),
                            const Spacer(),
                            if (step case final n?)
                              Text(
                                context.t(EmployeeTextKeys.step, args: {'n': n, 'total': stepCount}),
                                style: JitanMobileTextStyles.label,
                              ),
                          ],
                        ),
                      ),
                      if (title case final title?) ...[
                        const SizedBox(height: 22),
                        if (above case final above?) ...[above, const SizedBox(height: 10)],
                        Semantics(
                          header: true,
                          child: Text(
                            title,
                            style: large
                                ? JitanMobileTextStyles.pageTitle.copyWith(fontSize: 34, letterSpacing: -1, height: 40 / 34)
                                : JitanMobileTextStyles.pageTitle,
                          ),
                        ),
                        if (subtitle case final subtitle?) ...[
                          const SizedBox(height: 8),
                          Text(subtitle, style: JitanMobileTextStyles.pageSubtitle),
                        ],
                        SizedBox(height: contentGap),
                      ],
                      ...children,
                      const SizedBox(height: 16),
                    ],
                      ),
                    ),
                  ),
                ),
              ),
              if (note case final note?) ...[note, const SizedBox(height: 12)],
              ?action,
              if (link case final link?) ...[if (action != null) const SizedBox(height: 4), Center(child: link)],
              if (bar case final bar?) ...[const SizedBox(height: 12), bar],
            ],
          ),
        ),
      ),
    ),
  );
}

extension on PhoneStepPage {
  /// Sign-in, setup and their errors on a tablet.
  bool _hugs(BuildContext context) => bottomBar == null && TabletFrame.isTablet(context);

  Widget _fill(double height, Widget column) => fillsRoom
      ? ConstrainedBox(
          constraints: BoxConstraints(minHeight: height),
          child: IntrinsicHeight(child: column),
        )
      : column;
}

/// An error page's message, centred in the room between the back arrow and
/// the button (product owner, 2026-12-21; Figma 1894:4): the sign, 24, the
/// title, 8, what happened, 12, what to do. Used with
/// `PhoneStepPage(fillsRoom: true)` and no page title.
class PhoneCentredMessage extends StatelessWidget {
  const PhoneCentredMessage({
    super.key,
    required this.tone,
    required this.title,
    required this.text,
    this.help,
  });

  final PhoneTone tone;
  final String title;
  final String text;
  final String? help;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        PhoneStatusIcon(tone: tone),
        const SizedBox(height: 24),
        Semantics(
          header: true,
          child: Text(title, textAlign: TextAlign.center, style: JitanMobileTextStyles.pageTitle),
        ),
        const SizedBox(height: 8),
        Text(text, textAlign: TextAlign.center, style: JitanMobileTextStyles.pageSubtitle),
        if (help case final help?) ...[
          const SizedBox(height: 12),
          Text(help, textAlign: TextAlign.center, style: JitanMobileTextStyles.detail),
        ],
      ],
    ),
  );
}

/// The round sign of an error page, 88 across: vermilion on its light tint
/// for a dead end; ink on warm grey for "wait" and "try again". Brand
/// colours only (product owner, 2026-12-21).
class PhoneStatusIcon extends StatelessWidget {
  const PhoneStatusIcon({super.key, required this.tone});

  static const size = 88.0;

  final PhoneTone tone;

  @override
  Widget build(BuildContext context) {
    final (background, color, icon) = switch (tone) {
      PhoneTone.error => (JitanColors.errorSurface, JitanColors.error, Icons.priority_high_rounded),
      PhoneTone.warning => (JitanColors.inputFill, JitanColors.ink, Icons.priority_high_rounded),
      PhoneTone.retry => (JitanColors.inputFill, JitanColors.ink, Icons.refresh_rounded),
    };
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: background, shape: BoxShape.circle),
      child: Icon(icon, size: 36, color: color),
    );
  }
}

enum PhoneTone { error, warning, retry }
