import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'shop_ui.dart';

PreferredSizeWidget shopAppBar(String title, {List<Widget>? actions}) => AppBar(
  backgroundColor: Colors.white,
  surfaceTintColor: Colors.white,
  foregroundColor: ShopColors.navy,
  elevation: 0,
  centerTitle: false,
  title: Text(title, style: shopText(17, weight: FontWeight.w700)),
  actions: actions,
  bottom: const PreferredSize(preferredSize: Size.fromHeight(1), child: Divider(height: 1, color: ShopColors.line)),
);

/// Label above a calm, borderless field (inside a ShopCard).
class ShopField extends StatelessWidget {
  const ShopField({
    super.key,
    required this.controller,
    required this.label,
    this.hint,
    this.maxLines = 1,
    this.maxLength,
    this.keyboard,
    this.prefix,
    this.onChanged,
    this.digitsOnly = false,
    this.decimal = false,
  });

  final TextEditingController controller;
  final String label;
  final String? hint;
  final int maxLines;
  final int? maxLength;
  final TextInputType? keyboard;
  final String? prefix;
  final ValueChanged<String>? onChanged;
  final bool digitsOnly;
  final bool decimal;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: shopText(12, weight: FontWeight.w600, color: ShopColors.muted)),
      const SizedBox(height: 6),
      TextField(
        controller: controller,
        maxLines: maxLines,
        minLines: 1,
        maxLength: maxLength,
        onChanged: onChanged,
        keyboardType: keyboard ?? (decimal ? const TextInputType.numberWithOptions(decimal: true) : digitsOnly ? TextInputType.number : null),
        inputFormatters: [
          if (digitsOnly) FilteringTextInputFormatter.digitsOnly,
          if (decimal) FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
        ],
        style: shopText(14.5, weight: FontWeight.w500),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: shopText(13.5, color: ShopColors.faint),
          prefixText: prefix,
          prefixStyle: shopText(14.5, weight: FontWeight.w600, color: ShopColors.muted),
          counterText: '',
          isDense: true,
          filled: true,
          fillColor: const Color(0xFFF7F8FC),
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: ShopColors.line)),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: ShopColors.blue, width: 1.2)),
        ),
      ),
    ]),
  );
}

/// Two or three equal choices (e.g. MXN / USD).
class ShopChoice extends StatelessWidget {
  const ShopChoice({super.key, required this.options, required this.value, required this.onChanged, this.labels});
  final List<String> options;
  final List<String>? labels;
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => Row(children: [
    for (var i = 0; i < options.length; i++) ...[
      if (i > 0) const SizedBox(width: 10),
      Expanded(
        child: Material(
          color: options[i] == value ? ShopColors.navy : Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: options[i] == value ? ShopColors.navy : ShopColors.line),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => onChanged(options[i]),
            child: SizedBox(
              height: 48,
              child: Center(
                child: Text(labels?[i] ?? options[i],
                    style: shopText(13.5, weight: FontWeight.w700, color: options[i] == value ? Colors.white : ShopColors.ink)),
              ),
            ),
          ),
        ),
      ),
    ],
  ]);
}

/// Pesos/dollars text → minor units. Empty or invalid → null.
int? shopMinor(String text) {
  final v = double.tryParse(text.trim());
  if (v == null) return null;
  return (v * 100).round();
}

String shopMajor(int? minor) {
  if (minor == null) return '';
  final v = minor / 100;
  return v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);
}
