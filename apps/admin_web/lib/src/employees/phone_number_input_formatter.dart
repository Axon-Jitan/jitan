import 'package:flutter/services.dart';
import 'package:jitan_models/jitan_models.dart';

/// Arranges a phone number while it is typed (`PhoneNumbers.asTyped`): only a
/// leading `+` and digits stay, grouped as the number's country writes them.
/// The server checks and stores the same form.
///
/// The cursor stays where HR is editing: after the same digit as before the
/// number was arranged, so a digit fixed in the middle is not followed by a
/// jump to the end.
class PhoneNumberInputFormatter extends TextInputFormatter {
  const PhoneNumberInputFormatter();

  static final _digit = RegExp('[0-9]');

  /// A character the arranged number keeps: a digit, or the `+` it starts with.
  static bool _kept(String text, int i) => _digit.hasMatch(text[i]) || (text[i] == '+' && text.substring(0, i).trim().isEmpty);

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    var text = newValue.text;
    final selection = newValue.selection;
    var cursor = selection.isValid ? selection.extentOffset.clamp(0, text.length) : text.length;
    // Deleting a space would put it straight back: delete the digit before it.
    final removedOneSpace = oldValue.text.length == text.length + 1 &&
        oldValue.text.replaceAll(' ', '') == text.replaceAll(' ', '') &&
        cursor > 0;
    if (removedOneSpace) {
      text = text.substring(0, cursor - 1) + text.substring(cursor);
      cursor--;
    }
    // How many kept characters stand before the cursor.
    var before = 0;
    for (var i = 0; i < cursor; i++) {
      if (_kept(text, i)) before++;
    }
    final arranged = PhoneNumbers.asTyped(text);
    // The same place in the arranged number: after that many of them.
    var offset = 0;
    for (var seen = 0; offset < arranged.length && seen < before; offset++) {
      if (_kept(arranged, offset)) seen++;
    }
    return TextEditingValue(text: arranged, selection: TextSelection.collapsed(offset: offset));
  }
}
