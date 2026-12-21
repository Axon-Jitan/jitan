import 'package:flutter/material.dart';
import 'package:jitan_ui/jitan_ui.dart';

// The building blocks of the calm phone pages (Figma `1585:2`, `1588:2`,
// 2026-11-12): a white grouped list, a quiet link and a red note.

/// Rows with a thin line between them: in a white rounded card, as in iOS
/// Settings, or [PhoneListCard.plain] on the page itself, from margin to
/// margin (Figma `1875:2`).
class PhoneListCard extends StatelessWidget {
  const PhoneListCard({super.key, required this.children, this.padding = const EdgeInsets.symmetric(horizontal: 18)}) : plain = false, lineStart = 0;

  /// No box: the rows stand on the page and start and end with its margin.
  const PhoneListCard.plain({super.key, required this.children, this.lineStart = 0}) : padding = EdgeInsets.zero, plain = true;

  final List<Widget> children;
  final bool plain;

  /// Where the line between plain rows starts: where the words start when
  /// the rows have a [PhoneRowIcon] (Figma `1889:35`).
  final double lineStart;

  /// Around the rows; a row that reacts to taps fills the width itself.
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => plain ? _PlainRows(child: _rows()) : _rows();

  Widget _rows() => Material(
    color: plain ? Colors.transparent : JitanColors.surface,
    borderRadius: plain ? null : BorderRadius.circular(18),
    clipBehavior: plain ? Clip.none : Clip.antiAlias,
    child: Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, child) in children.indexed) ...[
            // The line starts and ends with the text, also when the rows
            // fill the card themselves.
            if (i > 0)
              Divider(
                height: 1,
                thickness: 1,
                color: JitanColors.inputBorder,
                indent: plain ? lineStart : (PhoneListRow.inset - padding.left).clamp(0, PhoneListRow.inset),
                endIndent: plain ? 0 : (PhoneListRow.inset - padding.right).clamp(0, PhoneListRow.inset),
              ),
            child,
          ],
        ],
      ),
    ),
  );
}

/// Tells the rows under it that they stand on the page, not in a card.
class _PlainRows extends InheritedWidget {
  const _PlainRows({required super.child});

  static bool of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<_PlainRows>() != null;

  @override
  bool updateShouldNotify(_PlainRows old) => false;
}

/// A row of a [PhoneListCard] that reacts to a tap: a title (with a small
/// [tag] after it, "Current"), an optional detail under it, a [value] on the
/// right as in iPhone Settings ("In the app"), and a trailing widget (a
/// checkmark, a chevron, "Now").
class PhoneListRow extends StatelessWidget {
  const PhoneListRow({
    super.key,
    required this.title,
    this.tag,
    this.detail,
    this.value,
    this.valueColor,
    this.trailing,
    this.onTap,
    this.titleStyle,
    this.selected = false,
    this.leading,
  });

  final String title;

  /// Before the words: a [PhoneRowIcon].
  final Widget? leading;
  final String? tag;
  final String? detail;
  final String? value;

  /// The value's colour: muted unless it needs attention (amber).
  final Color? valueColor;
  final Widget? trailing;
  final VoidCallback? onTap;
  final TextStyle? titleStyle;

  /// Read out as selected (a checked choice).
  final bool selected;

  /// The room left and right of a row's text in a card; none on the page.
  static const inset = 18.0;

  @override
  Widget build(BuildContext context) => Semantics(
    button: onTap != null,
    selected: selected,
    child: InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: _PlainRows.of(context) ? 0 : inset, vertical: 13),
          child: Row(
            spacing: 12,
            children: [
              if (leading case final leading?) Padding(padding: const EdgeInsets.only(right: 2), child: leading),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      spacing: 8,
                      children: [
                        Flexible(
                          child: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: titleStyle ?? JitanMobileTextStyles.rowTitle),
                        ),
                        if (tag case final tag?) Text(tag, style: JitanMobileTextStyles.label),
                      ],
                    ),
                    if (detail case final detail?) ...[const SizedBox(height: 2), Text(detail, style: JitanMobileTextStyles.detail)],
                  ],
                ),
              ),
              // At most 160 px, so the title keeps the room it needs.
              if (value case final value?)
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 160),
                  child: Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                    style: JitanMobileTextStyles.detail.copyWith(fontSize: 14, color: valueColor),
                  ),
                ),
              ?trailing,
            ],
          ),
        ),
      ),
    ),
  );
}

/// A choice's line icon in ink on a soft round space, before its words
/// (Figma `1889:35`, 2026-12-21).
class PhoneRowIcon extends StatelessWidget {
  const PhoneRowIcon(this.icon, {super.key});

  final IconData icon;

  /// 40 across and 14 to the words: where a line between such rows starts.
  static const size = 40.0;
  static const wordsStart = size + 14;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: const BoxDecoration(color: JitanColors.inputFill, shape: BoxShape.circle),
      child: Icon(icon, size: 20, color: JitanColors.ink),
    ),
  );
}

/// The checkmark of a chosen row.
class PhoneCheck extends StatelessWidget {
  const PhoneCheck({super.key});

  @override
  Widget build(BuildContext context) => const Icon(Icons.check, size: 20, color: JitanColors.ink);
}

/// The chevron of a row that opens something.
class PhoneChevron extends StatelessWidget {
  const PhoneChevron({super.key});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Text('\u203A', style: JitanMobileTextStyles.detail.copyWith(fontSize: 18, height: 22 / 18)),
  );
}

/// The quiet link under a page's main button ("Finished earlier? Enter the
/// time"), 44 px tall so it is easy to tap.
class PhoneQuietLink extends StatelessWidget {
  const PhoneQuietLink({super.key, required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: onPressed,
    style: TextButton.styleFrom(
      foregroundColor: JitanColors.inkMuted,
      minimumSize: const Size(44, 44),
      padding: const EdgeInsets.symmetric(horizontal: 12),
    ),
    child: Text(label, textAlign: TextAlign.center, style: JitanMobileTextStyles.quietLink),
  );
}

/// One quiet line for a milder problem: "Couldn't refresh · Try again"
/// (Figma `1602:2`). What is shown stays; the action tries again.
class PhoneRetryLine extends StatelessWidget {
  const PhoneRetryLine({super.key, required this.message, required this.action, required this.onPressed});

  final String message;
  final String action;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Row(
      children: [
        Flexible(
          child: Text('$message ·', maxLines: 1, overflow: TextOverflow.ellipsis, style: JitanMobileTextStyles.detail),
        ),
        TextButton(
          onPressed: onPressed,
          style: TextButton.styleFrom(
            foregroundColor: JitanColors.ink,
            minimumSize: const Size(44, 36),
            padding: const EdgeInsets.symmetric(horizontal: 6),
          ),
          child: Text(
            action,
            style: JitanMobileTextStyles.detail.copyWith(color: JitanColors.ink, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}

/// A red note above the main button: something wasn't saved.
class PhoneErrorNote extends StatelessWidget {
  const PhoneErrorNote({super.key, required this.title, required this.message});

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(color: JitanColors.errorSurface, borderRadius: BorderRadius.circular(14)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 2,
        children: [
          Text(title, style: JitanMobileTextStyles.rowTitle.copyWith(fontSize: 14, color: JitanColors.errorStrong)),
          Text(message, style: JitanMobileTextStyles.detail.copyWith(color: JitanColors.ink)),
        ],
      ),
    ),
  );
}

/// The back button's icon as each phone draws it (user, 2026-11-13): "←" on
/// Android, "‹" on iPhone.
class PhoneBackIcon extends StatelessWidget {
  const PhoneBackIcon({super.key});

  @override
  Widget build(BuildContext context) => switch (Theme.of(context).platform) {
    TargetPlatform.iOS || TargetPlatform.macOS => const Icon(Icons.chevron_left, size: 30, color: JitanColors.ink),
    _ => const Icon(Icons.arrow_back, size: 24, color: JitanColors.ink),
  };
}

/// The top bar of a page opened from another: only a back button.
PreferredSizeWidget phoneAppBar(BuildContext context) => AppBar(
  backgroundColor: JitanColors.warmWhite,
  elevation: 0,
  scrolledUnderElevation: 0,
  automaticallyImplyLeading: false,
  leading: IconButton(
    tooltip: MaterialLocalizations.of(context).backButtonTooltip,
    icon: const PhoneBackIcon(),
    onPressed: () => Navigator.of(context).maybePop(),
  ),
);

/// A person's initials on a white disc: the one white shape on the page, as
/// Home's clock and My QR's face. Profile shows it at 64 above the name
/// (Figma `1875:4`), "Is this you?" at 120 (Figma `1887:33`). The name is
/// written next to it, so a screen reader skips it.
class PhoneInitials extends StatelessWidget {
  const PhoneInitials({super.key, required this.of, this.size = 64, this.fontSize = 22});

  /// The name, or the employee code when there is none.
  final String of;
  final double size;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final words = of.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (words.isEmpty) return const SizedBox.shrink();
    final letters = words.length > 1 ? '${words.first.characters.first}${words.last.characters.first}' : words.first.characters.take(2).toString();
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: const BoxDecoration(color: JitanColors.surface, shape: BoxShape.circle),
        child: Text(
          letters.toUpperCase(),
          style: JitanMobileTextStyles.rowTitle.copyWith(fontSize: fontSize, letterSpacing: fontSize > 30 ? -0.5 : null),
        ),
      ),
    );
  }
}
