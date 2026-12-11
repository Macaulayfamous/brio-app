import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../../core/localization/app_locale.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/ui/brio_ui.dart';
import '../../../models/corner_view.dart';
import '../../../models/event_form_data.dart';

class EventDivisionsStep extends StatefulWidget {
  const EventDivisionsStep({
    required this.data,
    required this.onChanged,
    super.key,
  });

  final EventFormData data;
  final VoidCallback onChanged;

  @override
  State<EventDivisionsStep> createState() {
    return _EventDivisionsStepState();
  }
}

class _EventDivisionsStepState extends State<EventDivisionsStep> {
  late final TextEditingController _minimumAgeController;

  late final TextEditingController _maximumAgeController;

  late final TextEditingController _weightClassController;

  late final TextEditingController _registrationFeeController;

  late bool _paidRegistration;

  static const List<_Option> _boxingLevels = [
    _Option(value: 'AMATEUR', label: 'Amateur'),
    _Option(value: 'PROFESSIONAL', label: 'Professional'),
    _Option(value: 'BOTH', label: 'Both'),
  ];

  static const List<_Option> _genders = [
    _Option(value: 'MALE', label: 'Male'),
    _Option(value: 'FEMALE', label: 'Female'),
    _Option(value: 'BOTH', label: 'Both'),
  ];

  /// Quick Add, per unit (numbers only; the unit comes from the selector).
  static const Map<String, List<String>> _quickWeights = {
    'KG': [
      '46',
      '48',
      '51',
      '54',
      '57',
      '60',
      '63.5',
      '67',
      '71',
      '75',
      '80',
      '86',
      '92',
      '92+',
    ],
    'LB': [
      '101',
      '106',
      '112',
      '119',
      '125',
      '132',
      '140',
      '147',
      '156',
      '165',
      '176',
      '190',
      '203',
      '203+',
    ],
  };

  @override
  void initState() {
    super.initState();

    _minimumAgeController = TextEditingController(
      text: widget.data.minimumAge.toString(),
    );

    _maximumAgeController = TextEditingController(
      text: widget.data.maximumAge.toString(),
    );

    _weightClassController = TextEditingController();

    _registrationFeeController = TextEditingController(
      text: _formatAmount(widget.data.registrationFee),
    );

    _paidRegistration =
        widget.data.paymentType == 'PAID' || widget.data.registrationFee > 0;
  }

  @override
  void dispose() {
    _minimumAgeController.dispose();
    _maximumAgeController.dispose();
    _weightClassController.dispose();
    _registrationFeeController.dispose();

    super.dispose();
  }

  String _formatAmount(double value) {
    if (value == value.roundToDouble()) {
      return value.toInt().toString();
    }

    return value.toStringAsFixed(2);
  }

  void _update(VoidCallback update) {
    if (!mounted) {
      return;
    }

    setState(update);

    widget.onChanged();
  }

  void _setBoxingLevel(String value) {
    _update(() {
      widget.data.boxingLevel = value;
    });
  }

  void _setMinimumAge(String value) {
    setState(() => widget.data.minimumAge = int.tryParse(value.trim()) ?? 0);

    widget.onChanged();
  }

  void _setMaximumAge(String value) {
    setState(() => widget.data.maximumAge = int.tryParse(value.trim()) ?? 0);

    widget.onChanged();
  }

  /// Numbers only; the selected KG/LB unit is added automatically, so typing
  /// 60 with KG selected creates "60 KG" (PR-UAT-007).
  void _addWeightClass([String? suggestedWeight]) {
    final raw = (suggestedWeight ?? _weightClassController.text)
        .trim()
        .replaceAll(',', '.');

    if (raw.isEmpty) {
      return;
    }

    final numeric = RegExp(r'^\d{1,3}(\.\d)?\+?$');
    final number = double.tryParse(raw.replaceAll('+', ''));
    if (!numeric.hasMatch(raw) || number == null || number <= 0) {
      _toast(
        tr(
          'Enter the weight as a number, e.g. 60 or 63.5',
          'Ingresa el peso como número, ej. 60 o 63.5',
        ),
      );
      return;
    }

    final value = '$raw ${widget.data.weightUnit}';

    final alreadyAdded = widget.data.weightClasses.any(
      (weightClass) => weightClass.toUpperCase() == value.toUpperCase(),
    );

    if (alreadyAdded) {
      _weightClassController.clear();
      _toast(
        tr(
          'That weight category is already added.',
          'Esa categoría ya está agregada.',
        ),
      );
      return;
    }

    _update(() {
      widget.data.weightClasses.add(value);
      _weightClassController.clear();
    });
  }

  void _toast(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: BrioText(text)));
  }

  void _removeWeightClass(String value) {
    _update(() {
      widget.data.weightClasses.remove(value);
    });
  }

  void _setGender(String value) {
    _update(() {
      widget.data.gender = value;
    });
  }

  void _changeParticipantLimit(int difference) {
    final nextValue = widget.data.maxParticipantsPerDivision + difference;

    if (nextValue < 2 || nextValue > 500) {
      return;
    }

    _update(() {
      widget.data.maxParticipantsPerDivision = nextValue;
    });
  }

  void _setRegistrationFee(String value) {
    _update(() {
      widget.data.registrationFee = double.tryParse(value.trim()) ?? 0;
    });
  }

  void _setPaymentType(bool paid) {
    _update(() {
      _paidRegistration = paid;
      widget.data.paymentType = paid ? 'PAID' : 'FREE';
      if (!paid) {
        widget.data.registrationFee = 0;
        _registrationFeeController.text = '0';
      } else if (widget.data.registrationFee <= 0) {
        _registrationFeeController.clear();
      }
    });
  }

  void _setCurrency(String? value) {
    if (value == null) {
      return;
    }

    _update(() {
      widget.data.currency = value;
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 30),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        const BrioText(
          'Divisions & registration',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 21,
            fontWeight: FontWeight.w800,
          ),
        ),

        const SizedBox(height: 7),

        const BrioText(
          'Choose which fighters can register and how registrations should be handled.',
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 12.5,
            height: 1.45,
          ),
        ),

        const SizedBox(height: 26),

        const _SectionLabel(title: 'Boxing level', requiredField: true),

        const SizedBox(height: 10),

        _OptionRow(
          options: _boxingLevels,
          selectedValue: widget.data.boxingLevel,
          onSelected: _setBoxingLevel,
        ),

        // GT-UAT-013: amateur corner colours (each bout starts with these;
        // the promoter can still change or swap them on the fight card).
        if (widget.data.boxingLevel.toUpperCase() != 'PROFESSIONAL') ...[
          const SizedBox(height: 22),
          _SectionLabel(
            title: tr('Corner colours', 'Colores de esquina'),
            subtitle: tr(
              'Used for amateur bouts on the app and the venue display.',
              'Se usan en las peleas amateur en la app y en la pantalla del evento.',
            ),
          ),
          const SizedBox(height: 10),
          _CornerPicker(
            label: tr('First corner', 'Primera esquina'),
            value: widget.data.cornerColorA,
            other: widget.data.cornerColorB,
            onChanged: (v) => _update(() => widget.data.cornerColorA = v),
          ),
          const SizedBox(height: 10),
          _CornerPicker(
            label: tr('Second corner', 'Segunda esquina'),
            value: widget.data.cornerColorB,
            other: widget.data.cornerColorA,
            onChanged: (v) => _update(() => widget.data.cornerColorB = v),
          ),
        ],

        const SizedBox(height: 26),

        _SectionLabel(
          title: tr('Age range', 'Rango de edad'),
          subtitle: tr(
            'Youngest and oldest age allowed to register.',
            'Edad mínima y máxima permitidas para inscribirse.',
          ),
          requiredField: true,
        ),

        const SizedBox(height: 10),

        Row(
          children: [
            Expanded(
              child: _NumberField(
                controller: _minimumAgeController,
                label: 'Minimum age',
                hint: '8',
                onChanged: _setMinimumAge,
              ),
            ),

            const SizedBox(width: 12),

            Expanded(
              child: _NumberField(
                controller: _maximumAgeController,
                label: 'Maximum age',
                hint: '39',
                onChanged: _setMaximumAge,
              ),
            ),
          ],
        ),

        if (widget.data.minimumAge > widget.data.maximumAge &&
            widget.data.maximumAge > 0)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: BrioText(
              tr(
                'Minimum age cannot be greater than maximum age.',
                'La edad mínima no puede ser mayor que la edad máxima.',
              ),
              style: const TextStyle(color: AppColors.error, fontSize: 12),
            ),
          ),

        const SizedBox(height: 26),

        _SectionLabel(
          title: tr('Weight categories', 'Categorías de peso'),
          subtitle: tr(
            'Choose KG or LB, then type the number. The unit is added for you.',
            'Elige KG o LB y escribe el número. La unidad se agrega sola.',
          ),
          requiredField: true,
        ),

        const SizedBox(height: 10),

        SegmentedButton<String>(
          segments: const <ButtonSegment<String>>[
            ButtonSegment<String>(
              value: 'KG',
              label: BrioText('Kilograms (kg)'),
            ),
            ButtonSegment<String>(value: 'LB', label: BrioText('Pounds (lb)')),
          ],
          selected: <String>{widget.data.weightUnit},
          onSelectionChanged: (selection) {
            setState(() {
              widget.data.weightUnit = selection.first;
            });
            widget.onChanged();
          },
        ),

        const SizedBox(height: 12),

        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _weightClassController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.,+]')),
                  LengthLimitingTextInputFormatter(6),
                ],
                textInputAction: TextInputAction.done,
                onSubmitted: (_) {
                  _addWeightClass();
                },
                decoration: _decoration(
                  hint: widget.data.weightUnit == 'LB'
                      ? tr('e.g. 132  →  132 LB', 'ej. 132  →  132 LB')
                      : tr('e.g. 60  →  60 KG', 'ej. 60  →  60 KG'),
                ),
              ),
            ),

            const SizedBox(width: 10),

            SizedBox(
              height: 52,
              child: FilledButton(
                onPressed: () {
                  _addWeightClass();
                },
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: AppColors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(11),
                  ),
                ),
                child: const BrioText(
                  'Add',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 13),

        if (widget.data.weightClasses.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.border),
            ),
            child: const BrioText(
              'No weight classes added yet.',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 11),
            ),
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: widget.data.weightClasses.map((weightClass) {
              final valid = EventFormData.isValidWeightCategory(weightClass);
              return InputChip(
                avatar: valid
                    ? null
                    : const Icon(
                        Icons.error_outline_rounded,
                        size: 16,
                        color: AppColors.error,
                      ),
                tooltip: valid
                    ? null
                    : tr(
                        'Not a valid weight. Remove it.',
                        'No es un peso válido. Elimínalo.',
                      ),
                label: BrioText(weightClass),
                onDeleted: () {
                  _removeWeightClass(weightClass);
                },
                deleteIcon: const Icon(Icons.close_rounded, size: 17),
                backgroundColor: AppColors.surface,
                side: const BorderSide(color: AppColors.border),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                labelStyle: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              );
            }).toList(),
          ),

        const SizedBox(height: 15),

        const BrioText(
          'Quick add',
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),

        const SizedBox(height: 9),

        Wrap(
          spacing: 7,
          runSpacing: 7,
          children: _quickWeights[widget.data.weightUnit]!.map((number) {
            final label = '$number ${widget.data.weightUnit}';
            final alreadyAdded = widget.data.weightClasses.any(
              (value) => value.toUpperCase() == label,
            );

            return ActionChip(
              label: BrioText(label),
              onPressed: alreadyAdded
                  ? null
                  : () {
                      _addWeightClass(number);
                    },
              backgroundColor: AppColors.surface,
              disabledColor: AppColors.background,
              side: const BorderSide(color: AppColors.border),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              labelStyle: TextStyle(
                color: alreadyAdded
                    ? AppColors.textSecondary
                    : AppColors.textPrimary,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            );
          }).toList(),
        ),

        const SizedBox(height: 26),

        const _SectionLabel(title: 'Gender division', requiredField: true),

        const SizedBox(height: 10),

        _OptionRow(
          options: _genders,
          selectedValue: widget.data.gender,
          onSelected: _setGender,
        ),

        const SizedBox(height: 26),

        const _SectionLabel(
          title: 'Maximum participants per division',
          subtitle: 'Controls how many fighters can enter each division.',
        ),

        const SizedBox(height: 10),

        _CounterCard(
          value: widget.data.maxParticipantsPerDivision,
          onDecrease: () {
            _changeParticipantLimit(-1);
          },
          onIncrease: () {
            _changeParticipantLimit(1);
          },
        ),

        const SizedBox(height: 26),

        _SectionLabel(
          title: tr('Event registration', 'Inscripción al evento'),
          subtitle: tr(
            'Choose whether fighters register for free or pay securely with Stripe.',
            'Elige si los boxeadores se inscriben gratis o pagan de forma segura con Stripe.',
          ),
        ),

        const SizedBox(height: 10),

        Row(
          children: [
            Expanded(
              child: _PaymentTypeCard(
                title: tr('Free', 'Gratis'),
                subtitle: tr('No payment required', 'No requiere pago'),
                icon: Icons.volunteer_activism_outlined,
                selected: !_paidRegistration,
                onTap: () => _setPaymentType(false),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _PaymentTypeCard(
                title: tr('Paid', 'De pago'),
                subtitle: tr(
                  'Secure Stripe checkout',
                  'Pago seguro con Stripe',
                ),
                icon: Icons.lock_outline_rounded,
                selected: _paidRegistration,
                onTap: () => _setPaymentType(true),
              ),
            ),
          ],
        ),

        if (_paidRegistration) ...[
          const SizedBox(height: 12),

          Row(
            children: [
              SizedBox(
                width: 170,
                child: DropdownButtonFormField<String>(
                  value: widget.data.currency,
                  isExpanded: true,
                  decoration: _decoration(hint: tr('Currency', 'Moneda')),
                  items: const [
                    DropdownMenuItem(
                      value: 'MXN',
                      child: BrioText('MXN - Peso mexicano'),
                    ),
                  ],
                  onChanged: _setCurrency,
                ),
              ),

              const SizedBox(width: 12),

              Expanded(
                child: TextField(
                  controller: _registrationFeeController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  onChanged: _setRegistrationFee,
                  decoration: _decoration(hint: '0.00'),
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: AppColors.goldSoft,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.goldBorder),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.verified_user_outlined,
                  color: AppColors.goldDark,
                  size: 19,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: BrioText(
                    tr(
                      'Brio confirms payment before the fighter enters your registration list.',
                      'Brio confirma el pago antes de agregar al boxeador a tu lista de inscritos.',
                    ),
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 10.5,
                      height: 1.45,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],

        const SizedBox(height: 26),

        const _SectionLabel(title: 'Registration requirements'),

        const SizedBox(height: 10),

        _RequirementTile(
          icon: Icons.how_to_reg_outlined,
          title: 'Organizer approval required',
          subtitle: 'Review each registration before accepting the fighter.',
          value: widget.data.requireApproval,
          onChanged: (value) {
            _update(() {
              widget.data.requireApproval = value;
            });
          },
        ),

        const SizedBox(height: 10),

        _RequirementTile(
          icon: Icons.upload_file_outlined,
          title: 'Boxing record upload required',
          subtitle:
              'Fighters must provide supporting boxing record information.',
          value: widget.data.requireRecordUpload,
          onChanged: (value) {
            _update(() {
              widget.data.requireRecordUpload = value;
            });
          },
        ),
      ],
    );
  }
}

class _PaymentTypeCard extends StatelessWidget {
  const _PaymentTypeCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.goldSoft : AppColors.surface,
      borderRadius: BorderRadius.circular(13),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(13),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              color: selected ? AppColors.goldDark : AppColors.border,
              width: selected ? 1.4 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                icon,
                color: selected ? AppColors.goldDark : AppColors.textSecondary,
                size: 21,
              ),
              const SizedBox(height: 11),
              BrioText(
                title,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 3),
              BrioText(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 9,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Option {
  const _Option({required this.value, required this.label});

  final String value;
  final String label;
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({
    required this.title,
    this.subtitle,
    this.requiredField = false,
  });

  final String title;
  final String? subtitle;
  final bool requiredField;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Flexible(
              child: BrioText(
                title,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),

            if (requiredField)
              const BrioText(
                ' *',
                style: TextStyle(
                  color: Colors.red,
                  fontWeight: FontWeight.w700,
                ),
              ),
          ],
        ),

        if (subtitle != null) ...[
          const SizedBox(height: 4),
          BrioText(
            subtitle!,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 10.5,
              height: 1.35,
            ),
          ),
        ],
      ],
    );
  }
}

class _OptionRow extends StatelessWidget {
  const _OptionRow({
    required this.options,
    required this.selectedValue,
    required this.onSelected,
  });

  final List<_Option> options;
  final String selectedValue;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: List.generate(options.length, (index) {
        final option = options[index];
        final selected = selectedValue == option.value;

        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(
              right: index == options.length - 1 ? 0 : 8,
            ),
            child: Material(
              color: selected ? AppColors.primary : AppColors.surface,
              borderRadius: BorderRadius.circular(11),
              child: InkWell(
                onTap: () {
                  onSelected(option.value);
                },
                borderRadius: BorderRadius.circular(11),
                child: Container(
                  height: 50,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(
                      color: selected ? AppColors.primary : AppColors.border,
                    ),
                  ),
                  child: BrioText(
                    option.label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: selected ? AppColors.white : AppColors.textPrimary,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      }),
    );
  }
}

class _NumberField extends StatelessWidget {
  const _NumberField({
    required this.controller,
    required this.label,
    required this.hint,
    required this.onChanged,
  });

  final TextEditingController controller;
  final String label;
  final String hint;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Flexible(
          child: BrioText(
            label,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),

        const SizedBox(height: 7),

        TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(3),
          ],
          onChanged: onChanged,
          decoration: _decoration(hint: hint),
        ),
      ],
    );
  }
}

class _CounterCard extends StatelessWidget {
  const _CounterCard({
    required this.value,
    required this.onDecrease,
    required this.onIncrease,
  });

  final int value;
  final VoidCallback onDecrease;
  final VoidCallback onIncrease;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 58,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          _CounterButton(icon: Icons.remove_rounded, onTap: onDecrease),

          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                BrioText(
                  '$value',
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const BrioText(
                  'fighters',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 9.5,
                  ),
                ),
              ],
            ),
          ),

          _CounterButton(icon: Icons.add_rounded, onTap: onIncrease),
        ],
      ),
    );
  }
}

class _CounterButton extends StatelessWidget {
  const _CounterButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.background,
      borderRadius: BorderRadius.circular(9),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(9),
        child: SizedBox(
          width: 42,
          height: 42,
          child: Icon(icon, color: AppColors.primary, size: 21),
        ),
      ),
    );
  }
}

class _RequirementTile extends StatelessWidget {
  const _RequirementTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(13, 12, 7, 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 39,
            height: 39,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: AppColors.primary, size: 20),
          ),

          const SizedBox(width: 11),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BrioText(
                  title,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),

                const SizedBox(height: 4),

                BrioText(
                  subtitle,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 10,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),

          Switch.adaptive(
            value: value,
            activeTrackColor: AppColors.primary,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

InputDecoration _decoration({required String hint}) {
  return InputDecoration(
    hintText: translateUi(hint),
    hintStyle: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
    filled: true,
    fillColor: AppColors.surface,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(11),
      borderSide: const BorderSide(color: AppColors.border),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(11),
      borderSide: const BorderSide(color: AppColors.primary, width: 1.4),
    ),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(11)),
  );
}


/// GT-UAT-013: colour chips for one corner (the other corner's colour is
/// disabled so both corners always differ).
class _CornerPicker extends StatelessWidget {
  const _CornerPicker({
    required this.label,
    required this.value,
    required this.other,
    required this.onChanged,
  });

  final String label;
  final String value;
  final String other;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BrioText(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final c in CornerColor.palette)
              ChoiceChip(
                showCheckmark: false,
                selected: value == c.key,
                onSelected: c.key == other ? null : (_) => onChanged(c.key),
                avatar: Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    color: c.color,
                    shape: BoxShape.circle,
                    border: c.light
                        ? Border.all(color: const Color(0xFF9E9E9E))
                        : null,
                  ),
                ),
                label: BrioOneLine(c.name),
              ),
          ],
        ),
      ],
    );
  }
}
