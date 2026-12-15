import 'package:flutter/material.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/admin_text_keys.dart';
import 'address_geocoder.dart';
import 'location_form_controller.dart';

/// "Search an address" above the map (Figma `1700:2`, the list `1700:173`,
/// picked `1700:344`): after a few letters the addresses the map knows open
/// under the box; picking one fills the fields and moves the pin, and the box
/// then says the address. The arrow keys move through the list, Enter picks.
class AddressSearchField extends StatefulWidget {
  const AddressSearchField({super.key, required this.form, this.enabled = true, this.autofocus = false, this.onPicked});

  final LocationFormController form;
  final bool enabled;
  final bool autofocus;

  /// After the fields are filled in.
  final VoidCallback? onPicked;

  @override
  State<AddressSearchField> createState() => _AddressSearchFieldState();
}

class _AddressSearchFieldState extends State<AddressSearchField> {
  /// Typing a word is one search, not one per letter.
  static const _typingPause = Duration(milliseconds: 300);
  static const _rowHeight = 54.0;

  final _text = TextEditingController();
  final _focus = FocusNode();
  List<AddressSuggestion> _latest = const [];
  String? _picked;

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<Iterable<AddressSuggestion>> _options(TextEditingValue value) async {
    final typed = value.text;
    if (typed == _picked) return const [];
    if (typed.trim().length < LocationFormController.minSearchLength) {
      return _latest = await widget.form.suggest(typed);
    }
    await Future<void>.delayed(_typingPause);
    // Typed on meanwhile: that search answers.
    if (!mounted || typed != _text.text) return _latest;
    final found = await widget.form.suggest(typed);
    return mounted && typed == _text.text ? _latest = found : _latest;
  }

  void _pick(AddressSuggestion address) {
    _picked = address.line;
    _latest = const [];
    widget.form.pick(address);
    widget.onPicked?.call();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => RawAutocomplete<AddressSuggestion>(
      textEditingController: _text,
      focusNode: _focus,
      displayStringForOption: (address) => address.line,
      optionsBuilder: _options,
      onSelected: _pick,
      fieldViewBuilder: (context, text, focus, onSubmitted) => JitanSearchField(
        controller: text,
        focusNode: focus,
        enabled: widget.enabled,
        autofocus: widget.autofocus,
        outlined: true,
        leadingIcon: true,
        height: 44,
        hintText: context.t(AdminTextKeys.locationSearchAddress),
        clearTooltip: context.t(CommonTextKeys.searchClear),
        onChanged: (_) {},
        onSubmitted: (_) => onSubmitted(),
      ),
      optionsViewBuilder: (context, onSelected, options) => Align(
        alignment: Alignment.topLeft,
        child: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Material(
            color: JitanColors.surface,
            elevation: 8,
            shadowColor: const Color(0x33182021),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: const BorderSide(color: JitanColors.inputBorder),
            ),
            clipBehavior: Clip.antiAlias,
            child: SizedBox(
              width: constraints.maxWidth,
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.symmetric(vertical: 6),
                children: [
                  for (final (i, address) in options.indexed)
                    _row(address, AutocompleteHighlightedOption.of(context) == i, () => onSelected(address)),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _row(AddressSuggestion address, bool highlighted, VoidCallback onTap) => InkWell(
    onTap: onTap,
    child: Container(
      height: _rowHeight,
      color: highlighted ? JitanColors.tableHeader : null,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      alignment: Alignment.centerLeft,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 2,
        children: [
          Text(
            address.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: JitanTextStyles.tableCell.copyWith(fontWeight: FontWeight.w500),
          ),
          Text(
            address.detail,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: JitanTextStyles.tableCell.copyWith(fontSize: 12, color: JitanColors.inkMuted),
          ),
        ],
      ),
    ),
  );
}
