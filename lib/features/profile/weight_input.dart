import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/localization/app_locale.dart';

const kWeightClasses = <String>[
  'Flyweight',
  'Bantamweight',
  'Featherweight',
  'Lightweight',
  'Super Lightweight',
  'Welterweight',
  'Middleweight',
  'Super Middleweight',
  'Light Heavyweight',
  'Cruiserweight',
  'Heavyweight',
];

/// Digits with an optional decimal part (dot or comma); nothing else.
class DecimalInputFormatter extends TextInputFormatter {
  DecimalInputFormatter({this.decimals = 1});
  final int decimals;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue old,
    TextEditingValue next,
  ) {
    final text = next.text.replaceAll(',', '.');
    final ok = RegExp('^\\d{0,4}(\\.\\d{0,$decimals})?\$').hasMatch(text);
    return ok ? next.copyWith(text: text) : old;
  }
}

/// Weight as a number plus an explicit unit. Stored as KG or LB; labels are
/// "kilograms/pounds" (English) or "kilogramos/libras" (Spanish).
class WeightEntry {
  const WeightEntry({this.value, this.unit = 'KG'});
  final double? value;
  final String unit;
}

/// Sanity limits (stops typos, not a weight-class rule). Matches the backend.
const kWeightLimits = <String, (double, double)>{
  'KG': (20, 300),
  'LB': (44, 660),
};

String? validateWeight(String raw, String? unit) {
  final text = raw.trim().replaceAll(',', '.');
  if (text.isEmpty) return tr('Enter your weight.', 'Ingresa tu peso.');
  final value = double.tryParse(text);
  if (value == null || !RegExp(r'^\d+(\.\d+)?$').hasMatch(text)) {
    return tr(
      'Use numbers only, e.g. 85 or 187.4',
      'Usa solo números, ej. 85 o 187.4',
    );
  }
  if (value <= 0)
    return tr(
      'Weight must be greater than zero.',
      'El peso debe ser mayor que cero.',
    );
  if (unit != 'KG' && unit != 'LB')
    return tr('Choose KG or LB.', 'Elige KG o LB.');
  final (min, max) = kWeightLimits[unit]!;
  if (value < min || value > max) {
    return tr(
      'Enter a weight between ${min.toInt()} and ${max.toInt()} $unit.',
      'Ingresa un peso entre ${min.toInt()} y ${max.toInt()} $unit.',
    );
  }
  return null;
}

class WeightInput extends StatefulWidget {
  const WeightInput({
    super.key,
    this.initial = const WeightEntry(),
    required this.onChanged,
  });
  final WeightEntry initial;
  final ValueChanged<WeightEntry> onChanged;

  @override
  State<WeightInput> createState() => _WeightInputState();
}

class _WeightInputState extends State<WeightInput> {
  late final TextEditingController _value = TextEditingController(
    text: widget.initial.value == null ? '' : _fmt(widget.initial.value!),
  );
  late String _unit = widget.initial.unit == 'LB' ? 'LB' : 'KG';

  static String _fmt(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

  @override
  void dispose() {
    _value.dispose();
    super.dispose();
  }

  void _emit() => widget.onChanged(
    WeightEntry(
      value: double.tryParse(_value.text.trim().replaceAll(',', '.')),
      unit: _unit,
    ),
  );

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        flex: 3,
        child: TextFormField(
          controller: _value,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [DecimalInputFormatter(decimals: 1)],
          decoration: InputDecoration(
            labelText: tr('Weight', 'Peso'),
            hintText: '85',
          ),
          validator: (v) => validateWeight(v ?? '', _unit),
          onChanged: (_) => _emit(),
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        flex: 2,
        child: DropdownButtonFormField<String>(
          initialValue: _unit,
          decoration: InputDecoration(labelText: tr('Unit', 'Unidad')),
          items: [
            DropdownMenuItem(
              value: 'KG',
              child: BrioText(tr('kilograms', 'kilogramos')),
            ),
            DropdownMenuItem(
              value: 'LB',
              child: BrioText(tr('pounds', 'libras')),
            ),
          ],
          validator: (v) =>
              v == null ? tr('Choose a unit.', 'Elige una unidad.') : null,
          onChanged: (v) {
            setState(() => _unit = v ?? 'KG');
            _emit();
          },
        ),
      ),
    ],
  );
}

/// Price amount (max 2 decimals) + MXN/USD. Changing the currency never
/// converts the number.
class PriceInput extends StatefulWidget {
  const PriceInput({
    super.key,
    this.initialAmount,
    this.initialCurrency = 'MXN',
    required this.onChanged,
    this.enabled = true,
  });

  final double? initialAmount;
  final String initialCurrency;
  final void Function(double? amount, String currency) onChanged;
  final bool enabled;

  @override
  State<PriceInput> createState() => _PriceInputState();
}

String? validatePrice(String raw) {
  final text = raw.trim().replaceAll(',', '.');
  if (text.isEmpty) return tr('Enter a price.', 'Ingresa un precio.');
  if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(text)) {
    return tr(
      'Numbers only, up to 2 decimals.',
      'Solo números, hasta 2 decimales.',
    );
  }
  if ((double.tryParse(text) ?? 0) <= 0) {
    return tr(
      'Price must be greater than zero.',
      'El precio debe ser mayor que cero.',
    );
  }
  return null;
}

class _PriceInputState extends State<PriceInput> {
  late final TextEditingController _amount = TextEditingController(
    text: (widget.initialAmount ?? 0) > 0
        ? (widget.initialAmount! == widget.initialAmount!.roundToDouble()
              ? widget.initialAmount!.toStringAsFixed(0)
              : widget.initialAmount!.toStringAsFixed(2))
        : '',
  );
  late String _currency = widget.initialCurrency == 'USD' ? 'USD' : 'MXN';

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  void _emit() => widget.onChanged(
    double.tryParse(_amount.text.trim().replaceAll(',', '.')),
    _currency,
  );

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        flex: 3,
        child: TextFormField(
          controller: _amount,
          enabled: widget.enabled,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [DecimalInputFormatter(decimals: 2)],
          decoration: InputDecoration(
            labelText: tr('Price amount', 'Monto'),
            hintText: '1200',
          ),
          validator: widget.enabled ? (v) => validatePrice(v ?? '') : null,
          onChanged: (_) => _emit(),
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        flex: 2,
        child: DropdownButtonFormField<String>(
          initialValue: _currency,
          decoration: InputDecoration(labelText: tr('Currency', 'Moneda')),
          items: const [
            DropdownMenuItem(value: 'MXN', child: BrioText('MXN')),
            DropdownMenuItem(value: 'USD', child: BrioText('USD')),
          ],
          onChanged: widget.enabled
              ? (v) {
                  setState(() => _currency = v ?? 'MXN');
                  _emit();
                }
              : null,
        ),
      ),
    ],
  );
}
