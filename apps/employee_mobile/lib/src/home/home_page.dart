import 'package:flutter/material.dart';
import 'package:jitan_ui/jitan_ui.dart';

import 'home_clock.dart';

/// The layout of every Home state (Figma `1836:2`): the logo, a title and a
/// line under it, the content (pull to refresh), then a note, the main
/// button, a quiet link and the tab bar, which stay where they are. Content
/// that doesn't fit scrolls under them and fades out above the button.
///
/// One spacing everywhere: 24 between blocks, 8 from the title to its line.
class HomePage extends StatelessWidget {
  const HomePage({
    super.key,
    required this.navBar,
    required this.onRefresh,
    this.above,
    this.title,
    this.subtitle,
    this.subtitleSpan,
    this.notice,
    this.children = const [],
    this.fill,
    this.note,
    this.action,
    this.link,
  });

  final Widget navBar;
  final Future<void> Function() onRefresh;

  /// Above the title: the initials on Profile.
  final Widget? above;
  final String? title;
  final String? subtitle;

  /// The subtitle with a part in another colour, in place of [subtitle].
  final InlineSpan? subtitleSpan;

  /// Under the subtitle: "Couldn't refresh · Try again".
  final Widget? notice;
  final List<Widget> children;

  /// After the children, taking exactly the rest of the page down to the
  /// button or the tab bar (the QR, centred between the employee code and
  /// the tab bar). The page then doesn't scroll past its height, so [fill]
  /// fits itself into the room it gets (a `LayoutBuilder`).
  final Widget? fill;

  /// Above the main button: something wasn't saved.
  final Widget? note;
  final Widget? action;
  final Widget? link;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: JitanColors.warmWhite,
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 10, 24, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: RefreshIndicator(
                color: JitanColors.ink,
                onRefresh: onRefresh,
                child: LayoutBuilder(
                  // A card scrolling under the button fades out instead of
                  // being cut through.
                  builder: (context, viewport) => ShaderMask(
                    blendMode: BlendMode.dstIn,
                    shaderCallback: (bounds) => LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: const [Color(0xFF000000), Color(0xFF000000), Color(0x00000000)],
                      stops: [0, bounds.height <= _fade ? 0 : 1 - _fade / bounds.height, 1],
                    ).createShader(bounds),
                    child: SingleChildScrollView(physics: const AlwaysScrollableScrollPhysics(), child: _content(viewport.maxHeight)),
                  ),
                ),
              ),
            ),
            if (note case final note?) ...[note, const SizedBox(height: 12)],
            ?action,
            if (link case final link?) Center(child: link) else const SizedBox(height: 12),
            navBar,
          ],
        ),
      ),
    ),
  );

  static const _fade = 24.0;

  Widget _content(double viewportHeight) {
    final column = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Align(alignment: Alignment.centerLeft, child: JitanWordmark()),
        const SizedBox(height: 24),
        if (above case final above?) ...[Align(alignment: Alignment.centerLeft, child: above), const SizedBox(height: 16)],
        if (title case final title?) Semantics(header: true, child: Text(title, style: JitanMobileTextStyles.pageTitle)),
        if (subtitleSpan case final span?) ...[
          const SizedBox(height: 8),
          Text.rich(span, style: JitanMobileTextStyles.pageSubtitle),
        ] else if (subtitle case final subtitle?) ...[
          const SizedBox(height: 8),
          Text(subtitle, style: JitanMobileTextStyles.pageSubtitle),
        ],
        if (notice case final notice?) ...[const SizedBox(height: 4), notice],
        if (title != null || subtitle != null || subtitleSpan != null) const SizedBox(height: 24),
        ...children,
        if (fill case final fill?)
          Expanded(child: fill)
        else
          // Room at the end, so the last block scrolls clear
          // of the button below it.
          const SizedBox(height: 24),
      ],
    );
    if (fill == null) return column;
    return SizedBox(height: viewportHeight, child: column);
  }
}

/// The grey shapes shown while the day loads.
class HomeSkeleton extends StatelessWidget {
  const HomeSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    Widget block(double height, {double? width, double radius = 8}) => Container(
      height: height,
      width: width,
      decoration: BoxDecoration(color: JitanColors.inputFill, borderRadius: BorderRadius.circular(radius)),
    );
    return Semantics(
      label: MaterialLocalizations.of(context).refreshIndicatorSemanticLabel,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          block(30, width: 220),
          const SizedBox(height: 8),
          block(30, width: 120),
          const SizedBox(height: 8),
          block(16, width: 200),
          const SizedBox(height: 24),
          Center(child: block(HomeClock.size, width: HomeClock.size, radius: HomeClock.size / 2)),
        ],
      ),
    );
  }
}
