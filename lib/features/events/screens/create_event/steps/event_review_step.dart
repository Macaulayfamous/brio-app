import '../../../../../core/ui/brio_ui.dart';
import 'package:flutter/material.dart';
import 'package:brio/core/localization/app_locale.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../models/event_form_data.dart';

class EventReviewStep extends StatelessWidget {
  const EventReviewStep({
    required this.data,
    required this.onChanged,
    super.key,
  });

  final EventFormData data;
  final VoidCallback onChanged;

  String _displayValue(String value, {String fallback = 'Not set'}) {
    final cleaned = value.trim();

    if (cleaned.isEmpty) {
      return fallback;
    }

    return cleaned;
  }

  String _readableValue(String value) {
    final cleaned = value.trim().replaceAll('_', ' ').toLowerCase();

    if (cleaned.isEmpty) {
      return translateUi('Not set');
    }

    return cleaned
        .split(' ')
        .where((part) => part.isNotEmpty)
        .map(
          (part) =>
              '${part[0].toUpperCase()}'
              '${part.substring(1)}',
        )
        .join(' ');
  }

  String _duration(int seconds) {
    if (seconds <= 0) {
      return translateUi('Not set');
    }

    final minutes = seconds ~/ 60;
    final remainingSeconds = seconds % 60;

    if (minutes > 0 && remainingSeconds > 0) {
      return '$minutes min '
          '$remainingSeconds sec';
    }

    if (minutes > 0) {
      return minutes == 1 ? '1 minute' : '$minutes minutes';
    }

    return '$seconds seconds';
  }

  String _location() {
    return <String>[
      data.city.trim(),
      data.state.trim(),
      data.country.trim(),
    ].where((value) => value.isNotEmpty).join(', ');
  }

  String _eventTime() {
    final start = data.startTime.trim();
    final end = data.endTime.trim();

    if (start.isEmpty) {
      return translateUi('Not set');
    }

    if (end.isEmpty) {
      return start;
    }

    return '$start – $end';
  }

  String _registrationFee() {
    if (data.registrationFee <= 0) {
      return 'Free';
    }

    final amount = data.registrationFee == data.registrationFee.roundToDouble()
        ? data.registrationFee.toInt().toString()
        : data.registrationFee.toStringAsFixed(2);

    return '${data.currency} $amount';
  }

  List<String> _validationMessages() {
    final messages = <String>[];

    if (!data.hasBasicInformation) {
      messages.add('Complete the event name and event type.');
    }

    if (!data.hasSchedule) {
      messages.add('Select the event date and start time.');
    }

    if (data.ageGroups.isEmpty) {
      messages.add('Select at least one age group.');
    }

    if (data.minimumAge <= 0) {
      messages.add('Enter a valid minimum age.');
    }

    if (data.maximumAge < data.minimumAge) {
      messages.add('Maximum age must be greater than the minimum age.');
    }

    if (data.weightClasses.isEmpty) {
      messages.add('Add at least one weight class.');
    }

    if (!data.hasLocation) {
      messages.add('Complete the event venue and location.');
    }

    if (data.numberOfRings < 1) {
      messages.add('The event must have at least one ring.');
    }

    if (data.ringNames.length < data.numberOfRings) {
      messages.add('Add a name for every event ring.');
    }

    return messages;
  }

  @override
  Widget build(BuildContext context) {
    final validationMessages = _validationMessages();

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 30),
      children: [
        const BrioText(
          'Review event',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 21,
            fontWeight: FontWeight.w800,
          ),
        ),

        const SizedBox(height: 7),

        const BrioText(
          'Check the event details before creating it. You can still update the event before publishing.',
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 12.5,
            height: 1.45,
          ),
        ),

        const SizedBox(height: 24),

        if (validationMessages.isEmpty)
          const _StatusCard(
            icon: Icons.check_circle_rounded,
            title: 'Ready to create',
            message: 'All required event information has been completed.',
            color: Colors.green,
          )
        else
          _ValidationCard(messages: validationMessages),

        const SizedBox(height: 18),

        _ReviewSection(
          icon: Icons.event_outlined,
          title: 'Basic information',
          children: [
            _ReviewRow(
              label: 'Event name',
              value: _displayValue(data.eventName),
            ),
            _ReviewRow(
              label: 'Event type',
              value: _readableValue(data.eventType),
            ),
            _ReviewRow(
              label: 'Description',
              value: _displayValue(
                data.description,
                fallback: 'No description provided',
              ),
              multiline: true,
            ),
          ],
        ),

        const SizedBox(height: 14),

        _ReviewSection(
          icon: Icons.schedule_outlined,
          title: 'Schedule',
          children: [
            _ReviewRow(
              label: 'Event date',
              value: _displayValue(data.eventDate),
            ),
            _ReviewRow(label: 'Event time', value: _eventTime()),
            _ReviewRow(label: 'Timezone', value: _displayValue(data.timezone)),
            _ReviewRow(
              label: 'Registration deadline',
              value: data.registrationDeadlineDate.trim().isEmpty
                  ? 'Not set'
                  : '${data.registrationDeadlineDate}'
                        '${data.registrationDeadlineTime.trim().isEmpty ? '' : ' • ${data.registrationDeadlineTime}'}',
            ),
          ],
        ),

        const SizedBox(height: 14),

        _ReviewSection(
          icon: Icons.groups_outlined,
          title: 'Divisions',
          children: [
            _ReviewRow(
              label: 'Boxing level',
              value: _readableValue(data.boxingLevel),
            ),
            _ReviewRow(
              label: 'Age range',
              value: tr(
                '${data.minimumAge}–${data.maximumAge} years',
                '${data.minimumAge}–${data.maximumAge} años',
              ),
            ),
            _ReviewRow(
              label: 'Age groups',
              value: data.ageGroups.isEmpty
                  ? 'Not set'
                  : data.ageGroups.map(_readableValue).join(', '),
              multiline: true,
            ),
            _ReviewRow(
              label: 'Weight classes',
              value: data.weightClasses.isEmpty
                  ? 'Not set'
                  : data.weightClasses.join(', '),
              multiline: true,
            ),
            _ReviewRow(label: 'Gender', value: _readableValue(data.gender)),
            _ReviewRow(
              label: 'Participants per division',
              value: data.maxParticipantsPerDivision.toString(),
            ),
          ],
        ),

        const SizedBox(height: 14),

        _ReviewSection(
          icon: Icons.how_to_reg_outlined,
          title: 'Registration',
          children: [
            _ReviewRow(label: 'Registration fee', value: _registrationFee()),
            _ReviewRow(
              label: 'Organizer approval',
              value: data.requireApproval ? 'Required' : 'Not required',
            ),
            _ReviewRow(
              label: 'Record upload',
              value: data.requireRecordUpload ? 'Required' : 'Not required',
            ),
          ],
        ),

        const SizedBox(height: 14),

        _ReviewSection(
          icon: Icons.timer_outlined,
          title: 'Rounds & timer',
          children: [
            _ReviewRow(label: 'Rounds', value: '${data.numberOfRounds}'),
            _ReviewRow(
              label: 'Round duration',
              value: _duration(data.roundDurationSeconds),
            ),
            _ReviewRow(
              label: 'Rest duration',
              value: _duration(data.restDurationSeconds),
            ),
            _ReviewRow(
              label: 'Final warning',
              value: data.finalWarningEnabled
                  ? tr(
                      '${data.finalWarningSeconds} seconds before the end',
                      '${data.finalWarningSeconds} segundos antes del final',
                    )
                  : 'Disabled',
            ),
            _ReviewRow(
              label: 'Bell sound',
              value: _readableValue(data.bellSound),
            ),
            _ReviewRow(
              label: 'Timer scope',
              value: _readableValue(data.timerScope),
            ),
          ],
        ),

        const SizedBox(height: 14),

        _ReviewSection(
          icon: Icons.location_on_outlined,
          title: 'Location',
          children: [
            _ReviewRow(label: 'Venue', value: _displayValue(data.locationName)),
            _ReviewRow(
              label: 'Address',
              value: _displayValue(data.fullAddress),
              multiline: true,
            ),
            _ReviewRow(
              label: 'Location',
              value: _location().isEmpty ? 'Not set' : _location(),
              multiline: true,
            ),
          ],
        ),

        const SizedBox(height: 14),

        _ReviewSection(
          icon: Icons.campaign_outlined,
          title: 'Promotion',
          children: [
            _ReviewRow(
              label: 'Visibility',
              value: _readableValue(data.visibility),
            ),

            if (data.visibility == 'RADIUS')
              _ReviewRow(label: 'Radius', value: '${data.radiusKilometers} km'),

            if (data.visibility == 'NEARBY_CITIES')
              _ReviewRow(
                label: 'Nearby cities',
                value: data.nearbyCities.isEmpty
                    ? 'None added'
                    : data.nearbyCities.join(', '),
                multiline: true,
              ),

            if (data.visibility == 'CUSTOM_REGIONS')
              _ReviewRow(
                label: 'Regions',
                value: data.customRegions.isEmpty
                    ? 'None added'
                    : data.customRegions.join(', '),
                multiline: true,
              ),
          ],
        ),

        const SizedBox(height: 14),

        _ReviewSection(
          icon: Icons.grid_view_outlined,
          title: 'Rings',
          children: [
            _ReviewRow(
              label: 'Number of rings',
              value: '${data.numberOfRings}',
            ),
            _ReviewRow(
              label: 'Ring names',
              value: data.ringNames.isEmpty
                  ? 'Not set'
                  : data.ringNames.join(', '),
              multiline: true,
            ),
          ],
        ),

        const SizedBox(height: 18),

        const _StatusCard(
          icon: Icons.info_outline_rounded,
          title: 'Created as draft',
          message:
              'Creating the event does not immediately make it public. You can review it again and publish it from the organizer dashboard.',
          color: AppColors.primary,
        ),
      ],
    );
  }
}

class _ReviewSection extends StatelessWidget {
  const _ReviewSection({
    required this.icon,
    required this.title,
    required this.children,
  });

  final IconData icon;
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 37,
                height: 37,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(icon, color: AppColors.primary, size: 19),
              ),

              const SizedBox(width: 10),

              Flexible(
                child: BrioText(
                  title,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          const Divider(height: 1, color: AppColors.border),

          const SizedBox(height: 4),

          ...children,
        ],
      ),
    );
  }
}

class _ReviewRow extends StatelessWidget {
  const _ReviewRow({
    required this.label,
    required this.value,
    this.multiline = false,
  });

  final String label;
  final String value;
  final bool multiline;

  @override
  Widget build(BuildContext context) {
    if (multiline) {
      return Padding(
        padding: const EdgeInsets.only(top: 11),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            BrioText(
              label,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 10.5,
              ),
            ),

            const SizedBox(height: 5),

            BrioText(
              value,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                height: 1.4,
              ),
            ),
          ],
        ),
      );
    }

    return BrioInfoRow(
      label: label,
      value: value,
      dense: true,
      padding: const EdgeInsets.only(top: 11),
    );
  }
}

class _ValidationCard extends StatelessWidget {
  const _ValidationCard({required this.messages});

  final List<String> messages;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.orange.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.orange.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: Colors.orange, size: 21),

              SizedBox(width: 8),

              Expanded(
                child: BrioText(
                  'Complete these details',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 11),

          ...messages.map((message) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 5),
                    child: CircleAvatar(
                      radius: 2.5,
                      backgroundColor: Colors.orange,
                    ),
                  ),

                  const SizedBox(width: 8),

                  Expanded(
                    child: BrioText(
                      message,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 10.5,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({
    required this.icon,
    required this.title,
    required this.message,
    required this.color,
  });

  final IconData icon;
  final String title;
  final String message;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 22),

          const SizedBox(width: 10),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BrioText(
                  title,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),

                const SizedBox(height: 4),

                BrioText(
                  message,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 10.5,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
