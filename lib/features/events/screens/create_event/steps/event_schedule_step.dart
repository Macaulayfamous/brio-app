import 'package:flutter/material.dart';

import '../../../../../core/utils/brio_timezones.dart';

import '../../../../../core/localization/app_locale.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../models/event_form_data.dart';

class EventScheduleStep extends StatefulWidget {
  const EventScheduleStep({
    required this.data,
    required this.onChanged,
    this.suggestTimezone = false,
    super.key,
  });

  /// True for a brand-new event: pre-select the phone's timezone.
  final bool suggestTimezone;

  final EventFormData data;
  final VoidCallback onChanged;

  @override
  State<EventScheduleStep> createState() {
    return _EventScheduleStepState();
  }
}

class _EventScheduleStepState extends State<EventScheduleStep> {
  /// Device timezone suggestion (only applied to a new, untouched event).
  String? _suggestedZone;

  @override
  void initState() {
    super.initState();
    if (widget.suggestTimezone) _suggestZone();
  }

  Future<void> _suggestZone() async {
    final zone = await BrioTimezones.deviceZone();
    if (!mounted || zone == null) return;
    setState(() {
      _suggestedZone = zone;
      widget.data.timezone = zone;
    });
    widget.onChanged();
  }

  DateTime? get _selectedDate {
    return DateTime.tryParse(widget.data.eventDate);
  }

  TimeOfDay? _parseTime(String value) {
    final parts = value.split(':');

    if (parts.length != 2) {
      return null;
    }

    final hour = int.tryParse(parts[0]);

    final minute = int.tryParse(parts[1]);

    if (hour == null ||
        minute == null ||
        hour < 0 ||
        hour > 23 ||
        minute < 0 ||
        minute > 59) {
      return null;
    }

    return TimeOfDay(hour: hour, minute: minute);
  }

  String _formatDate(DateTime value) {
    return '${value.year.toString().padLeft(4, '0')}-'
        '${value.month.toString().padLeft(2, '0')}-'
        '${value.day.toString().padLeft(2, '0')}';
  }

  String _formatTime(TimeOfDay value) {
    return '${value.hour.toString().padLeft(2, '0')}:'
        '${value.minute.toString().padLeft(2, '0')}';
  }

  DateTime? _combine(DateTime? date, TimeOfDay? time) {
    if (date == null || time == null) {
      return null;
    }

    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  Future<void> _selectDate() async {
    final now = DateTime.now();

    final selected = await showDatePicker(
      context: context,
      initialDate: _boundedDate(
        _selectedDate ?? now.add(const Duration(days: 7)),
        DateUtils.dateOnly(now),
        DateTime(now.year + 5),
      ),
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 5),
    );

    if (selected == null || !mounted) {
      return;
    }

    setState(() {
      widget.data.eventDate = _formatDate(selected);
      final deadline = DateTime.tryParse(widget.data.registrationDeadlineDate);
      if (deadline != null && deadline.isAfter(selected)) {
        widget.data.registrationDeadlineDate = '';
        widget.data.registrationDeadlineTime = '';
      }
    });

    widget.onChanged();
  }

  Future<void> _selectStartTime() async {
    final selected = await pickBrioTime(
      context,
      _parseTime(widget.data.startTime) ?? const TimeOfDay(hour: 9, minute: 0),
    );

    if (selected == null || !mounted) {
      return;
    }

    final eventStart = _combine(_selectedDate, selected);

    if (eventStart == null) {
      _message(
        tr(
          'Select the event date first.',
          'Selecciona primero la fecha del evento.',
        ),
      );
      return;
    }

    if (!eventStart.isAfter(DateTime.now())) {
      _message(
        tr(
          'Event start must be in the future.',
          'El inicio del evento debe ser en el futuro.',
        ),
      );
      return;
    }

    setState(() {
      widget.data.startTime = _formatTime(selected);
    });

    widget.onChanged();
  }

  Future<void> _selectEndTime() async {
    final selected = await pickBrioTime(
      context,
      _parseTime(widget.data.endTime) ?? const TimeOfDay(hour: 17, minute: 0),
    );

    if (selected == null || !mounted) {
      return;
    }

    final eventStart = _combine(
      _selectedDate,
      _parseTime(widget.data.startTime),
    );
    final eventEnd = _combine(_selectedDate, selected);

    if (eventStart == null) {
      _message(
        tr(
          'Select the event date and start time first.',
          'Selecciona primero la fecha y la hora de inicio.',
        ),
      );
      return;
    }

    if (eventEnd == null || !eventEnd.isAfter(eventStart)) {
      _message(
        tr(
          'End time must be after the start time.',
          'La hora de finalización debe ser posterior a la hora de inicio.',
        ),
      );
      return;
    }

    setState(() {
      widget.data.endTime = _formatTime(selected);
    });

    widget.onChanged();
  }

  Future<void> _selectRegistrationDeadlineDate() async {
    final now = DateTime.now();

    final eventDate = _selectedDate;

    final today = DateUtils.dateOnly(now);
    if (eventDate == null || eventDate.isBefore(today)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: BrioText('Select an event date today or later first.'),
        ),
      );
      return;
    }

    final selected = await showDatePicker(
      context: context,
      initialDate: _boundedDate(
        DateTime.tryParse(widget.data.registrationDeadlineDate) ??
            now.add(const Duration(days: 3)),
        today,
        eventDate,
      ),
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: eventDate,
    );

    if (selected == null || !mounted) {
      return;
    }

    setState(() {
      widget.data.registrationDeadlineDate = _formatDate(selected);
    });

    widget.onChanged();
  }

  Future<void> _selectRegistrationDeadlineTime() async {
    final selected = await pickBrioTime(
      context,
      _parseTime(widget.data.registrationDeadlineTime) ??
          const TimeOfDay(hour: 23, minute: 59),
    );

    if (selected == null || !mounted) {
      return;
    }

    final deadlineDate = DateTime.tryParse(
      widget.data.registrationDeadlineDate,
    );
    final deadline = _combine(deadlineDate, selected);
    final eventStart = _combine(
      _selectedDate,
      _parseTime(widget.data.startTime),
    );

    if (deadline == null) {
      _message(
        tr(
          'Select the registration deadline date first.',
          'Selecciona primero la fecha límite de inscripción.',
        ),
      );
      return;
    }

    if (eventStart == null) {
      _message(
        tr(
          'Select the event date and start time first.',
          'Selecciona primero la fecha y la hora de inicio.',
        ),
      );
      return;
    }

    if (!deadline.isBefore(eventStart)) {
      _message(
        tr(
          'Registration deadline must be before the event start.',
          'La fecha límite de inscripción debe ser anterior al inicio del evento.',
        ),
      );
      return;
    }

    setState(() {
      widget.data.registrationDeadlineTime = _formatTime(selected);
    });

    widget.onChanged();
  }

  Future<void> _selectPreEventWeighInDate() async {
    final now = DateUtils.dateOnly(DateTime.now());
    final eventDate = _selectedDate;
    if (eventDate == null || eventDate.isBefore(now)) {
      _message('Select the event date first.');
      return;
    }

    final selected = await showDatePicker(
      context: context,
      initialDate: _boundedDate(
        DateTime.tryParse(widget.data.preEventWeighInDate) ?? eventDate,
        now,
        eventDate,
      ),
      firstDate: now,
      lastDate: eventDate,
    );
    if (selected == null || !mounted) return;
    setState(() {
      widget.data.preEventWeighInDate = _formatDate(selected);
    });
    widget.onChanged();
  }

  Future<void> _selectWeighInTime({
    required String currentValue,
    required ValueChanged<String> onSelected,
    required TimeOfDay fallback,
  }) async {
    final selected = await pickBrioTime(
      context,
      _parseTime(currentValue) ?? fallback,
    );
    if (selected == null || !mounted) return;
    setState(() => onSelected(_formatTime(selected)));
    widget.onChanged();
  }

  void _message(String value) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: BrioText(value)));
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 30),
      children: [
        const BrioText(
          'Set the event schedule',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 22,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 7),
        const BrioText(
          'Choose when the event starts, ends and when registration closes.',
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 12.5,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 24),
        _ScheduleCard(
          title: 'Event date and time',
          children: [
            _PickerTile(
              icon: Icons.calendar_month_outlined,
              label: 'Event date',
              value: widget.data.eventDate,
              placeholder: 'Select date',
              onTap: _selectDate,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _PickerTile(
                    icon: Icons.schedule_rounded,
                    label: 'Start time',
                    value: widget.data.startTime,
                    placeholder: 'Start',
                    onTap: _selectStartTime,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _PickerTile(
                    icon: Icons.schedule_rounded,
                    label: 'End time',
                    value: widget.data.endTime,
                    placeholder: 'End',
                    onTap: _selectEndTime,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              initialValue: widget.data.timezone,
              isExpanded: true,
              decoration: _inputDecoration(label: 'Event timezone').copyWith(
                helperText: _suggestedZone == null
                    ? tr(
                        'Choose where the event takes place.',
                        'Elige dónde se realiza el evento.',
                      )
                    : tr(
                        'Suggested from your phone. You can change it.',
                        'Sugerida según tu teléfono. Puedes cambiarla.',
                      ),
              ),
              items: BrioTimezones.options(include: widget.data.timezone).map((
                id,
              ) {
                return DropdownMenuItem<String>(
                  value: id,
                  child: BrioText(
                    BrioTimezones.label(id),
                    overflow: TextOverflow.ellipsis,
                  ),
                );
              }).toList(),
              onChanged: (value) {
                if (value == null) {
                  return;
                }

                setState(() {
                  widget.data.timezone = value;
                });

                widget.onChanged();
              },
            ),
          ],
        ),
        const SizedBox(height: 18),
        _ScheduleCard(
          title: 'Registration deadline',
          subtitle: 'Fighters cannot register after this date and time.',
          children: [
            Row(
              children: [
                Expanded(
                  child: _PickerTile(
                    icon: Icons.event_available_outlined,
                    label: 'Deadline date',
                    value: widget.data.registrationDeadlineDate,
                    placeholder: 'Select date',
                    onTap: _selectRegistrationDeadlineDate,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _PickerTile(
                    icon: Icons.access_time_rounded,
                    label: 'Deadline time',
                    value: widget.data.registrationDeadlineTime,
                    placeholder: 'Select time',
                    onTap: _selectRegistrationDeadlineTime,
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 18),
        _ScheduleCard(
          title: 'Official weigh-ins',
          subtitle:
              'Configure when official weights are recorded and the permitted difference.',
          children: [
            SegmentedButton<String>(
              segments: const [
                ButtonSegment<String>(
                  value: 'EVENT_DAY_ONLY',
                  label: BrioText('Event day only'),
                ),
                ButtonSegment<String>(
                  value: 'PRE_EVENT_AND_EVENT_DAY',
                  label: BrioText('Two weigh-ins'),
                ),
              ],
              selected: <String>{widget.data.weighInMode},
              onSelectionChanged: (selection) {
                setState(() {
                  widget.data.weighInMode = selection.first;
                  if (selection.first == 'EVENT_DAY_ONLY') {
                    widget.data.preEventWeighInDate = '';
                    widget.data.preEventWeighInStartTime = '';
                    widget.data.preEventWeighInEndTime = '';
                  }
                });
                widget.onChanged();
              },
            ),
            const SizedBox(height: 14),
            TextFormField(
              initialValue: _weightValue(widget.data.weighInToleranceKg),
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration:
                  _inputDecoration(
                    label: 'Allowed weight difference (kg)',
                  ).copyWith(
                    helperText: translateUi(
                      'This rule applies to every bout unless a bout has its own allowance.',
                    ),
                  ),
              onChanged: (value) {
                final parsed = double.tryParse(value.trim());
                if (parsed != null && parsed >= 0 && parsed <= 10) {
                  widget.data.weighInToleranceKg = parsed;
                  widget.onChanged();
                }
              },
            ),
            if (widget.data.weighInMode == 'PRE_EVENT_AND_EVENT_DAY') ...[
              const SizedBox(height: 16),
              const BrioText(
                'Pre-event weigh-in window',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              _PickerTile(
                icon: Icons.event_outlined,
                label: 'Date',
                value: widget.data.preEventWeighInDate,
                placeholder: 'Select date',
                onTap: _selectPreEventWeighInDate,
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _PickerTile(
                      icon: Icons.schedule_outlined,
                      label: 'Starts',
                      value: widget.data.preEventWeighInStartTime,
                      placeholder: 'Start',
                      onTap: () => _selectWeighInTime(
                        currentValue: widget.data.preEventWeighInStartTime,
                        fallback: const TimeOfDay(hour: 9, minute: 0),
                        onSelected: (value) =>
                            widget.data.preEventWeighInStartTime = value,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _PickerTile(
                      icon: Icons.schedule_outlined,
                      label: 'Ends',
                      value: widget.data.preEventWeighInEndTime,
                      placeholder: 'End',
                      onTap: () => _selectWeighInTime(
                        currentValue: widget.data.preEventWeighInEndTime,
                        fallback: const TimeOfDay(hour: 12, minute: 0),
                        onSelected: (value) =>
                            widget.data.preEventWeighInEndTime = value,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            BrioText(
              tr(
                'Event-day weigh-in window • ${widget.data.eventDate.isEmpty ? 'event date' : widget.data.eventDate}',
                'Horario de pesaje del día del evento • ${widget.data.eventDate.isEmpty ? 'fecha del evento' : widget.data.eventDate}',
              ),
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _PickerTile(
                    icon: Icons.schedule_outlined,
                    label: 'Starts',
                    value: widget.data.eventDayWeighInStartTime,
                    placeholder: 'Start',
                    onTap: () => _selectWeighInTime(
                      currentValue: widget.data.eventDayWeighInStartTime,
                      fallback: const TimeOfDay(hour: 7, minute: 0),
                      onSelected: (value) =>
                          widget.data.eventDayWeighInStartTime = value,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _PickerTile(
                    icon: Icons.schedule_outlined,
                    label: 'Ends',
                    value: widget.data.eventDayWeighInEndTime,
                    placeholder: 'End',
                    onTap: () => _selectWeighInTime(
                      currentValue: widget.data.eventDayWeighInEndTime,
                      fallback: const TimeOfDay(hour: 9, minute: 0),
                      onSelected: (value) =>
                          widget.data.eventDayWeighInEndTime = value,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

String _weightValue(double value) {
  if (value == value.roundToDouble()) return value.toInt().toString();
  return value.toStringAsFixed(2).replaceFirst(RegExp(r'0+$'), '');
}

DateTime _boundedDate(DateTime value, DateTime first, DateTime last) {
  final date = DateUtils.dateOnly(value);
  if (date.isBefore(first)) return first;
  if (date.isAfter(last)) return last;
  return date;
}

class _ScheduleCard extends StatelessWidget {
  const _ScheduleCard({
    required this.title,
    required this.children,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          BrioText(
            title,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 5),
            BrioText(
              subtitle!,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 11.5,
                height: 1.4,
              ),
            ),
          ],
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    );
  }
}

class _PickerTile extends StatelessWidget {
  const _PickerTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.placeholder,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final String placeholder;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.background,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              Icon(icon, size: 19, color: AppColors.primary),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    BrioText(
                      label,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 10,
                      ),
                    ),
                    const SizedBox(height: 3),
                    BrioText(
                      value.isEmpty ? placeholder : value,
                      style: TextStyle(
                        color: value.isEmpty
                            ? AppColors.textSecondary
                            : AppColors.textPrimary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

InputDecoration _inputDecoration({required String label}) {
  return InputDecoration(
    labelText: translateUi(label),
    filled: true,
    fillColor: AppColors.background,
    contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 14),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: AppColors.border),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: AppColors.primary),
    ),
  );
}
