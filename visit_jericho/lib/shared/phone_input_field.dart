import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_colors.dart';
import '../core/app_palette.dart';

class PhoneCountryCode {
  final String dial;
  final String label;

  const PhoneCountryCode(this.dial, this.label);
}

const kPhoneCountryCodes = [
  PhoneCountryCode('+970', 'Palestine +970'),
  PhoneCountryCode('+972', 'Israel +972'),
  PhoneCountryCode('+962', 'Jordan +962'),
  PhoneCountryCode('+20', 'Egypt +20'),
  PhoneCountryCode('+966', 'Saudi Arabia +966'),
  PhoneCountryCode('+971', 'UAE +971'),
  PhoneCountryCode('+974', 'Qatar +974'),
  PhoneCountryCode('+965', 'Kuwait +965'),
  PhoneCountryCode('+973', 'Bahrain +973'),
  PhoneCountryCode('+968', 'Oman +968'),
  PhoneCountryCode('+961', 'Lebanon +961'),
  PhoneCountryCode('+963', 'Syria +963'),
  PhoneCountryCode('+90', 'Turkey +90'),
  PhoneCountryCode('+1', 'US/Canada +1'),
  PhoneCountryCode('+44', 'UK +44'),
];

class PhoneInputField extends StatefulWidget {
  final TextEditingController controller;
  final String label;
  final String? initialDialCode;
  final ValueChanged<String>? onChanged;

  const PhoneInputField({
    super.key,
    required this.controller,
    required this.label,
    this.initialDialCode,
    this.onChanged,
  });

  static String? splitDialCode(String? full) {
    if (full == null || full.trim().isEmpty) return '+970';
    final text = full.trim();
    for (final code in kPhoneCountryCodes) {
      if (text.startsWith(code.dial)) return code.dial;
    }
    if (text.startsWith('+')) {
      final end = text.indexOf(' ');
      if (end > 0) return text.substring(0, end);
    }
    return '+970';
  }

  static String splitLocalNumber(String? full, String dial) {
    if (full == null || full.trim().isEmpty) return '';
    var text = full.trim();
    if (text.startsWith(dial)) {
      text = text.substring(dial.length).trim();
    }
    return text.replaceAll(RegExp(r'[^0-9]'), '');
  }

  static String combine(String dial, String local) {
    final digits = local.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return '';
    return '$dial $digits';
  }

  @override
  State<PhoneInputField> createState() => _PhoneInputFieldState();
}

class _PhoneInputFieldState extends State<PhoneInputField> {
  late String _dialCode;

  @override
  void initState() {
    super.initState();
    _dialCode = widget.initialDialCode ??
        PhoneInputField.splitDialCode(widget.controller.text) ??
        '+970';
    final local = PhoneInputField.splitLocalNumber(widget.controller.text, _dialCode);
    if (local.isNotEmpty && widget.controller.text.contains('+')) {
      widget.controller.text = local;
    }
    widget.controller.addListener(_notify);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_notify);
    super.dispose();
  }

  void _notify() {
    widget.onChanged?.call(PhoneInputField.combine(_dialCode, widget.controller.text));
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 128,
          child: DropdownButtonFormField<String>(
            value: kPhoneCountryCodes.any((c) => c.dial == _dialCode)
                ? _dialCode
                : '+970',
            decoration: InputDecoration(
              labelText: 'Code',
              filled: true,
              fillColor: palette.surfaceElevated,
            ),
            items: kPhoneCountryCodes
                .map(
                  (c) => DropdownMenuItem(
                    value: c.dial,
                    child: Text(c.dial, style: TextStyle(fontSize: 13)),
                  ),
                )
                .toList(),
            onChanged: (v) {
              if (v == null) return;
              setState(() => _dialCode = v);
              _notify();
            },
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: TextFormField(
            controller: widget.controller,
            keyboardType: TextInputType.phone,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: TextStyle(color: palette.textPrimary),
            decoration: InputDecoration(
              labelText: widget.label,
              prefixIcon: Icon(Icons.phone_outlined, color: palette.textMuted),
              filled: true,
              fillColor: palette.surfaceElevated,
            ),
            validator: (value) {
              final digits = (value ?? '').replaceAll(RegExp(r'[^0-9]'), '');
              if (digits.isEmpty) return null;
              if (digits.length < 7) return 'Phone number is too short';
              return null;
            },
            onChanged: (_) => _notify(),
          ),
        ),
      ],
    );
  }
}
