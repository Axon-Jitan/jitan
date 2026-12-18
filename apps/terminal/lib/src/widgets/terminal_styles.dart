import 'package:flutter/painting.dart';
import 'package:jitan_ui/jitan_ui.dart';

/// The tablet's type (Figma `1747:2`): read from a few steps away, so much
/// larger than the other apps. Sizes are for a screen 800 high; [TerminalPage]
/// scales the whole screen to the tablet.
abstract final class TerminalStyles {
  static const _base = TextStyle(
    fontFamily: JitanTextStyles.fontFamily,
    package: JitanTextStyles.fontPackage,
    color: JitanColors.ink,
  );

  static final clock = _base.copyWith(fontSize: 168, fontWeight: FontWeight.w600, height: 1.1, letterSpacing: -5);
  static final date = _base.copyWith(fontSize: 30, color: JitanColors.inkMuted);

  /// A result, set to the left: the project they are now on.
  static final hero = _base.copyWith(fontSize: 128, fontWeight: FontWeight.w600, height: 1.1, letterSpacing: -4.5);

  /// A result, set to the left: "Good morning, Disan".
  static final greeting = _base.copyWith(fontSize: 104, fontWeight: FontWeight.w600, height: 1.1, letterSpacing: -3.6);
  static final resultLabel = _base.copyWith(fontSize: 28);
  static final resultProject = _base.copyWith(fontSize: 44, fontWeight: FontWeight.w600, letterSpacing: -0.7);

  /// A result: "Good morning, Disan".
  static final display = _base.copyWith(fontSize: 84, fontWeight: FontWeight.w600, height: 1.15, letterSpacing: -1.7);

  /// A problem: "We can’t register you here".
  static final title = _base.copyWith(fontSize: 68, fontWeight: FontWeight.w600, height: 1.15, letterSpacing: -1.4);

  /// The heading of a screen with something to do.
  static final heading = _base.copyWith(fontSize: 60, fontWeight: FontWeight.w600, height: 1.15, letterSpacing: -1.2);
  static final prompt = _base.copyWith(fontSize: 40, fontWeight: FontWeight.w600, height: 1.2);
  static final lead = _base.copyWith(fontSize: 32, height: 1.25);
  static final body = _base.copyWith(fontSize: 30, color: JitanColors.inkMuted, height: 1.25);
  static final hint = _base.copyWith(fontSize: 24, color: JitanColors.inkMuted, height: 1.3);
  static final small = _base.copyWith(fontSize: 18, color: JitanColors.inkMuted);
  static final cardTitle = _base.copyWith(fontSize: 28, fontWeight: FontWeight.w600, height: 1.15);

  /// "Check out" and "Change project": two answers read from a step away.
  static final answer = _base.copyWith(fontSize: 52, fontWeight: FontWeight.w600, height: 1.15, letterSpacing: -1);
  static final answerDetail = _base.copyWith(fontSize: 26, color: JitanColors.inkMuted, height: 1.25);
  static final rowTitle = _base.copyWith(fontSize: 30, fontWeight: FontWeight.w600);
  static final rowDetail = _base.copyWith(fontSize: 22, color: JitanColors.inkMuted);

  /// Under a project card's name (Figma `1751:24`).
  static final cardDetail = _base.copyWith(fontSize: 20, color: JitanColors.inkMuted, height: 1.2);
  static final tag = _base.copyWith(fontSize: 18, fontWeight: FontWeight.w600);
  static final button = _base.copyWith(fontSize: 24, fontWeight: FontWeight.w600);
}
