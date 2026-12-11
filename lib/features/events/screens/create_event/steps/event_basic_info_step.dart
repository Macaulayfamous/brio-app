import 'package:flutter/material.dart';
import 'package:brio/core/localization/app_locale.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../models/event_form_data.dart';

class EventBasicInfoStep extends StatefulWidget {
  const EventBasicInfoStep({
    required this.data,
    required this.onChanged,
    super.key,
  });

  final EventFormData data;
  final VoidCallback onChanged;

  @override
  State<EventBasicInfoStep> createState() {
    return _EventBasicInfoStepState();
  }
}

class _EventBasicInfoStepState extends State<EventBasicInfoStep> {
  late final TextEditingController _eventNameController;

  late final TextEditingController _descriptionController;

  static const Map<String, String> _eventTypes = <String, String>{
    'SPARRING': 'Sparring',
    'TOURNAMENT': 'Tournament',
    'EXHIBITION': 'Exhibition',
    'TRAINING': 'Training',
  };

  static const Map<String, IconData> _eventIcons = <String, IconData>{
    'SPARRING': Icons.sports_mma_rounded,
    'TOURNAMENT': Icons.emoji_events_outlined,
    'EXHIBITION': Icons.groups_outlined,
    'TRAINING': Icons.fitness_center_rounded,
  };

  @override
  void initState() {
    super.initState();

    _eventNameController = TextEditingController(text: widget.data.eventName);

    _descriptionController = TextEditingController(
      text: widget.data.description,
    );

    _eventNameController.addListener(_onEventNameChanged);

    _descriptionController.addListener(_onDescriptionChanged);
  }

  @override
  void dispose() {
    _eventNameController.removeListener(_onEventNameChanged);

    _descriptionController.removeListener(_onDescriptionChanged);

    _eventNameController.dispose();
    _descriptionController.dispose();

    super.dispose();
  }

  void _onEventNameChanged() {
    widget.data.eventName = _eventNameController.text;

    widget.onChanged();
  }

  void _onDescriptionChanged() {
    widget.data.description = _descriptionController.text;

    widget.onChanged();
  }

  void _selectEventType(String eventType) {
    setState(() {
      widget.data.eventType = eventType;
    });

    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 30),
      children: [
        const BrioText(
          'Tell us about the event',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 22,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 7),
        const BrioText(
          'Enter the main information fighters and trainers will see.',
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 12.5,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 24),
        _Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _Label(text: 'Event name'),
              const SizedBox(height: 8),
              TextField(
                controller: _eventNameController,
                maxLength: 120,
                textCapitalization: TextCapitalization.words,
                decoration: _inputDecoration(
                  hint: 'Example: Tecate Sparring Day',
                ),
              ),
              const SizedBox(height: 18),
              const _Label(text: 'Description'),
              const SizedBox(height: 8),
              TextField(
                controller: _descriptionController,
                maxLines: 5,
                maxLength: 2000,
                textCapitalization: TextCapitalization.sentences,
                decoration: _inputDecoration(
                  hint:
                      'Describe the event, rules and what participants should expect.',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        _Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _Label(text: 'Event type'),
              const SizedBox(height: 5),
              const BrioText(
                'Select the format that best describes this event.',
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 11.5,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 16),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _eventTypes.length,
                // Fixed tile height so labels never clip on small phones or
                // with large system text; more columns on tablets.
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 220,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  mainAxisExtent: 96,
                ),
                itemBuilder: (context, index) {
                  final entry = _eventTypes.entries.elementAt(index);

                  final selected = widget.data.eventType == entry.key;

                  return Material(
                    color: selected ? AppColors.primary : AppColors.background,
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () {
                        _selectEventType(entry.key);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: selected
                                ? AppColors.primary
                                : AppColors.border,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              _eventIcons[entry.key],
                              color: selected
                                  ? AppColors.white
                                  : AppColors.primary,
                              size: 23,
                            ),
                            const SizedBox(height: 7),
                            BrioText(
                              entry.value,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: selected
                                    ? AppColors.white
                                    : AppColors.textPrimary,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: child,
    );
  }
}

class _Label extends StatelessWidget {
  const _Label({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return BrioText(
      text,
      style: const TextStyle(
        color: AppColors.textPrimary,
        fontSize: 13,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}

InputDecoration _inputDecoration({required String hint}) {
  return InputDecoration(
    hintText: translateUi(hint),
    filled: true,
    fillColor: AppColors.background,
    counterStyle: const TextStyle(color: AppColors.textSecondary, fontSize: 10),
    hintStyle: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
    contentPadding: const EdgeInsets.all(14),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: AppColors.border),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: AppColors.primary, width: 1.4),
    ),
  );
}
