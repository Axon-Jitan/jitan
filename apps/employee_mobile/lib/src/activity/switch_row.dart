import 'package:flutter/material.dart';
import 'package:jitan_ui/jitan_ui.dart';

/// The rows of Switch (Figma `1848:2`): plain lines on the page, a thin line
/// between them. One tap on a row switches, so it has no chevron; only a
/// row that opens another page has one.
class SwitchRows extends StatelessWidget {
  const SwitchRows({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (i, child) in children.indexed) ...[
        if (i > 0) const Divider(height: 1, thickness: 1, color: JitanColors.inputBorder),
        child,
      ],
    ],
  );
}

class SwitchRow extends StatelessWidget {
  const SwitchRow({
    super.key,
    required this.title,
    this.detail,
    this.bold,
    this.strong = true,
    this.trailing,
    this.dimmed = false,
    this.onTap,
  });

  final String title;

  /// "Client site · Engis"; without it the row is the lower one (Transport).
  final String? detail;

  /// The typed letters, bold in a title that is otherwise regular.
  final String? bold;

  /// A project's name is semi bold; Transport and Search are regular.
  final bool strong;

  /// "Now", "Saving…" or a chevron.
  final Widget? trailing;

  /// Stepped back while another row is being saved.
  final bool dimmed;
  final VoidCallback? onTap;

  static final _detail = JitanMobileTextStyles.detail.copyWith(height: 18 / 13);

  TextSpan _title() {
    final regular = JitanMobileTextStyles.rowText.copyWith(height: 20 / 15);
    final semiBold = JitanMobileTextStyles.rowTitle.copyWith(height: 20 / 15);
    final words = bold?.trim().toLowerCase() ?? '';
    final at = words.isEmpty ? -1 : title.toLowerCase().indexOf(words);
    if (bold == null) return TextSpan(text: title, style: strong ? semiBold : regular);
    if (at < 0) return TextSpan(text: title, style: regular);
    return TextSpan(
      style: regular,
      children: [
        TextSpan(text: title.substring(0, at)),
        TextSpan(text: title.substring(at, at + words.length), style: semiBold),
        TextSpan(text: title.substring(at + words.length)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: onTap != null,
    child: InkWell(
      onTap: onTap,
      child: Opacity(
        opacity: dimmed ? 0.4 : 1,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: detail == null ? 50 : 64),
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: detail == null ? 15 : 12),
            child: Row(
              spacing: 12,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    spacing: 2,
                    children: [
                      Text.rich(_title(), maxLines: 2, overflow: TextOverflow.ellipsis),
                      if (detail case final detail?) Text(detail, maxLines: 1, overflow: TextOverflow.ellipsis, style: _detail),
                    ],
                  ),
                ),
                ?trailing,
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// "Now" (ink, brand colours only; Figma 1897:42) or "Saving…" at the end
/// of a row.
class SwitchRowMark extends StatelessWidget {
  const SwitchRowMark.now(this.text, {super.key}) : _now = true;
  const SwitchRowMark.saving(this.text, {super.key}) : _now = false;

  final String text;
  final bool _now;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: _now
        ? JitanMobileTextStyles.rowTitle.copyWith(fontSize: 13, height: 18 / 13, color: JitanColors.ink)
        : JitanMobileTextStyles.detail.copyWith(height: 18 / 13),
  );
}
