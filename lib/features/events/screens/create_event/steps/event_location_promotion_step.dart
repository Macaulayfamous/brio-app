import '../../../../../core/ui/brio_ui.dart';
import 'package:flutter/material.dart';

import '../../../widgets/address_search_field.dart';
import 'package:brio/core/localization/app_locale.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../models/event_form_data.dart';

class EventLocationPromotionStep extends StatefulWidget {
  const EventLocationPromotionStep({
    required this.data,
    required this.onChanged,
    super.key,
  });

  final EventFormData data;
  final VoidCallback onChanged;

  @override
  State<EventLocationPromotionStep> createState() {
    return _EventLocationPromotionStepState();
  }
}

class _EventLocationPromotionStepState
    extends State<EventLocationPromotionStep> {
  late final TextEditingController _locationNameController;

  late final TextEditingController _fullAddressController;

  late final TextEditingController _cityController;

  late final TextEditingController _stateController;

  late final TextEditingController _countryController;

  late final TextEditingController _nearbyCityController;

  late final TextEditingController _customRegionController;

  static const List<_VisibilityOption> _visibilityOptions = [
    _VisibilityOption(
      value: 'CITY',
      icon: Icons.location_city_outlined,
      title: 'City',
      subtitle: 'Show the event to fighters in the event city.',
    ),
    _VisibilityOption(
      value: 'RADIUS',
      icon: Icons.radar_outlined,
      title: 'Distance radius',
      subtitle: 'Show the event within a selected distance.',
    ),
    _VisibilityOption(
      value: 'NEARBY_CITIES',
      icon: Icons.map_outlined,
      title: 'Nearby cities',
      subtitle: 'Choose additional cities where fighters can discover it.',
    ),
    _VisibilityOption(
      value: 'CUSTOM_REGIONS',
      icon: Icons.public_outlined,
      title: 'Custom regions',
      subtitle: 'Choose specific states, regions or countries.',
    ),
  ];

  @override
  void initState() {
    super.initState();

    _locationNameController = TextEditingController(
      text: widget.data.locationName,
    );

    _fullAddressController = TextEditingController(
      text: widget.data.fullAddress,
    );

    _cityController = TextEditingController(text: widget.data.city);

    _stateController = TextEditingController(text: widget.data.state);

    _countryController = TextEditingController(text: widget.data.country);

    _nearbyCityController = TextEditingController();

    _customRegionController = TextEditingController();
  }

  @override
  void dispose() {
    _locationNameController.dispose();
    _fullAddressController.dispose();
    _cityController.dispose();
    _stateController.dispose();
    _countryController.dispose();
    _nearbyCityController.dispose();
    _customRegionController.dispose();

    super.dispose();
  }

  void _notifyChanged() {
    widget.onChanged();
  }

  void _update(VoidCallback update) {
    update();

    widget.onChanged();

    setState(() {});
  }

  void _setVisibility(String value) {
    _update(() {
      widget.data.visibility = value;
    });
  }

  void _changeRadius(int difference) {
    final nextValue = widget.data.radiusKilometers + difference;

    if (nextValue < 5 || nextValue > 500) {
      return;
    }

    _update(() {
      widget.data.radiusKilometers = nextValue;
    });
  }

  void _addNearbyCity() {
    final value = _nearbyCityController.text.trim();

    if (value.isEmpty) {
      return;
    }

    final exists = widget.data.nearbyCities.any(
      (city) => city.toLowerCase() == value.toLowerCase(),
    );

    if (exists) {
      _nearbyCityController.clear();
      return;
    }

    _update(() {
      widget.data.nearbyCities.add(value);
      _nearbyCityController.clear();
    });
  }

  void _removeNearbyCity(String value) {
    _update(() {
      widget.data.nearbyCities.remove(value);
    });
  }

  void _addCustomRegion() {
    final value = _customRegionController.text.trim();

    if (value.isEmpty) {
      return;
    }

    final exists = widget.data.customRegions.any(
      (region) => region.toLowerCase() == value.toLowerCase(),
    );

    if (exists) {
      _customRegionController.clear();
      return;
    }

    _update(() {
      widget.data.customRegions.add(value);
      _customRegionController.clear();
    });
  }

  void _removeCustomRegion(String value) {
    _update(() {
      widget.data.customRegions.remove(value);
    });
  }

  void _changeNumberOfRings(int difference) {
    final nextValue = widget.data.numberOfRings + difference;

    if (nextValue < 1 || nextValue > 10) {
      return;
    }

    _update(() {
      widget.data.numberOfRings = nextValue;

      while (widget.data.ringNames.length < nextValue) {
        widget.data.ringNames.add('Ring ${widget.data.ringNames.length + 1}');
      }

      while (widget.data.ringNames.length > nextValue) {
        widget.data.ringNames.removeLast();
      }
    });
  }

  /// Fills the venue fields from a suggestion; everything stays editable.
  void _applyPlace(PlaceResult place) {
    setState(() {
      if (place.name.isNotEmpty &&
          _locationNameController.text.trim().isEmpty) {
        _locationNameController.text = place.name;
        widget.data.locationName = place.name;
      }
      final address = [
        place.fullAddress,
        if (place.postalCode.isNotEmpty &&
            !place.fullAddress.contains(place.postalCode))
          place.postalCode,
      ].where((e) => e.isNotEmpty).join(', ');
      if (address.isNotEmpty) {
        _fullAddressController.text = address;
        widget.data.fullAddress = address;
      }
      if (place.city.isNotEmpty) {
        _cityController.text = place.city;
        widget.data.city = place.city;
      }
      if (place.state.isNotEmpty) {
        _stateController.text = place.state;
        widget.data.state = place.state;
      }
      if (place.country.isNotEmpty) {
        _countryController.text = place.country;
        widget.data.country = place.country;
      }
      widget.data.latitude = place.latitude;
      widget.data.longitude = place.longitude;
    });
    _notifyChanged();
  }

  void _updateRingName(int index, String value) {
    if (index < 0 || index >= widget.data.ringNames.length) {
      return;
    }

    widget.data.ringNames[index] = value;
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 30),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        const BrioText(
          'Location & promotion',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 21,
            fontWeight: FontWeight.w800,
          ),
        ),

        const SizedBox(height: 7),

        const BrioText(
          'Add the event venue and choose where fighters can discover the event.',
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 12.5,
            height: 1.45,
          ),
        ),

        const SizedBox(height: 26),

        const _SectionTitle(
          icon: Icons.location_on_outlined,
          title: 'Event location',
        ),

        const SizedBox(height: 16),

        AddressSearchField(onSelected: _applyPlace),

        const SizedBox(height: 17),

        const _FieldLabel(title: 'Venue name', requiredField: true),

        const SizedBox(height: 8),

        TextField(
          controller: _locationNameController,
          textCapitalization: TextCapitalization.words,
          onChanged: (value) {
            widget.data.locationName = value;
            _notifyChanged();
          },
          decoration: _decoration(
            hint: 'Example: Tecate Boxing Arena',
            prefixIcon: Icons.business_outlined,
          ),
        ),

        const SizedBox(height: 17),

        const _FieldLabel(title: 'Full address'),

        const SizedBox(height: 8),

        TextField(
          controller: _fullAddressController,
          textCapitalization: TextCapitalization.words,
          maxLines: 2,
          onChanged: (value) {
            widget.data.fullAddress = value;
            _notifyChanged();
          },
          decoration: _decoration(
            hint: 'Street, building number and area',
            prefixIcon: Icons.place_outlined,
          ),
        ),

        const SizedBox(height: 17),

        const _FieldLabel(title: 'City', requiredField: true),

        const SizedBox(height: 8),

        TextField(
          controller: _cityController,
          textCapitalization: TextCapitalization.words,
          onChanged: (value) {
            widget.data.city = value;
            _notifyChanged();
          },
          decoration: _decoration(
            hint: 'Example: Tijuana',
            prefixIcon: Icons.location_city_outlined,
          ),
        ),

        const SizedBox(height: 17),

        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _FieldLabel(title: 'State', requiredField: true),

                  const SizedBox(height: 8),

                  TextField(
                    controller: _stateController,
                    textCapitalization: TextCapitalization.words,
                    onChanged: (value) {
                      widget.data.state = value;
                      _notifyChanged();
                    },
                    decoration: _decoration(hint: 'Baja California'),
                  ),
                ],
              ),
            ),

            const SizedBox(width: 12),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _FieldLabel(title: 'Country', requiredField: true),

                  const SizedBox(height: 8),

                  TextField(
                    controller: _countryController,
                    textCapitalization: TextCapitalization.words,
                    onChanged: (value) {
                      widget.data.country = value;
                      _notifyChanged();
                    },
                    decoration: _decoration(hint: 'Mexico'),
                  ),
                ],
              ),
            ),
          ],
        ),

        const SizedBox(height: 28),

        const _SectionTitle(
          icon: Icons.campaign_outlined,
          title: 'Event promotion',
        ),

        const SizedBox(height: 8),

        const BrioText(
          'Choose where this event should appear when fighters explore available events.',
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 10.5,
            height: 1.4,
          ),
        ),

        const SizedBox(height: 14),

        ..._visibilityOptions.map((option) {
          final selected = widget.data.visibility == option.value;

          return Padding(
            padding: const EdgeInsets.only(bottom: 9),
            child: _VisibilityTile(
              option: option,
              selected: selected,
              onTap: () {
                _setVisibility(option.value);
              },
            ),
          );
        }),

        if (widget.data.visibility == 'RADIUS') ...[
          const SizedBox(height: 16),

          const _FieldLabel(
            title: 'Promotion radius',
            subtitle: 'Distance from the event venue.',
          ),

          const SizedBox(height: 10),

          _CounterCard(
            value: widget.data.radiusKilometers,
            valueLabel: 'kilometres',
            onDecrease: () {
              _changeRadius(-5);
            },
            onIncrease: () {
              _changeRadius(5);
            },
          ),
        ],

        if (widget.data.visibility == 'NEARBY_CITIES') ...[
          const SizedBox(height: 16),

          const _FieldLabel(
            title: 'Nearby cities',
            subtitle: 'Add cities where the event should be promoted.',
          ),

          const SizedBox(height: 10),

          _AddValueField(
            controller: _nearbyCityController,
            hint: 'Enter city',
            buttonLabel: 'Add',
            onAdd: _addNearbyCity,
          ),

          const SizedBox(height: 12),

          _ValueChips(
            values: widget.data.nearbyCities,
            emptyMessage: 'No nearby cities added.',
            onDeleted: _removeNearbyCity,
          ),
        ],

        if (widget.data.visibility == 'CUSTOM_REGIONS') ...[
          const SizedBox(height: 16),

          const _FieldLabel(
            title: 'Custom regions',
            subtitle: 'Add states, provinces, regions or countries.',
          ),

          const SizedBox(height: 10),

          _AddValueField(
            controller: _customRegionController,
            hint: 'Enter region',
            buttonLabel: 'Add',
            onAdd: _addCustomRegion,
          ),

          const SizedBox(height: 12),

          _ValueChips(
            values: widget.data.customRegions,
            emptyMessage: 'No custom regions added.',
            onDeleted: _removeCustomRegion,
          ),
        ],

        const SizedBox(height: 28),

        const _SectionTitle(
          icon: Icons.grid_view_outlined,
          title: 'Event rings',
        ),

        const SizedBox(height: 8),

        const BrioText(
          'Set how many boxing rings will operate during the event.',
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 10.5,
            height: 1.4,
          ),
        ),

        const SizedBox(height: 13),

        _CounterCard(
          value: widget.data.numberOfRings,
          valueLabel: widget.data.numberOfRings == 1 ? 'ring' : 'rings',
          onDecrease: () {
            _changeNumberOfRings(-1);
          },
          onIncrease: () {
            _changeNumberOfRings(1);
          },
        ),

        const SizedBox(height: 17),

        const _FieldLabel(
          title: 'Ring names',
          subtitle:
              'These names will appear on the fight card and virtual bell.',
        ),

        const SizedBox(height: 10),

        ...List.generate(widget.data.numberOfRings, (index) {
          final initialValue = index < widget.data.ringNames.length
              ? widget.data.ringNames[index]
              : 'Ring ${index + 1}';

          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: TextFormField(
              // Key by position only: including the text re-created the field
              // on every keystroke and closed the keyboard (PR-UAT-012).
              key: ValueKey('ring-$index'),
              initialValue: initialValue,
              textCapitalization: TextCapitalization.words,
              onChanged: (value) {
                _updateRingName(index, value);
              },
              decoration: _decoration(
                hint: tr('Ring ${index + 1}', 'Ring ${index + 1}'),
                prefixIcon: Icons.sports_mma_outlined,
              ),
            ),
          );
        }),

        const SizedBox(height: 12),

        _LocationSummaryCard(
          locationName: widget.data.locationName,
          city: widget.data.city,
          state: widget.data.state,
          country: widget.data.country,
          visibility: widget.data.visibility,
          numberOfRings: widget.data.numberOfRings,
        ),
      ],
    );
  }
}

class _VisibilityOption {
  const _VisibilityOption({
    required this.value,
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final String value;
  final IconData icon;
  final String title;
  final String subtitle;
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.icon, required this.title});

  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 38,
          height: 38,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.border),
          ),
          child: Icon(icon, color: AppColors.primary, size: 20),
        ),

        const SizedBox(width: 10),

        Flexible(
          child: BrioText(
            title,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel({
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
                  fontSize: 12,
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
              fontSize: 10,
              height: 1.35,
            ),
          ),
        ],
      ],
    );
  }
}

class _VisibilityTile extends StatelessWidget {
  const _VisibilityTile({
    required this.option,
    required this.selected,
    required this.onTap,
  });

  final _VisibilityOption option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.background : AppColors.surface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? AppColors.primary : AppColors.border,
              width: selected ? 1.4 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selected ? AppColors.primary : AppColors.background,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  option.icon,
                  color: selected ? AppColors.white : AppColors.primary,
                  size: 20,
                ),
              ),

              const SizedBox(width: 11),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    BrioText(
                      option.title,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),

                    const SizedBox(height: 4),

                    BrioText(
                      option.subtitle,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 10,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),

              Icon(
                selected ? Icons.check_circle_rounded : Icons.circle_outlined,
                color: selected ? AppColors.primary : AppColors.textSecondary,
                size: 21,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CounterCard extends StatelessWidget {
  const _CounterCard({
    required this.value,
    required this.valueLabel,
    required this.onDecrease,
    required this.onIncrease,
  });

  final int value;
  final String valueLabel;
  final VoidCallback onDecrease;
  final VoidCallback onIncrease;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 66,
      padding: const EdgeInsets.symmetric(horizontal: 9),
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
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),

                BrioText(
                  valueLabel,
                  style: const TextStyle(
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
          width: 43,
          height: 43,
          child: Icon(icon, color: AppColors.primary),
        ),
      ),
    );
  }
}

class _AddValueField extends StatelessWidget {
  const _AddValueField({
    required this.controller,
    required this.hint,
    required this.buttonLabel,
    required this.onAdd,
  });

  final TextEditingController controller;
  final String hint;
  final String buttonLabel;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: controller,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) {
              onAdd();
            },
            decoration: _decoration(hint: hint),
          ),
        ),

        const SizedBox(width: 10),

        SizedBox(
          height: 52,
          child: FilledButton(
            onPressed: onAdd,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: AppColors.white,
              padding: const EdgeInsets.symmetric(horizontal: 18),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(11),
              ),
            ),
            child: BrioText(
              buttonLabel,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ],
    );
  }
}

class _ValueChips extends StatelessWidget {
  const _ValueChips({
    required this.values,
    required this.emptyMessage,
    required this.onDeleted,
  });

  final List<String> values;
  final String emptyMessage;
  final ValueChanged<String> onDeleted;

  @override
  Widget build(BuildContext context) {
    if (values.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.border),
        ),
        child: BrioText(
          emptyMessage,
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 11),
        ),
      );
    }

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: values.map((value) {
        return InputChip(
          label: BrioText(value),
          onDeleted: () {
            onDeleted(value);
          },
          deleteIcon: const Icon(Icons.close_rounded, size: 17),
          backgroundColor: AppColors.surface,
          side: const BorderSide(color: AppColors.border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          labelStyle: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
          ),
        );
      }).toList(),
    );
  }
}

class _LocationSummaryCard extends StatelessWidget {
  const _LocationSummaryCard({
    required this.locationName,
    required this.city,
    required this.state,
    required this.country,
    required this.visibility,
    required this.numberOfRings,
  });

  final String locationName;
  final String city;
  final String state;
  final String country;
  final String visibility;
  final int numberOfRings;

  String get _location {
    return <String>[
      city.trim(),
      state.trim(),
      country.trim(),
    ].where((value) => value.isNotEmpty).join(', ');
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.check_circle_outline,
                color: AppColors.primary,
                size: 20,
              ),

              SizedBox(width: 8),

              Flexible(
                child: BrioText(
                  'Location summary',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          _SummaryRow(
            label: 'Venue',
            value: locationName.trim().isEmpty
                ? 'Not set'
                : locationName.trim(),
          ),

          const SizedBox(height: 9),

          _SummaryRow(
            label: 'Location',
            value: _location.isEmpty ? 'Not set' : _location,
          ),

          const SizedBox(height: 9),

          _SummaryRow(
            label: 'Promotion',
            value: visibility.replaceAll('_', ' ').toLowerCase(),
          ),

          const SizedBox(height: 9),

          _SummaryRow(label: 'Rings', value: '$numberOfRings'),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) =>
      BrioInfoRow(label: label, value: value, dense: true);
}

InputDecoration _decoration({required String hint, IconData? prefixIcon}) {
  return InputDecoration(
    hintText: translateUi(hint),
    hintStyle: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
    prefixIcon: prefixIcon == null
        ? null
        : Icon(prefixIcon, color: AppColors.primary, size: 20),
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
