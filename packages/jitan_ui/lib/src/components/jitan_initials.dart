import 'package:flutter/material.dart';

import '../theme/jitan_colors.dart';
import '../theme/jitan_text_styles.dart';

/// Two letters on a quiet tile, before a name in a list: a circle for a
/// person, a rounded square for a company (Figma `1666:2`). Decoration only;
/// the name beside it is what is read out.
class JitanInitials extends StatelessWidget {
  const JitanInitials(this.letters, {super.key, this.size = 28, this.round = false, this.faded = false});

  /// A person, from the parts of their name; [fallback] (their code) when
  /// they have none.
  factory JitanInitials.person(
    Iterable<String?> names, {
    required String fallback,
    Key? key,
    double size = 28,
    bool faded = false,
  }) {
    final parts = names.whereType<String>().map((part) => part.trim()).where((part) => part.isNotEmpty).toList();
    return JitanInitials(
      parts.isEmpty ? lettersOf(fallback) : lettersOf(parts.join(' ')),
      key: key,
      size: size,
      round: true,
      faded: faded,
    );
  }

  final String letters;
  final double size;
  final bool round;

  /// For something switched off.
  final bool faded;

  /// The first letters of the first two words; of one word, its first two.
  static String lettersOf(String name) {
    final words = name.trim().split(RegExp(r'\s+')).where((word) => word.isNotEmpty).toList();
    final letters = words.length > 1
        ? '${words[0].characters.first}${words[1].characters.first}'
        : (words.isEmpty ? '' : words.first.characters.take(2).toString());
    return letters.toUpperCase();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: JitanColors.inputFill,
        shape: round ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: round ? null : BorderRadius.circular(size * 0.28),
      ),
      child: Text(
        letters,
        maxLines: 1,
        overflow: TextOverflow.clip,
        style: JitanTextStyles.tableCellStrong.copyWith(
          fontSize: size * 0.38,
          color: faded ? JitanColors.disabledText : JitanColors.inkMuted,
        ),
      ),
    ),
  );
}
